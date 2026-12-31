import { assert, assertEquals, assertRejects } from "@std/assert";
import { lookupConfig } from "../ai.ts";
import { foundOnPages, needsLookup, searchByPhoto } from "./lookup.ts";
import { namingWords } from "./match.ts";
import { AiError } from "./read.ts";
import type { Traits } from "./types.ts";

const photo = { mime: "image/jpeg", bytes: new Uint8Array([1, 2, 3]) };
const traits = (t: Partial<Traits>): Traits => ({
  brand: "Seiko", model_family: "", variant: "", dial_color: "white", bezel_type: "unknown", bezel_color: "unknown",
  complications: [], case_shape: "round", case_material: "steel", strap_type: "leather", visible_dial_text: [],
  optional_candidate_refs: [], ...t,
});

Deno.test("every photo of a watch is searched, whatever the AI's confidence", () => {
  assertEquals(needsLookup(photo, traits({ model_family: "Prospex" })), true);
  assertEquals(needsLookup(photo, traits({ model_family: "Selection" })), true);
});

Deno.test("a photo with no watch, or one Google cannot read, is never sent", () => {
  const nothing = traits({ brand: "", dial_color: "unknown", case_shape: "unknown" });
  assertEquals(needsLookup(photo, nothing), false);
  assertEquals(needsLookup({ ...photo, mime: "image/heic" }, traits({})), false);
  assertEquals(needsLookup({ ...photo, bytes: new Uint8Array(8 * 1024 * 1024) }, traits({})), false);
});

Deno.test("words that only describe a watch are not a name", () => {
  assertEquals(namingWords("Seiko", "Seiko Automatic Power Reserve"), []);
  assertEquals(namingWords("Seiko", "Automatic 21 Jewels"), []);
  assertEquals(namingWords("Seiko", "Power Reserve Indicator"), []);
  assertEquals(namingWords("Seiko", "Automatic Indicator"), ["indicator"]);
  assertEquals(namingWords("Montblanc", "1858 Automatic"), ["1858"]);
});

Deno.test("the AI's pick counts only when a page holds it", () => {
  const pages = { same: ["Seiko Presage SARY 055 review"], similar: ["Best watches of 2025", "SKX007 vs SKX009"] };
  assertEquals(foundOnPages(traits({ model_family: "Presage" }), pages), true);
  assertEquals(foundOnPages(traits({ model_family: "SARY055" }), pages), true);
  assertEquals(foundOnPages(traits({ model_family: "SKX 007" }), pages), true);
  assertEquals(foundOnPages(traits({ model_family: "Cocktail Time" }), pages), false);
  assertEquals(foundOnPages(traits({ model_family: "5" }), pages), false);
  assertEquals(foundOnPages(traits({ model_family: "Automatic Power Reserve" }), { same: ["Seiko Automatic Power Reserve"], similar: [] }), false);
  assertEquals(foundOnPages(traits({ brand: "", model_family: "Presage" }), pages), false);
});

Deno.test("titles come back clean, once each, and the key stays out of the address", async () => {
  let asked = "", key = "";
  const answer = (body: unknown, status = 200) => ((url: string, init: RequestInit) => {
    asked = url;
    key = new Headers(init.headers).get("x-goog-api-key")!;
    return Promise.resolve(Response.json(body, { status }));
  }) as typeof fetch;
  const search = (body: unknown, status?: number) =>
    searchByPhoto(photo, { key: "g-key", timeoutMs: 1000, fetchFn: answer(body, status) });
  const page = { url: "https://a.example", pageTitle: "<b>Seiko</b>  Presage", partialMatchingImages: [{ url: "p" }] };
  const webDetection = { pagesWithMatchingImages: [page, page, { url: "x" }, { url: "y", pageTitle: "Best watches" }], bestGuessLabels: [{ label: "seiko presage" }], webEntities: [{ description: "Watch" }] };
  assertEquals(await search({ responses: [{ webDetection }] }), { same: ["Seiko Presage"], similar: ["Best watches", "seiko presage", "Watch"] });
  assert(!asked.includes("g-key") && key === "g-key");
  assertEquals(await search({ responses: [{}] }), { same: [], similar: [] });
  assertEquals((await assertRejects(() => search({ responses: [{ error: { code: 3 } }] }), AiError)).code, "failed");
  assertEquals((await assertRejects(() => search({ error: { message: "API key not valid." } }, 400), AiError)).code, "bad_key");
});

Deno.test("with no Google key there is no lookup", () => {
  assertEquals(lookupConfig(() => undefined), undefined);
  assertEquals(lookupConfig((n) => n === "GOOGLE_VISION_API_KEY" ? "k" : undefined)?.timeoutMs, 8000);
});
