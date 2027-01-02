// Reverse image search when the first read is unsure or sibling versions differ in value.
// Google finds pages with matching photos. The AI then looks at the photo again
// and picks a name from those pages, or none.
import { nameModel, namingWords } from "./match.ts";
import { brandKey, MODELS, sameBrand, wordsOf } from "./models.ts";
import { AiError, callProvider, type PhotoPages, toBase64 } from "./read.ts";
import type { CanonicalModel, Match, Traits } from "./types.ts";

export interface LookupConfig {
  readonly key: string;
  readonly timeoutMs: number;
  readonly fetchFn: typeof fetch;
}

/** Google's list price per search. The first 1,000 a month are free, so this never undercounts. */
export const LOOKUP_USD = 0.0035;
/** Google takes 10 MB of JSON, and base64 adds a third. */
const MAX_BYTES = 7 * 1024 * 1024;
const MAX_LINES = 20;

export const canSearch = (photo: { mime: string; bytes: Uint8Array }) =>
  photo.mime !== "image/heic" && photo.bytes.length <= MAX_BYTES;

/** A photo with no watch in it is never sent. */
export const showsWatch = (t: Traits) =>
  Boolean(t.brand) || t.dial_color !== "unknown" || t.case_shape !== "unknown";

export function needsLookup(photo: { mime: string; bytes: Uint8Array }, t: Traits): boolean {
  return canSearch(photo) && showsWatch(t);
}

/** Sibling versions whose values sit more than this far apart need a closer look. */
export const VALUE_GAP = 0.10;

/** True when the highest priced version is more than 10% above the lowest. */
export function valuesDifferByMoreThan(values: readonly number[], gap = VALUE_GAP): boolean {
  const priced = values.filter((v) => Number.isFinite(v) && v > 0);
  if (priced.length < 2) return false;
  return Math.max(...priced) / Math.min(...priced) > 1 + gap;
}

/**
 * skipped: photo cannot be searched, or no watch.
 * sure_value_clear: one listed model, and its priced versions sit within 10%.
 * unsure: no sure listed name, or only an umbrella name.
 * value_ambiguous: sure name, but sibling versions differ by more than 10%.
 */
export type LookupGate =
  | { readonly run: false; readonly reason: "cannot_search" | "no_watch" | "sure_value_clear" }
  | { readonly run: true; readonly reason: "unsure" | "value_ambiguous" };

/** Photo search runs only after the first read, and only when the name or the value is still open. */
export function lookupGate(
  photo: { mime: string; bytes: Uint8Array },
  t: Traits,
  match: Match,
  siblingValues: readonly number[],
): LookupGate {
  if (!canSearch(photo)) return { run: false, reason: "cannot_search" };
  if (!showsWatch(t)) return { run: false, reason: "no_watch" };
  if (match.kind !== "sure" || match.model.rank === 0) return { run: true, reason: "unsure" };
  if (valuesDifferByMoreThan(siblingValues)) return { run: true, reason: "value_ambiguous" };
  return { run: false, reason: "sure_value_clear" };
}

interface Page {
  pageTitle?: unknown;
  fullMatchingImages?: unknown[];
  partialMatchingImages?: unknown[];
}
const clean = (v: unknown) =>
  typeof v === "string" ? v.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim().slice(0, 160) : "";

export async function searchByPhoto(photo: { bytes: Uint8Array }, config: LookupConfig): Promise<PhotoPages> {
  const reply = await callProvider("Google", "https://vision.googleapis.com/v1/images:annotate", {
    method: "POST",
    headers: { "x-goog-api-key": config.key, "content-type": "application/json" },
    body: JSON.stringify({
      requests: [{ image: { content: toBase64(photo.bytes) }, features: [{ type: "WEB_DETECTION", maxResults: 15 }] }],
    }),
  }, { model: "web-detection", timeoutMs: config.timeoutMs, fetchFn: config.fetchFn });
  const answer = reply?.responses?.[0];
  // Google reports a photo it cannot read inside a 200.
  if (answer?.error) throw new AiError("failed", "Google could not search this photo.");
  const web = answer?.webDetection ?? {};
  const all = <T>(v: T[] | undefined): T[] => Array.isArray(v) ? v : [];
  const lines = (v: string[]) => [...new Set(v.filter(Boolean))].slice(0, MAX_LINES);
  // Google lists pages with no matching photo here too.
  const pages = all<Page>(web.pagesWithMatchingImages);
  const holdsPhoto = (p: Page) => all(p?.fullMatchingImages).length + all(p?.partialMatchingImages).length > 0;
  return {
    same: lines(pages.filter(holdsPhoto).map((p) => clean(p?.pageTitle))),
    similar: lines([
      ...pages.filter((p) => !holdsPhoto(p)).map((p) => clean(p?.pageTitle)),
      ...all<{ label?: unknown }>(web.bestGuessLabels).map((l) => clean(l?.label)),
      ...all<{ description?: unknown }>(web.webEntities).map((e) => clean(e?.description)),
    ]),
  };
}

/** True when a page says more than "analog watch" or the brand we already have. Anything less is not worth a second read. */
export const hasLeads = (brand: string, pages: PhotoPages): boolean =>
  pages.same.length > 0 || [...pages.similar, ...pages.text ?? []].some((title) => namingWords(brand, title).length > 0);

