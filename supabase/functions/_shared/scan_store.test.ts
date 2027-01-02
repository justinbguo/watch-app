import { assertEquals, assertRejects } from "@std/assert";
import type { SupabaseClient } from "@supabase/supabase-js";
import { CanonicalModel, CloseMatch } from "./scan/types.ts";
import {
  ArtworkRow,
  artworkState,
  drawableModelIds,
  loadLookArtwork,
  loadMemory,
  loadModel,
  loadCandidates,
  loadModelReferenceValues,
  loadPriceGroupId,
  loadScanPhoto,
  memoryKey,
  rememberWatch,
  type ScanRow,
  sha256Hex,
  versionPrices,
} from "./scan_store.ts";

Deno.test("a name is remembered under lowercase words, one row per brand and name", () => {
  assertEquals(memoryKey("Timex", "T80"), "timex.t80");
  assertEquals(memoryKey("Seiko", "Prospex Diver"), "seiko.prospex-diver");
  assertEquals(memoryKey("Timex", "T80"), memoryKey("  TIMEX ", "t80"));
  assertEquals(memoryKey("Восток", "Амфибия"), null);
  assertEquals(memoryKey("Timex", "---"), null);
});

const NOW = Date.parse("2026-12-28T12:00:00Z");
const row = (fields: Partial<ArtworkRow>): ArtworkRow => ({
  key: "k",
  status: "pending",
  storage_path: null,
  attempts: 1,
  started_at: "2026-12-28T11:59:00Z",
  ...fields,
});
const state = (r: ArtworkRow | null, canDraw: boolean) =>
  artworkState(r, "k", canDraw, (path) => `https://x/${path}`, NOW);

Deno.test("a finished picture is ready even when this scan could not draw it", () => {
  assertEquals(state(row({ status: "ready", storage_path: "k-1.png" }), false), {
    status: "ready",
    key: "k",
    url: "https://x/k-1.png",
  });
});

Deno.test("pending means someone is drawing it, or this scan may start it", () => {
  assertEquals(state(row({}), false).status, "pending");
  assertEquals(state(null, true).status, "pending");
  assertEquals(state(row({ status: "failed" }), true).status, "pending");
});

Deno.test("none stops the app from asking again", () => {
  assertEquals(state(null, false).status, "none");
  assertEquals(state(row({ started_at: "2026-12-28T11:50:00Z" }), false).status, "none");
  assertEquals(state(row({ status: "failed", attempts: 3 }), true).status, "none");
});

Deno.test("a scan may only draw a model it matched", () => {
  const model: CanonicalModel = { id: "a", brand: "A", name: "A", aliases: [], rank: 1 };
  const option = (model_id: string): CloseMatch => ({
    model_id,
    model: model_id,
    difference: "",
  });
  assertEquals(drawableModelIds({ kind: "sure", model }), ["a"]);
  assertEquals(drawableModelIds({ kind: "choose", options: [option("a"), option("b"), option("a")] }), ["a", "b"]);
  assertEquals(drawableModelIds({ kind: "unlisted", brand: "A", name: "B" }), []);
  assertEquals(drawableModelIds({ kind: "unknown" }), []);
});

Deno.test("loadCandidates asks the indexed RPC and skips an empty brand", async () => {
  let asked: unknown;
  const admin = {
    rpc: (_name: string, args: unknown) => {
      asked = args;
      return Promise.resolve({ data: { models: [{ id: "rolex-submariner" }], references: [] }, error: null });
    },
  } as unknown as SupabaseClient;
  assertEquals(await loadCandidates(admin, {
    brand: "", model_family: "", variant: "", visible_dial_text: [], optional_candidate_refs: [],
  }), { models: [], references: [] });
  const got = await loadCandidates(admin, {
    brand: "Rolex", model_family: "Submariner", variant: "", visible_dial_text: ["ROLEX"], optional_candidate_refs: ["124060"],
  });
  assertEquals(got.models[0]?.id, "rolex-submariner");
  assertEquals(asked, { p_brand: "Rolex", p_tokens: ["Submariner", "ROLEX"], p_refs: ["124060"] });
});

