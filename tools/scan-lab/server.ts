// Prototype. Local only: binds to 127.0.0.1 and keeps everything in ./data.
import { drawWatch, lookKey } from "../../supabase/functions/_shared/scan/artwork.ts";
import { readTwice, scanAiConfig } from "../../supabase/functions/_shared/ai.ts";
import { settle } from "../../supabase/functions/_shared/scan/agree.ts";
import { AiError, PRICED_MODELS } from "../../supabase/functions/_shared/scan/read.ts";
import type { Watch } from "./db.ts";
import { findPrice } from "./find-price.ts";
import { Jobs } from "./jobs.ts";
import { buildKnown } from "./known.ts";
import { checkModel } from "./model-check.ts";
import { listModels } from "./openai.ts";
import type { Price } from "./price.ts";
import {
  cutoutFor, isOtherWatch, lookFor, reviewKey, type Scan, styleFor, type Subject, subjectOf,
} from "./scan.ts";
import { SEED } from "./seed.ts";
import { DATA, hashOf, openDatabase } from "./setup.ts";

const PORT = Number(Deno.env.get("SCAN_LAB_PORT") || 8787);
const KEY = Deno.env.get("OPENAI_API_KEY") ?? "";
const PRICE_DAYS = 7;
const here = new URL(".", import.meta.url).pathname;
const db = await openDatabase();
await Deno.mkdir(`${DATA}artwork`, { recursive: true });
let known = buildKnown(db.everyWatch());
const jobs = new Jobs();

const photoPath = (id: string) => `${DATA}photos/${id}.jpg`;
const artworkPath = (key: string) => `${DATA}artwork/${key}.webp`;
class Bad extends Error {}

const priced = (s: Scan, w: Subject) => ({
  brand: w.brand, modelKey: w.known.id, metal: s.traits?.case_material ?? "unknown", reference: w.reference,
});
const isFresh = (p?: Price) => !!p && Date.now() - Date.parse(p.at) < PRICE_DAYS * 864e5;

function startPrice(s: Scan, w: Subject, ai: string) {
  const what = priced(s, w);
  return jobs.start(`price:${db.priceKey(what)}`, async () => {
    const ask = { model: ai, key: KEY };
    db.putPrice(what, await findPrice(ask, { ...w, metal: what.metal }, (r) => isOtherWatch(r, w, what.metal, known)));
  });
}
function startPicture(s: Scan, w: Subject) {
  const look = lookFor(s, w);
  if (!look) throw new Bad("Scan this photo again first.");
  const key = lookKey(look);
  return jobs.start(`picture:${key}`, async () => {
    const { webp, usd } = await drawWatch({
      model: w.known, look,
      photo: { mime: "image/jpeg", bytes: await Deno.readFile(photoPath(s.id)) },
      style: { mime: "image/png", bytes: await Deno.readFile(styleFor(w.known, known).image) },
    }, { openaiKey: KEY });
    await Deno.writeFile(artworkPath(key), webp);
    db.putDrawing(key, usd);
  });
}
function startCheck(brand: string, name: string, ai: string) {
  jobs.start(`check:${reviewKey(brand, name)}`, async () => {
    const row = { brand, name, at: new Date().toISOString() };
    const old = db.review(brand, name);
    if (old && old.status !== "unchecked") return db.putReview({ ...old, usd: 0, at: row.at });
    try {
      const { status, sources, usd } = await checkModel({ model: ai, key: KEY }, brand, name);
      db.putReview({ ...row, status, sources, usd, note: "" });
    } catch (e) {
      // It still belongs in the queue: a person can look it up.
      db.putReview({ ...row, status: "unchecked", sources: [], usd: 0, note: e instanceof AiError ? e.message : "The web check failed." });
      if (!(e instanceof AiError)) throw e;
    }
  });
}

/** Fetches what a new answer still lacks. Called only after a scan or a choice, never on open. */
function follow(s: Scan, ai: string) {
  if (!KEY) return;
  if (s.match?.kind === "unlisted" && s.match.name && !s.picked && !s.truth) startCheck(s.match.brand, s.match.name, ai);
  const w = subjectOf(s, known);
  if (!w) return;
  const look = lookFor(s, w);
  if (look && !cutoutFor(look, known) && !db.hasDrawing(lookKey(look))) startPicture(s, w);
  if (!isFresh(db.price(priced(s, w)))) startPrice(s, w, ai);
}

