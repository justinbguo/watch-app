import { assert, assertEquals, assertRejects } from "@std/assert";
import { lookupConfig } from "../ai.ts";
import { isBetterName, needsLookup, searchByPhoto } from "./lookup.ts";
import { namingWords } from "./match.ts";
import { AiError } from "./read.ts";
import type { Match, Traits } from "./types.ts";

const photo = { mime: "image/jpeg", bytes: new Uint8Array([1, 2, 3]) };
const traits = (t: Partial<Traits>): Traits => ({
  brand: "Seiko", model_family: "", variant: "", dial_color: "white", bezel_type: "unknown", bezel_color: "unknown",
  complications: [], case_shape: "round", case_material: "steel", strap_type: "leather", visible_dial_text: [],
  optional_candidate_refs: [], ...t,
});
const reading = (name_confidence: number, t: Partial<Traits> = {}) => ({ name_confidence, traits: traits(t) });
const named: Match = { kind: "unlisted", brand: "Seiko", name: "Presage" };
const nameless: Match = { kind: "unlisted", brand: "Seiko", name: "" };

Deno.test("only an unsure or missing name is looked up", () => {
  assertEquals(needsLookup(photo, reading(0.9), named, 0.7), false);
  assertEquals(needsLookup(photo, reading(0.5), named, 0.7), true);
  assertEquals(needsLookup(photo, reading(0.99), nameless, 0.7), true);
});

Deno.test("a photo with no watch, or one Google cannot read, is never sent", () => {
  const nothing = { brand: "", dial_color: "unknown", case_shape: "unknown" } as const;
  assertEquals(needsLookup(photo, reading(0, nothing), { kind: "unknown" }, 0.7), false);
  assertEquals(needsLookup({ ...photo, mime: "image/heic" }, reading(0), nameless, 0.7), false);
  assertEquals(needsLookup({ ...photo, bytes: new Uint8Array(8 * 1024 * 1024) }, reading(0), nameless, 0.7), false);
});

Deno.test("words that only describe a watch are not a name", () => {
  assertEquals(namingWords("Seiko", "Seiko Automatic Power Reserve"), []);
  assertEquals(namingWords("Seiko", "Automatic 21 Jewels"), []);
  assertEquals(namingWords("Montblanc", "1858 Automatic"), ["1858"]);
});

Deno.test("a new name needs a page that says it, and more confidence than the first", () => {
  const pages = ["Seiko Presage SARY 055 review", "Best watches of 2025"];
  const second = (name: string, sure = 0.9) => reading(sure, { model_family: name });
  assertEquals(isBetterName(reading(0.3), second("Presage"), pages, false), true);
  assertEquals(isBetterName(reading(0.3), second("SARY055"), pages, false), true);
  assertEquals(isBetterName(reading(0.3), second("Cocktail Time"), pages, false), false);
  assertEquals(isBetterName(reading(0.3), second("5"), pages, false), false);
  assertEquals(isBetterName(reading(0.6), second("Presage", 0.5), pages, false), false);
  assertEquals(isBetterName(reading(0.6), second("Presage", 0.5), pages, true), true);
  assertEquals(isBetterName(reading(0.1), second("Automatic"), ["Seiko Automatic"], true), false);
});

Deno.test("titles come back clean, once each, and the key stays out of the address", async () => {
  let asked = "", key = "";
  const answer = (body: unknown, status = 200) => ((url: string, init: RequestInit) => {
    asked = url;
    key = new Headers(init.headers).get("x-goog-api-key")!;
    return Promise.resolve(Response.json(body, { status }));
  }) as typeof fetch;
  const search = (body: unknown, status?: number) =>
    searchByPhoto(photo, { key: "g-key", below: 0.7, timeoutMs: 1000, fetchFn: answer(body, status) });
  const page = { url: "https://a.example", pageTitle: "<b>Seiko</b>  Presage" };
  const webDetection = { pagesWithMatchingImages: [page, page, { url: "x" }], bestGuessLabels: [{ label: "seiko presage" }], webEntities: [{ description: "Watch" }] };
  assertEquals(await search({ responses: [{ webDetection }] }), ["Seiko Presage", "seiko presage", "Watch"]);
  assert(!asked.includes("g-key") && key === "g-key");
  assertEquals(await search({ responses: [{}] }), []);
  // Google reports a photo it cannot read inside a 200.
  assertEquals((await assertRejects(() => search({ responses: [{ error: { code: 3 } }] }), AiError)).code, "failed");
  assertEquals((await assertRejects(() => search({ error: { message: "API key not valid." } }, 400), AiError)).code, "bad_key");
});

Deno.test("with no Google key there is no lookup", () => {
  assertEquals(lookupConfig(() => undefined), undefined);
  assertEquals(lookupConfig((n) => n === "GOOGLE_VISION_API_KEY" ? "k" : undefined)?.below, 0.9);
});