Deno.test("loadModelReferenceValues keeps only positive latest prices", async () => {
  const admin = {
    rpc: () => Promise.resolve({
      data: [{ value_usd: "1000" }, { value_usd: 1200 }, { value_usd: 0 }, { value_usd: "nope" }],
      error: null,
    }),
  } as unknown as SupabaseClient;
  assertEquals(await loadModelReferenceValues(admin, "rolex-submariner"), [1000, 1200]);
});

Deno.test("loadModel throws on database error and returns null when missing", async () => {
  const errAdmin = {
    from: () => ({ select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: null, error: { message: "db down" } }) }) }) }),
  } as unknown as SupabaseClient;
  await assertRejects(() => loadModel(errAdmin, "rolex-submariner"), Error, "db down");
  const okAdmin = {
    from: () => ({ select: () => ({ eq: () => ({ maybeSingle: () => Promise.resolve({ data: null, error: null }) }) }) }),
  } as unknown as SupabaseClient;
  assertEquals(await loadModel(okAdmin, "missing"), null);
});

Deno.test("loadScanPhoto returns null for not-found or hash mismatch and throws on other storage errors", async () => {
  const bytes = new Uint8Array([1, 2, 3, 4]);
  const hash = await sha256Hex(bytes);
  const scan = { id: "s1", photo_path: "u/scans/s1.jpg", photo_sha256: hash } as ScanRow;
  const fake = (download: () => Promise<{ data: Blob | null; error: unknown }>) =>
    ({ storage: { from: () => ({ download }) } }) as unknown as SupabaseClient;

  assertEquals(await loadScanPhoto(fake(() => Promise.resolve({ data: null, error: { message: "Object not found", statusCode: "404" } })), scan), null);
  await assertRejects(
    () => loadScanPhoto(fake(() => Promise.resolve({ data: null, error: { message: "Internal error", statusCode: "500" } })), scan),
    Error,
    "Internal error",
  );
  assertEquals(await loadScanPhoto(fake(() => Promise.resolve({ data: new Blob([new Uint8Array([9, 9])]), error: null })), scan), null);
  assertEquals(await loadScanPhoto(fake(() => Promise.resolve({ data: new Blob([bytes]), error: null })), scan), bytes);
});

Deno.test("rememberWatch and loadMemory skip non-Latin names that produce an empty key", async () => {
  let called = false;
  const admin = { from: () => { called = true; throw new Error("should not query"); } } as unknown as SupabaseClient;
  assertEquals(await loadMemory(admin, "u1", { brand: "Восток", name: "Амфибия" }), null);
  await rememberWatch(admin, "u1", { brand: "Восток", name: "Амфибия" }, { dial_color: "black" });
  assertEquals(called, false);
});

Deno.test("versionPrices.save never overwrites an is_sold=true row for another model name with is_sold=false", async () => {
  const rows = new Map<string, { key: string; name: string; estimate: unknown; is_sold: boolean; dial_color: string | null }>();
  rows.set("rolex.ref.126334", {
    key: "rolex.ref.126334", name: "Datejust", estimate: { value_cents: 1200000, low_cents: 1100000, high_cents: 1300000, currency_code: "USD", basis: "listings" },
    is_sold: true, dial_color: "blue",
  });
  const admin = {
    from: () => ({
      select: () => ({
        eq: (_col: string, key: string) => ({
          maybeSingle: () => Promise.resolve({ data: rows.get(key) ?? null, error: null }),
          gte: () => ({ maybeSingle: () => Promise.resolve({ data: rows.get(key) ?? null, error: null }) }),
        }),
      }),
      upsert: (row: { key: string; name: string; estimate: unknown; is_sold: boolean; dial_color: string | null }) => {
        rows.set(row.key, row);
        return Promise.resolve({ error: null });
      },
    }),
  } as unknown as SupabaseClient;
  const vp = versionPrices(admin);
  await vp.save(
    { brand: "Rolex", name: "Day-Date", case_material: "steel", reference: "126334" },
    { estimate: null, is_sold: false, dial_color: null },
  );
  assertEquals(rows.get("rolex.ref.126334")?.name, "Datejust");
  assertEquals(rows.get("rolex.ref.126334")?.is_sold, true);
});