async function run(scan: Scan, ai: string) {
  if (!KEY) return;
  if (!PRICED_MODELS.includes(ai)) throw new Bad("Choose an AI model first.");
  const start = performance.now();
  try {
    const bytes = await Deno.readFile(photoPath(scan.id));
    // The same two readers and the same rule as the server.
    const read = await readTwice({ mime: "image/jpeg", bytes }, [], { ...scanAiConfig(() => undefined), openaiKey: KEY, timeoutMs: 30_000 });
    const { traits, match } = settle(read.strong, read.second, known.models, known.refs);
    Object.assign(scan, { traits, match, usd: read.usd, model: read.model, error: undefined, picked: undefined });
  } catch (e) {
    if (!(e instanceof AiError)) throw e;
    scan.error = e.message; // The photo and any earlier answer stay, so nothing is lost.
  }
  scan.ms = Math.round(performance.now() - start);
}

function artworkOf(s: Scan, w: Subject) {
  const look = lookFor(s, w);
  if (!look) return { status: "none" };
  const cutout = cutoutFor(look, known), key = lookKey(look);
  if (cutout) return { status: "ready", url: `/cutout/${cutout}` };
  if (db.hasDrawing(key)) return { status: "ready", url: `/artwork/${key}.webp`, drawn: true };
  return jobs.state(`picture:${key}`) ?? { status: "none" };
}

function viewOf(s: Scan) {
  const w = subjectOf(s, known);
  const m = s.match;
  const exact = w && db.price(priced(s, w));
  return {
    id: s.id, at: s.at, source: s.source, error: s.error, model: s.model, usd: s.usd, ms: s.ms,
    traits: s.traits, match: m, saved: s.truth, isOld: !s.traits && !!s.answers && Object.keys(s.answers).length > 0,
    answer: w && { brand: w.brand, model: w.model, reference: w.reference },
    artwork: w && artworkOf(s, w),
    // Until this reference has its own value, the model's value says more than nothing.
    price: exact ?? (w?.reference ? db.price(priced(s, { ...w, reference: "" })) : undefined),
    isReferencePrice: !!w?.reference && !!exact,
    priceJob: w && jobs.state(`price:${db.priceKey(priced(s, w))}`),
    checkJob: m?.kind === "unlisted" ? jobs.state(`check:${reviewKey(m.brand, m.name)}`) : undefined,
    review: m?.kind === "unlisted" && m.name ? db.review(m.brand, m.name) : undefined,
  };
}

const str = (v: unknown, max = 120) => String(v ?? "").trim().slice(0, max);
const findScan = (id: unknown): Scan => {
  const s = db.scans().find((s) => s.id === id);
  if (!s) throw new Bad("That scan no longer exists.");
  return s;
};

/** Brand and model are enough. A reference also links the scan to a watch on file, when only one fits. */
function save(scan: Scan, b: { brand?: unknown; model?: unknown; reference?: unknown }) {
  const truth = { brand: str(b.brand), model: str(b.model), reference: str(b.reference) };
  if (!truth.brand || !truth.model) throw new Bad("Brand and model are required.");
  if (truth.reference && !/\d/.test(truth.reference)) throw new Bad("A reference has at least one number. Leave it empty if you don't know it.");
  let added = false;
  db.transaction(() => {
    db.putScan({ ...scan, truth });
    db.unlinkScan(scan.id);
    if (truth.reference) {
      const d = { ...truth, dial: scan.traits?.dial_color ?? "unknown" };
      const r = db.resolve(d);
      if (r.kind === "known" || r.kind === "new") {
        const saved = db.saveWatch(d, r.kind === "known" ? r.watch.id : undefined);
        added = saved.added;
        db.linkScan(scan.id, saved.watch.id, scan.hash);
        db.addPicture({
          watchId: saved.watch.id, path: photoPath(scan.id), hash: scan.hash, rights: "unverified", source: scan.source,
        }, false);
      }
    }
    db.prune();
  });
  if (added) known = buildKnown(db.everyWatch());
}

async function models(): Promise<{ models: string[]; note?: string }> {
  if (!KEY) return { models: [] };
  try {
    return { models: await listModels(KEY) };
  } catch (e) {
    if (!(e instanceof AiError)) throw e;
    return { models: PRICED_MODELS, note: e.message };
  }
}

