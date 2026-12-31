// Reverse image search for a photo the AI could not name with confidence.
// Google finds pages with matching photos. The AI then looks at the photo again with their titles.
import { namingWords } from "./match.ts";
import { plain } from "./models.ts";
import { AiError, callProvider, type Reading, toBase64 } from "./read.ts";
import type { Match, Traits } from "./types.ts";

export interface LookupConfig {
  readonly key: string;
  /** A name the AI is less sure of than this is looked up. */
  readonly below: number;
  readonly timeoutMs: number;
  readonly fetchFn: typeof fetch;
}

/** Google's list price per search. The first 1,000 a month are free, so this never undercounts. */
export const LOOKUP_USD = 0.0035;
/** Google takes 10 MB of JSON, and base64 adds a third. */
const MAX_BYTES = 7 * 1024 * 1024;
const MAX_LINES = 20;

const canSearch = (photo: { mime: string; bytes: Uint8Array }) =>
  photo.mime !== "image/heic" && photo.bytes.length <= MAX_BYTES;

/** A photo with no watch in it is never sent. */
const showsWatch = (t: Traits) => Boolean(t.brand) || t.dial_color !== "unknown" || t.case_shape !== "unknown";

export function needsLookup(
  photo: { mime: string; bytes: Uint8Array }, read: Pick<Reading, "traits" | "name_confidence">, match: Match, below: number,
): boolean {
  if (!canSearch(photo) || !showsWatch(read.traits)) return false;
  const isNameless = match.kind === "unknown" || (match.kind === "unlisted" && !match.name);
  return isNameless || read.name_confidence < below;
}

const clean = (v: unknown) =>
  typeof v === "string" ? v.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim().slice(0, 160) : "";

/** Page titles first, then Google's own labels. [] when nothing on the web looks like the photo. */
export async function searchByPhoto(photo: { bytes: Uint8Array }, config: LookupConfig): Promise<string[]> {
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
  return [
    ...new Set([
      ...all<{ pageTitle?: unknown }>(web.pagesWithMatchingImages).map((p) => clean(p?.pageTitle)),
      ...all<{ label?: unknown }>(web.bestGuessLabels).map((l) => clean(l?.label)),
      ...all<{ description?: unknown }>(web.webEntities).map((e) => clean(e?.description)),
    ].filter(Boolean)),
  ].slice(0, MAX_LINES);
}

/** The second look wins only with more confidence and a name that the pages really contain. */
export function isBetterName(
  first: Pick<Reading, "name_confidence">, second: Pick<Reading, "traits" | "name_confidence">, pages: readonly string[],
  isFirstNameless: boolean,
): boolean {
  const { brand, model_family } = second.traits;
  const name = namingWords(brand, model_family);
  if (!brand || !name.length) return false;
  const isFound = pages.some((page) => {
    const words = new Set(plain(page).match(/[a-z0-9]+/g) ?? []), joined = plain(page).replace(/[^a-z0-9]/g, "");
    // "SKX 007" and "SKX007" are one name. A short word such as 5 must stand alone.
    return name.every((w) => words.has(w) || (w.length >= 4 && joined.includes(w)));
  });
  return isFound && (isFirstNameless || second.name_confidence > first.name_confidence);
}