Deno.test("versionPrices.loadMany fetches multiple keys in one query", async () => {
  let inCalls = 0;
  const rows = new Map([
    ["rolex.ref.126334", { key: "rolex.ref.126334", name: "Datejust", estimate: null, is_sold: true, dial_color: "blue" }],
  ]);
  const admin = {
    from: () => ({
      select: () => ({
        in: (_col: string, keys: string[]) => {
          inCalls++;
          return {
            gte: () => ({
              returns: () => Promise.resolve({ data: keys.flatMap((k) => rows.has(k) ? [rows.get(k)!] : []), error: null }),
            }),
          };
        },
      }),
    }),
  } as unknown as SupabaseClient;
  const vp = versionPrices(admin);
  const out = await vp.loadMany!([
    { brand: "Rolex", name: "Datejust", case_material: "steel", reference: "126334" },
    { brand: "Rolex", name: "Submariner", case_material: "steel", reference: "124060" },
  ]);
  assertEquals(inCalls, 1);
  assertEquals(out.size, 1);
  assertEquals(out.get("rolex.ref.126334")?.is_sold, true);
  assertEquals(out.get("rolex.ref.126334")?.model_name, "Datejust");
});


Deno.test("caseback brand abbreviations use the catalog brand in candidate lookup", async () => {
  let brand: string | undefined;
  const admin = { rpc: (_name: string, args: { p_brand: string }) => {
    brand = args.p_brand;
    return Promise.resolve({ data: { models: [], references: [] }, error: null });
  } } as unknown as SupabaseClient;
  for (const [read, canonical] of [["JLC", "Jaeger-LeCoultre"], ["AP", "Audemars Piguet"], ["Grand Seiko", "Grand Seiko"]]) {
    await loadCandidates(admin, { brand: read!, model_family: "", variant: "", visible_dial_text: [], optional_candidate_refs: [] });
    assertEquals(brand, canonical);
  }
});


Deno.test("an unpriced reference never borrows a sibling's price cache", async () => {
  const query = { select: () => query, eq: () => query, returns: () => Promise.resolve({ error: null, data: [
    { reference: "14060", price_group_id: "rolex-submariner:unpriced" },
    { reference: "124060", price_group_id: "rolex-submariner:1" },
  ] }) };
  const admin = { from: () => query } as unknown as SupabaseClient;
  assertEquals(await loadPriceGroupId(admin, "rolex-submariner", "14060"), null);
  assertEquals(await loadPriceGroupId(admin, "rolex-submariner", "124060"), "rolex-submariner:1");
  assertEquals(await loadPriceGroupId(admin, "rolex-submariner", "unknown"), null);
});

Deno.test("a rescan shows the oldest picture that fits, and otherwise the row for its own look", async () => {
  const look = {
    model_id: "timex-t80", dial_color: "silver", case_material: "steel", bezel_type: "smooth", bezel_color: "silver",
    strap_type: "metal_bracelet",
  } as const;
  const admin = (ready: ArtworkRow[], own: ArtworkRow | null) => {
    const list = { eq: () => list, order: () => list, returns: () => Promise.resolve({ data: ready, error: null }) };
    const one = { eq: () => ({ ...list, maybeSingle: () => Promise.resolve({ data: own, error: null }) }) };
    return { from: () => ({ select: () => one }) } as unknown as SupabaseClient;
  };
  const key = (metal: string) => `timex-t80.silver.${metal}.smooth.silver.metal_bracelet`;
  const ready = (metal: string) => row({ key: key(metal), status: "ready", storage_path: `${metal}.webp` });
  assertEquals((await loadLookArtwork(admin([ready("unknown"), ready("steel")], ready("steel")), look))?.key, key("unknown"));
  const failed = row({ key: key("steel"), status: "failed" });
  assertEquals(await loadLookArtwork(admin([ready("rose_gold")], failed), look), failed);
  assertEquals(await loadLookArtwork(admin([], null), look), null);
});