async function api(path: string, req: Request): Promise<unknown> {
  if (path === "/api/state") {
    return {
      hasKey: !!KEY, watchCount: db.count(), modelCount: known.models.length,
      scans: (db.scans() as Scan[]).map(viewOf).reverse(), reviews: db.reviews(),
    };
  }
  if (path === "/api/models") return await models();
  if (path === "/api/lookup") {
    // The dataset files some watches under a neighbor's name, so the mapped model wins.
    const modelOf = (w: Watch) => known.models.find((m) => m.id === known.refs.find((r) => r.id === w.id)?.model_id);
    return db.search(new URL(req.url).searchParams.get("q") ?? "").map((w) => ({
      brand: w.brand, model: modelOf(w)?.name ?? w.model, reference: w.reference, name: w.name || w.model, dial: w.dial,
    }));
  }
  if (req.method !== "POST") throw new Bad("Unknown request.");
  const b = await req.json();
  const ai = str(b.model_used);

  if (path === "/api/scan") {
    const bytes = Uint8Array.from(atob(str(b.jpeg, 12_000_000)), (c) => c.charCodeAt(0));
    if (bytes[0] !== 0xff || bytes[1] !== 0xd8) throw new Bad("Expected a JPEG.");
    if (KEY && !PRICED_MODELS.includes(ai)) throw new Bad("Choose an AI model first.");
    const scan: Scan = {
      id: crypto.randomUUID(), hash: await hashOf(bytes), at: new Date().toISOString(), source: str(b.source, 300),
      usd: 0, ms: 0, model: "",
    };
    await Deno.writeFile(photoPath(scan.id), bytes);
    await run(scan, ai);
    db.putScan({ ...scan });
    if (!scan.error) follow(scan, ai);
    return { id: scan.id };
  }
  const scan = findScan(b.id);
  if (path === "/api/rerun") {
    await run(scan, ai);
    db.putScan({ ...scan });
    if (!scan.error) follow(scan, ai);
    return {};
  }
  if (path === "/api/pick") {
    const m = scan.match;
    const close = m?.kind === "sure" ? m.refine : m?.kind === "choose" ? m.options : [];
    const pick = close.find((c) => c.model_id === b.model_id && c.reference_id === (b.reference_id ?? null));
    const model = known.models.find((x) => x.id === pick?.model_id);
    if (!pick || !model) throw new Bad("That choice is no longer there. Scan the photo again.");
    scan.picked = { brand: model.brand, model: model.name, reference: pick.reference ?? "" };
    // A saved answer beats a pick, so a new pick has to replace what was saved.
    if (scan.truth) save(scan, scan.picked);
    else db.putScan({ ...scan });
    follow(findScan(scan.id), ai);
    return {};
  }
  if (path === "/api/price" || path === "/api/picture") {
    const w = subjectOf(scan, known);
    if (!w) throw new Bad("Choose or save a brand and model first.");
    if (!KEY) throw new Bad("This needs an OpenAI key.");
    if (path === "/api/picture") startPicture(scan, w);
    else if (!PRICED_MODELS.includes(ai)) throw new Bad("Choose an AI model first.");
    else startPrice(scan, w, ai);
    return {};
  }
  if (path === "/api/save") {
    save(scan, b);
    return {};
  }
  if (path === "/api/delete") {
    db.transaction(() => {
      db.removePicture(photoPath(scan.id));
      db.deleteScan(scan.id);
      db.prune();
    });
    await Deno.remove(photoPath(scan.id));
    return {};
  }
  throw new Bad("Unknown request.");
}

const file = async (path: string, type: string) =>
  new Response(await Deno.readFile(path), { headers: { "content-type": type, "cache-control": "no-cache" } });

Deno.serve({ hostname: "127.0.0.1", port: PORT }, async (req) => {
  const { pathname, host } = new URL(req.url);
  const origin = req.headers.get("origin");
  // Other sites open in the same browser must not reach this server or spend the key.
  if (
    ![`127.0.0.1:${PORT}`, `localhost:${PORT}`].includes(host) ||
    (origin && origin !== `http://${host}`)
  ) return new Response("Forbidden", { status: 403 });
  try {
    const name = pathname.slice(pathname.lastIndexOf("/") + 1);
    if (pathname === "/") return await file(`${here}page.html`, "text/html; charset=utf-8");
    if (pathname.startsWith("/cutout/")) {
      const v = SEED.find((v) => v.id === name);
      if (v) return await file(v.image, "image/png");
    }
    // Both names are looked up in the database, so a path can't point anywhere else.
    if (pathname.startsWith("/artwork/") && db.hasDrawing(name.replace(/\.webp$/, ""))) {
      return await file(artworkPath(name.replace(/\.webp$/, "")), "image/webp");
    }
    if (pathname.startsWith("/photo/") && db.scans().some((s) => s.id === name)) return await file(photoPath(name), "image/jpeg");
    if (pathname.startsWith("/api/")) return Response.json(await api(pathname, req));
    return new Response("Not found", { status: 404 });
  } catch (e) {
    const isExpected = e instanceof Bad || e instanceof AiError;
    if (!isExpected) console.error(e);
    return Response.json({ error: e instanceof Error ? e.message : String(e) }, { status: isExpected ? 400 : 500 });
  }
});
