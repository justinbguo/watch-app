// Reads and compares reference numbers. A scan never shows one: only a person can say which version they own.
import { nameModel } from "./match.ts";
import { brandKey, MODELS, plain } from "./models.ts";
import type { CanonicalModel } from "./types.ts";

const MIN_CONFIRMING_SELLERS = 3;

export const refKey = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");
export const words = (s: string): string[] => plain(s).match(/[a-z0-9]+/g) ?? [];
const wordsIn = (title: string) => title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*[A-Za-z0-9]/g) ?? [];

export function pageKey(url: string): string {
  try {
    const u = new URL(url);
    if (!/^https?:$/.test(u.protocol)) return "";
    return u.hostname.replace(/^www\./, "") + u.pathname.replace(/\/$/, "");
  } catch {
    return "";
  }
}
export const siteOf = (url: string) => pageKey(url).split("/")[0]!;
/** Two eBay sellers are two sellers, though they share a site. */
export const sellerOf = (l: { url: string; seller?: string }) => l.seller ?? siteOf(l.url);

const ROMAN: Record<string, string> = { ii: "2", iii: "3", iv: "4" };
/** Every word of `name` must appear in `title` as a whole token (or joined multi-word form like Air-King <-> AirKing). */
export function isNamed(name: string, title: string): boolean {
  const need = words(name);
  if (!need.length) return false;
  const has = words(title);
  if (has.includes(need.join(""))) return true;
  const hasToken = (w: string) =>
    has.includes(w) ||
    (Object.hasOwn(ROMAN, w) && has.includes(ROMAN[w]!)) ||
    (w.length > 3 && has.some((_, i) => i + 1 < has.length && has[i]! + has[i + 1]! === w));
  return need.every(hasToken);
}

const BRAND_ALIASES: Record<string, readonly (readonly string[])[]> = {
  nomosglashutte: [["nomos"]],
  alangesohne: [["lange", "sohne"], ["lange", "soehne"]],
  jaegerlecoultre: [["jaeger", "lecoultre"], ["jlc"]],
  bulgari: [["bulgari"], ["bvlgari"]],
};
export function hasBrand(brand: string, title: string): boolean {
  if (isNamed(brand, title)) return true;
  const alts = BRAND_ALIASES[brandKey(brand)];
  if (!alts) return false;
  const has = words(title);
  return alts.some((alt) => alt.every((w) => has.includes(w)));
}

/** A picked or typed reference, or null when the text cannot be one. It reaches a prompt and a shared key. */
export function cleanReference(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim().replace(/\s+/g, " ");
  const parts = text.split(" ");
  const isCode = parts.length <= 4 && parts.every((w) => /\d/.test(w) || w.length <= 4);
  return isCode && /^[A-Za-z0-9][A-Za-z0-9 .\/-]{2,29}$/.test(text) && /\d{2}/.test(refKey(text)) ? text.toUpperCase() : null;
}

// Shapes these makers use for movements and modules, and never for a watch.
const MOVEMENTS: Record<string, RegExp> = {
  casio: /^\d{3,4}$/, citizen: /^([a-z]\d{3}|\d{4})$/, seiko: /^\d[a-z0-9]\d{2}$/, bulova: /^\d{3}$/,
};
/** True for a number that names what is inside the watch, such as Casio 3208 or Citizen U600. */
export const isMovementNumber = (brand: string, reference: string): boolean =>
  MOVEMENTS[refKey(brand)]?.test(refKey(reference)) ?? false;
/** True when the seller calls this number a movement: "Omega Seamaster Cal. 1040". */
export const isCalibreIn = (reference: string, title: string): boolean =>
  new RegExp(`\\b(cal|calib[er]{2}|module|movement|mvmt)\\b[\\s.:#]*${reference.replace(/[^A-Za-z0-9]/g, "\\W?")}\\b`, "i").test(title);

/** Checks whether raw token `raw` matches `key` exactly, or as a prefix followed by a separator (e.g. CV2010.BA0794, 126334-0001, 5711/1A) or letter->digit suffix (116610LN0001). */
function matchesRawToken(key: string, raw: string): boolean {
  const lower = raw.toLowerCase();
  let ki = 0, i = 0;
  for (; i < lower.length && ki < key.length; i++) {
    const ch = lower[i]!;
    if (/[a-z0-9]/.test(ch)) {
      if (ch !== key[ki]) return false;
      ki++;
    }
  }
  if (ki < key.length) return false;
  if (i === lower.length) return true;
  const next = lower[i]!;
  if (key.length >= 4 && /[.\-\/]/.test(next)) return true;
  return key.length >= 5 && /[a-z]$/.test(key) && /\d/.test(next);
}

/** 1675 is not 16750. A longer code after a separator is still that watch: CV2010.BA0794, 126334-0001, 5711/1A. */
export function namesReference(reference: string, title: string): boolean {
  const key = refKey(reference);
  if (!key) return false;
  const tokens = wordsIn(title);
  return tokens.some((w, i) => matchesRawToken(key, w) || matchesRawToken(key, w + (tokens[i + 1] ?? "")));
}

/** True when enough sellers print this reference on this exact model, so it can join the shared list. */
export function isReferenceSold(
  subject: { brand: string; name: string; reference: string },
  listings: readonly { title: string; url: string; seller?: string }[],
  models: readonly CanonicalModel[] = MODELS,
): boolean {
  if (!models.length) return false;
  const sellers = listings
    .filter((l) =>
      hasBrand(subject.brand, l.title) &&
      namesReference(subject.reference, l.title) &&
      nameModel(subject.brand, l.title, models)?.name === subject.name
    )
    .map(sellerOf)
    .filter(Boolean);
  return new Set(sellers).size >= MIN_CONFIRMING_SELLERS;
}
