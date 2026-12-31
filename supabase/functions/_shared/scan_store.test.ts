import { assertEquals } from "@std/assert";
import { CanonicalModel, CloseMatch } from "./scan/types.ts";
import { ArtworkRow, artworkState, drawableModelIds, memoryKey } from "./scan_store.ts";

Deno.test("a name is remembered under lowercase words, one row per brand and name", () => {
  assertEquals(memoryKey("Timex", "T80"), "timex.t80");
  assertEquals(memoryKey("Seiko", "Prospex Diver"), "seiko.prospex-diver");
  assertEquals(memoryKey("Timex", "T80"), memoryKey("  TIMEX ", "t80"));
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
