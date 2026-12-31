// Reverse image search for every scan. Google finds pages with matching photos.
// The AI then looks at the photo again and picks a name from those pages, or none.
import { namingWords } from "./match.ts";
import { plain } from "./models.ts";
import { AiError, callProvider, type PhotoPages, toBase64 } from "./read.ts";
import type { Traits } from "./types.ts";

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

const canSearch = (photo: { mime: string; bytes: Uint8Array }) =>
  photo.mime !== "image/heic" && photo.bytes.length <= MAX_BYTES;

/** A photo with no watch in it is never sent. */
const showsWatch = (t: Traits) => Boolean(t.brand) || t.dial_color !== "unknown" || t.case_shape !== "unknown";

export function needsLookup(photo: { mime: string; bytes: Uint8Array }, t: Traits): boolean {
  return canSearch(photo) && showsWatch(t);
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

/** The AI's name counts only when one page holds every word of it, so a made-up name is dropped. */
export function foundOnPages(t: Traits, pages: PhotoPages): boolean {
  const name = namingWords(t.brand, t.model_family);
  if (!t.brand || !name.length) return false;
  // "SKX 007" and "SKX007" are one name. A short name such as 5 must appear as a word.
  const compact = name.join("");
  return [...pages.same, ...pages.similar].some((page) => {
    const words = new Set(plain(page).match(/[a-z0-9]+/g) ?? []);
    const joined = plain(page).replace(/[^a-z0-9]/g, "");
    return name.every((w) => words.has(w)) || (compact.length >= 4 && joined.includes(compact));
  });
}
