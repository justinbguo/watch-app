import { assert, assertEquals, assertRejects } from "@std/assert";
import { lookupConfig } from "../ai.ts";
import { brandFromPages, confirmedOnPages, foundOnPages, lookupGate, needsLookup, searchByPhoto, valuesDifferByMoreThan } from "./lookup.ts";
import { matchModel, namingWords } from "./match.ts";
import { MODELS } from "./models.ts";
import { AiError } from "./read.ts";
import type { CanonicalModel, Match, Traits } from "./types.ts";

const photo = { mime: "image/jpeg", bytes: new Uint8Array([1, 2, 3]) };
const traits = (t: Partial<Traits>): Traits => ({
  brand: "Seiko", model_family: "", variant: "", dial_color: "white", bezel_type: "unknown", bezel_color: "unknown",
  complications: [], case_shape: "round", case_material: "steel", strap_type: "leather", visible_dial_text: [],
  optional_candidate_refs: [], ...t,
});

Deno.test("every photo of a watch can be searched, whatever the AI's confidence", () => {
  assertEquals(needsLookup(photo, traits({ model_family: "Prospex" })), true);
  assertEquals(needsLookup(photo, traits({ model_family: "Selection" })), true);
});

const sure = (id: string, rank: 0 | 1 | 2 = 2): Match => ({
  kind: "sure",
  model: { id, brand: "Rolex", name: "Submariner", aliases: [], rank } satisfies CanonicalModel,
});