/** Matches a compact name only on whole-token boundaries, so "Star" never hits "Starting". */
function hasTokenRun(tokens: readonly string[], compact: string): boolean {
  for (let i = 0; i < tokens.length; i++) {
    let joined = "";
    for (let j = i; j < tokens.length && joined.length < compact.length; j++) {
      joined += tokens[j];
      if (joined === compact) return true;
    }
  }
  return false;
}

/** True when every word in `need` appears in `tokens` at least as many times (keeps "Bulgari Bulgari" from matching "Bulgari Octo"). */
function holdsAllWords(tokens: readonly string[], need: readonly string[]): boolean {
  if (need.length === 1) return tokens.includes(need[0]!);
  const counts = new Map<string, number>();
  for (const t of tokens) counts.set(t, (counts.get(t) ?? 0) + 1);
  for (const w of need) {
    const left = counts.get(w) ?? 0;
    if (left === 0) return false;
    counts.set(w, left - 1);
  }
  return true;
}

const brandTermsCache = new WeakMap<readonly CanonicalModel[], readonly { brand: string; words: string }[]>();
function brandTermsOf(models: readonly CanonicalModel[]) {
  let terms = brandTermsCache.get(models);
  if (!terms) {
    const seen = new Set<string>();
    const out: { brand: string; words: string }[] = [];
    for (const m of models) {
      const key = brandKey(m.brand);
      if (!key || seen.has(key)) continue;
      seen.add(key);
      const words = wordsOf(m.brand).join(" ");
      if (words) out.push({ brand: m.brand, words });
    }
    terms = out;
    brandTermsCache.set(models, terms);
  }
  return terms;
}

function hasBrandConflict(brand: string, pageTokens: readonly string[], models: readonly CanonicalModel[]): boolean {
  if (!brandKey(brand)) return false;
  const padded = ` ${pageTokens.join(" ")} `;
  let sawOwn = false, sawOther = false;
  for (const entry of brandTermsOf(models)) {
    if (!padded.includes(` ${entry.words} `)) continue;
    if (sameBrand(entry.brand, brand)) sawOwn = true;
    else sawOther = true;
  }
  if (!sawOwn) {
    const ownWords = wordsOf(brand).join(" ");
    if (ownWords && padded.includes(` ${ownWords} `)) sawOwn = true;
  }
  return sawOther && !sawOwn;
}

function candidateNames(brand: string, t: Traits, match?: Match): string[][] {
  if (match?.kind === "sure") {
    const names = [match.model.name, ...match.model.aliases];
    // Rank-0 umbrella names can be a single generic word ("Date", "Classic"); require a non-generic word there.
    const eligible = match.model.rank > 0 ? names : names.filter((n) => namingWords(brand, n).length > 0);
    return eligible.map(wordsOf).filter((ws) => ws.length > 0);
  }
  const ws = namingWords(brand, t.model_family);
  return ws.length ? [ws] : [];
}

/** The AI's name counts only when one non-conflicting page holds every word of it, so a made-up name is dropped. */
export function foundOnPages(
  t: Traits, pages: PhotoPages, match?: Match, models: readonly CanonicalModel[] = MODELS,
): boolean {
  const brand = match?.kind === "sure" ? match.model.brand : t.brand;
  if (!brand) return false;
  const candidates = candidateNames(brand, t, match);
  if (!candidates.length) return false;
  return [...pages.same, ...pages.similar, ...pages.text ?? []].some((page) => {
    const tokens = wordsOf(page);
    if (!tokens.length || hasBrandConflict(brand, tokens, models)) return false;
    return candidates.some((ws) => {
      if (holdsAllWords(tokens, ws)) return true;
      const compact = ws.join("");
      return compact.length >= 4 && hasTokenRun(tokens, compact);
    });
  });
}

/**
 * True when the first read already names a specific listed model, the pages confirm it,
 * and no page holding the same photo names a different listed model or conflicting brand.
 */
export function confirmedOnPages(
  t: Traits, match: Match, pages: PhotoPages, models: readonly CanonicalModel[] = MODELS,
): boolean {
  if (match.kind !== "sure" || match.model.rank === 0) return false;
  if (!foundOnPages(t, pages, match, models)) return false;
  return !pages.same.some((title) => {
    const tokens = wordsOf(title);
    if (hasBrandConflict(match.model.brand, tokens, models)) return true;
    const named = nameModel(match.model.brand, title, models);
    return named !== undefined && named.id !== match.model.id && named.rank > 0;
  });
}

/**
 * The second read with only its brand, for a first read that had none. Undefined when nothing
 * backs the brand. Similar pages do not count, because most show other watches.
 */
export function brandFromPages(
  first: Traits, second: Traits, pages: PhotoPages, models: readonly CanonicalModel[] = MODELS,
): Traits | undefined {
  const brand = wordsOf(second.brand).join(" ");
  if (first.brand || !brand) return undefined;
  const names = (line: string) => {
    const tokens = wordsOf(line);
    return ` ${tokens.join(" ")} `.includes(` ${brand} `) && !hasBrandConflict(second.brand, tokens, models);
  };
  if (!names(second.visible_dial_text.join(" ")) && !pages.same.some(names)) return undefined;
  // No page backs the model, and a guessed reference could bring it back.
  return { ...second, model_family: "", variant: "", optional_candidate_refs: [] };
}