Deno.test("photo search runs only when the name is unsure or sibling values differ by more than 10%", () => {
  const watch = traits({ brand: "Rolex", model_family: "Submariner" });
  assertEquals(lookupGate(photo, watch, sure("rolex-submariner"), [1000, 1050]), {
    run: false, reason: "sure_value_clear",
  });
  assertEquals(lookupGate(photo, watch, sure("rolex-submariner"), [1000, 1200]), {
    run: true, reason: "value_ambiguous",
  });
  assertEquals(lookupGate(photo, watch, { kind: "choose", options: [] }, []), { run: true, reason: "unsure" });
  assertEquals(lookupGate(photo, watch, { kind: "unlisted", brand: "Kurono", name: "Toki" }, []), {
    run: true, reason: "unsure",
  });
  assertEquals(lookupGate(photo, watch, sure("rolex-oyster-perpetual", 0), [1000, 1010]), {
    run: true, reason: "unsure",
  });
  assertEquals(valuesDifferByMoreThan([1000, 1100]), false);
  assertEquals(valuesDifferByMoreThan([1000, 1101]), true);
  assertEquals(valuesDifferByMoreThan([1000]), false);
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

Deno.test("foundOnPages checks listed model names, brand conflicts, and whole-token runs", () => {
  // Listed models whose names are generic words or repeat the brand name still verify.
  const dayDate = traits({ brand: "Rolex", model_family: "Day-Date" });
  const dayDateMatch = matchModel(dayDate, MODELS, []);
  assertEquals(foundOnPages(dayDate, { same: ["Rolex Day-Date 40 review"], similar: [] }, dayDateMatch, MODELS), true);
  assertEquals(foundOnPages(dayDate, { same: ["Rolex President 18038"], similar: [] }, dayDateMatch, MODELS), true);

  const bulgari = traits({ brand: "Bulgari", model_family: "Bulgari Bulgari" });
  const bulgariMatch = matchModel(bulgari, MODELS, []);
  assertEquals(foundOnPages(bulgari, { same: ["Bulgari Bulgari 38mm"], similar: [] }, bulgariMatch, MODELS), true);
  assertEquals(foundOnPages(bulgari, { same: ["Bulgari Octo Finissimo"], similar: [] }, bulgariMatch, MODELS), false);

  // Variant bypass: matched model is Cocktail Time, so a plain Presage page does not confirm it.
  const variant = traits({ brand: "Seiko", model_family: "Presage", variant: "Cocktail Time" });
  const variantMatch = matchModel(variant, MODELS, []);
  assertEquals(foundOnPages(variant, { same: ["Seiko Presage SARY 055"], similar: [] }, variantMatch, MODELS), false);
  assertEquals(foundOnPages(variant, { same: ["Seiko Cocktail Time SRPB43"], similar: [] }, variantMatch, MODELS), true);

  // Rank-0 generic umbrella ("Date") does not match any page that happens to say "Date".
  const rolexDate = traits({ brand: "Rolex", model_family: "Date" });
  const rolexDateMatch = matchModel(rolexDate, MODELS, []);
  assertEquals(foundOnPages(rolexDate, { same: ["Rolex Submariner Date"], similar: [] }, rolexDateMatch, MODELS), false);

  // Brand conflict: another watch brand without our brand cannot confirm our model.
  const tudorSub = traits({ brand: "Tudor", model_family: "Submariner" });
  const tudorSubMatch = matchModel(tudorSub, MODELS, []);
  assertEquals(foundOnPages(tudorSub, { same: ["Rolex Submariner 124060"], similar: [] }, tudorSubMatch, MODELS), false);
  assertEquals(foundOnPages(tudorSub, { same: ["Tudor Submariner vs Rolex Submariner"], similar: [] }, tudorSubMatch, MODELS), true);

  // Compact matching uses whole-token boundaries, never substrings inside unrelated words.
  assertEquals(foundOnPages(traits({ brand: "Orient", model_family: "Star" }), { same: ["Starting your watch collection"], similar: [] }), false);
  assertEquals(foundOnPages(traits({ brand: "Seiko", model_family: "Tuna" }), { same: ["Fortunate finds"], similar: [] }), false);
  assertEquals(foundOnPages(traits({ brand: "Tudor", model_family: "Style" }), { same: ["Luxury lifestyle guide"], similar: [] }), false);
});

Deno.test("confirmedOnPages skips the second read only when a specific listed model is cleanly confirmed", () => {
  const sub = traits({ brand: "Rolex", model_family: "Submariner" });
  const subMatch = matchModel(sub, MODELS, []);
  assertEquals(confirmedOnPages(sub, subMatch, { same: ["Rolex Submariner 124060 review"], similar: [] }, MODELS), true);
  // A same page naming a different listed model blocks skipping.
  assertEquals(
    confirmedOnPages(sub, subMatch, { same: ["Rolex Submariner review", "Rolex Sea-Dweller 126600"], similar: [] }, MODELS),
    false,
  );
  // A same page naming a conflicting brand blocks skipping even if similar mentions ours.
  assertEquals(
    confirmedOnPages(sub, subMatch, { same: ["Casio AMW-910 review"], similar: ["Rolex Submariner"] }, MODELS),
    false,
  );
  // Rank-0 umbrellas and unlisted models never skip.
  const op = traits({ brand: "Rolex", model_family: "Oyster Perpetual" });
  assertEquals(confirmedOnPages(op, matchModel(op, MODELS, []), { same: ["Rolex Oyster Perpetual"], similar: [] }, MODELS), false);
  const unlisted = traits({ brand: "Kurono", model_family: "Toki" });
  assertEquals(confirmedOnPages(unlisted, matchModel(unlisted, MODELS, []), { same: ["Kurono Toki"], similar: [] }, MODELS), false);
});

Deno.test("a brand alone counts when the dial or a page with this photo shows it", () => {
  const first = traits({ brand: "" });
  const second = traits({ brand: "Armitron", model_family: "Day Date 20", variant: "Two-tone", optional_candidate_refs: ["20/1925"] });
  const same = { same: ["Armitron two-tone watch"], similar: [] };
  const bare = { ...second, model_family: "", variant: "", optional_candidate_refs: [] };
  assertEquals(brandFromPages(first, second, same), bare);
  const onDial = { ...second, visible_dial_text: ["ARMITRON", "QUARTZ"] };
  assertEquals(brandFromPages(first, onDial, { same: [], similar: ["Watch"] }), { ...bare, visible_dial_text: onDial.visible_dial_text });
  // A look-alike page, a missing brand and a brand the first read already had change nothing.
  assertEquals(brandFromPages(first, second, { same: [], similar: ["Armitron watch"] }), undefined);
  assertEquals(brandFromPages(first, traits({ brand: "" }), same), undefined);
  assertEquals(brandFromPages(traits({ brand: "Seiko" }), second, same), undefined);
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
