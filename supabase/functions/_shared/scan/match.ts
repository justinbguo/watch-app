// Turns what the AI read into one model, a short choice, or an honest "not in our list".
// Pure: no network, no clock, no storage.
import { brandKey, plain, sameBrand, wordsOf } from "./models.ts";
import type { CanonicalModel, KnownReference, Match, Traits } from "./types.ts";

type Models = readonly CanonicalModel[];
type References = readonly KnownReference[];

/** Brand key, then every name with its spaces removed, so GMT Master II and GMT-Master II are one. */
type NameIndex = Map<string, Map<string, CanonicalModel>>;
const indexes = new WeakMap<Models, NameIndex>();
function indexOf(models: Models): NameIndex {
  let index = indexes.get(models);
  if (!index) {
    index = new Map();
    for (const m of models) {
      const key = brandKey(m.brand);
      const names = index.get(key) ?? new Map<string, CanonicalModel>();
      index.set(key, names);
      for (const n of [m.name, ...m.aliases]) if (!names.has(wordsOf(n).join(""))) names.set(wordsOf(n).join(""), m);
    }
    indexes.set(models, index);
  }
  return index;
}

interface Hit {
  model: CanonicalModel;
  start: number;
  end: number;
  letters: number;
}
const MAX_WORDS = 8;

/** Whole-word names, without the ones inside a longer name: Day-Date is not also Date. */
function hitsIn(brand: string, words: string[], models: Models): Hit[] {
  const names = indexOf(models).get(brandKey(brand));
  if (!names) return [];
  const hits: Hit[] = [];
  for (let start = 0; start < words.length; start++) {
    let joined = "";
    for (let end = start + 1; end <= Math.min(words.length, start + MAX_WORDS); end++) {
      joined += words[end - 1];
      const model = names.get(joined);
      if (model) hits.push({ model, start, end, letters: joined.length });
    }
  }
  return hits.filter((h) =>
    !hits.some((o) => o !== h && o.start <= h.start && o.end >= h.end && o.end - o.start > h.end - h.start)
  );
}
const best = (hits: Hit[]) =>
  [...hits].sort((a, b) => b.model.rank - a.model.rank || b.letters - a.letters)[0]?.model;

/** The model a piece of text names, such as a row in a price list. */
export function nameModel(brand: string, text: string, models: Models): CanonicalModel | undefined {
  return best(hitsIn(brand, wordsOf(`${brand} ${text}`), models));
}

// "Explorer dial" and "President bracelet" describe a part, not the model.
const PARTS = new Set(["dial", "dials", "style", "bezel", "bracelet", "hands", "markers", "strap", "numerals"]);

function modelFromName(t: Traits, models: Models): CanonicalModel | undefined {
  const family = wordsOf(`${t.brand} ${t.model_family}`);
  const words = [...family, ...wordsOf(t.variant)];
  const isClaim = (h: Hit) =>
    h.start < family.length ||
    // A bare number in a description is more often a year or a depth than the TAG Heuer 2000.
    (/[a-z]/.test(words.slice(h.start, h.end).join("")) && !(h.model.rank < 2 && PARTS.has(words[h.end] ?? "")));
  const named = best(hitsIn(t.brand, family, models));
  const full = best(hitsIn(t.brand, words, models).filter(isClaim));
  return named && full && full.rank <= named.rank ? named : full ?? named;
}

function modelFromDial(t: Traits, models: Models): CanonicalModel | undefined {
  const words = wordsOf(t.visible_dial_text.join(" "));
  return best(hitsIn(t.brand, words, models).filter((h) => /[a-z]/.test(words.slice(h.start, h.end).join(""))));
}

/** True when b is a named version of a, as GMT-Master II is of GMT-Master. */
const isVersionOf = (b: CanonicalModel, a: CanonicalModel) =>
  [b.name, ...b.aliases].some((long) =>
    [a.name, ...a.aliases].some((short) => ` ${wordsOf(long).join(" ")} `.includes(` ${wordsOf(short).join(" ")} `))
  );

// Letters people may or may not type in front of the number.
const PREFIX: Record<string, RegExp> = {
  rolex: /^m(?=\d)/, tudor: /^m(?=\d)/, iwc: /^iw\s*(?=\d)/, jaegerlecoultre: /^q\s*(?=\d)/,
  panerai: /^(pam)?\s*0*(?=\d)/,
};
const isAlnum = (c: string) => /[a-z0-9]/.test(c);
/** Letter O and zero look alike in photos. */
const compact = (s: string) => s.replace(/[^a-z0-9]/g, "").replace(/o/g, "0");
function cleanRef(brand: string, raw: string): string {
  const s = plain(raw).trim().replace(/^(?:(?:ref\.?|reference|[a-z]{5,})\s+)+(?=.*\d)/, "");
  return s.replace(PREFIX[brandKey(brand)] ?? /^$/, "");
}

/** The same number, or one is the other plus a strap, dial or bezel code. */
function sameReference(brand: string, a: string, b: string): boolean {
  let short = cleanRef(brand, a), long = cleanRef(brand, b);
  if (compact(short).length > compact(long).length) [short, long] = [long, short];
  const key = compact(short);
  const isPanerai = brandKey(brand) === "panerai";
  const isShortPam = isPanerai && /^pam\s*\d+/i.test(plain(a).trim()) && /^pam\s*\d+/i.test(plain(b).trim());
  if ((key.length < (isPanerai ? 3 : 4) && !isShortPam) || !/\d/.test(key) || !compact(long).startsWith(key)) {
    return false;
  }
  if (key === compact(long)) return true;
  if (brandKey(brand) === "iwc" && key.length === 4) return true; // IW3714 is the family of IW371446.
  let seen = 0, i = 0;
  while (seen < key.length) if (isAlnum(long.charAt(i++))) seen++;
  // 1655 is not 16550, but 126710 is 126710BLNR.
  return !isAlnum(long.charAt(i)) || (/\d/.test(long.charAt(i - 1)) && /[a-z]/.test(long.charAt(i)));
}

/** Known references that a number could mean. An exact hit rules out looser ones. */
function findReferences(brand: string, reference: string, models: Models, refs: References): KnownReference[] {
  const ids = new Set(models.filter((m) => sameBrand(m.brand, brand)).map((m) => m.id));
  const close = refs.filter((r) => ids.has(r.model_id) && sameReference(brand, reference, r.reference));
  const key = compact(cleanRef(brand, reference));
  const exact = close.filter((r) => compact(cleanRef(brand, r.reference)) === key);
  return exact.length ? exact : close;
}

/** The one model a reference belongs to. Undefined when it is unknown or covers several. */
export function modelOfReference(
  brand: string, reference: string, models: Models, refs: References,
): CanonicalModel | undefined {
  const ids = new Set(findReferences(brand, reference, models, refs).map((r) => r.model_id));
  if (ids.size > 1) return undefined;
  const [id] = ids;
  // Some numbers are names, such as GA-2100, so they count even with no reference on file.
  const named = id ? undefined : nameModel(brand, reference, models);
  return id ? models.find((m) => m.id === id) : named && named.rank > 0 ? named : undefined;
}

const span = (ns: number[]) => {
  const low = Math.min(...ns), high = Math.max(...ns);
  return low === high ? `${low}` : `${low} to ${high}`;
};
const yearsIn = (refs: References) =>
  refs.flatMap((r) => (r.years.match(/\b(?:18|19|20)\d\d\b/g) ?? []).map(Number));

/** Facts in plain words. An unknown fact is "". One model comes in many metals and colors, so those tell no two models apart. */
interface Facts {
  size: string;
  years: string;
}
function modelFacts(m: CanonicalModel, refs: References): Facts {
  const mine = refs.filter((r) => r.model_id === m.id);
  const sizes = mine.flatMap((r) => r.size_mm ? [r.size_mm] : []), years = yearsIn(mine);
  return {
    size: sizes.length ? `${span(sizes)} mm` : "",
    years: years.length ? `dated ${span(years)}` : "",
  };
}

/** Says only what the records say, and only where they differ. */
function differences(all: Facts[]): string[] {
  const differs = (["size", "years"] as const)
    .filter((k) => new Set(all.map((f) => f[k]).filter(Boolean)).size > 1);
  return all.map((f) => {
    const mine = differs.map((k) => f[k]).filter(Boolean).join(", ");
    if (!mine) return "We have no recorded difference for this one.";
    return `${mine.charAt(0).toUpperCase()}${mine.slice(1)}. This cannot be seen in the photo.`;
  });
}

function choice(options: CanonicalModel[], refs: References): Match {
  const picked = [...new Set(options)].slice(0, 3);
  const text = differences(picked.map((m) => modelFacts(m, refs)));
  return {
    kind: "choose",
    options: picked.map((m, i) => ({
      model_id: m.id, model: m.name, difference: text[i] ?? "",
    })),
  };
}

// Words for a kind of watch. Alone, they name no model.
export const GENERIC = new Set(
  ("analog automatic calendar caliber calibre casual chrono chronograph classic date day digital diver divers dive dress field gmt hand " +
    "jewel jewels manual mechanical men mens model movement ladies power quartz reserve resistant self sport sports " +
    "steel stainless vintage watch water wind winding wound wristwatch unknown " +
    "unidentified").split(" "),
);
/** The words that could name a model. "21 jewels" and "Power Reserve Indicator" have none, but Seiko's Indicator is a model. */
export function namingWords(brand: string, name: string): string[] {
  const own = new Set(wordsOf(brand));
  return wordsOf(name.replace(/\b\d+[\s-]*jewels?\b|\bpower[\s-]*reserve(\s+indicator)?\b/gi, " ")).filter((w) => !own.has(w) && !GENERIC.has(w));
}
/** Two references that agree carry a model when no clear name does. One could be a slip. */
const ENOUGH_VOTES = 2;

/** Grand Seiko is a brand of its own on our list, and readers often file it under Seiko. */
const placed = (t: Traits): Traits =>
  sameBrand(t.brand, "Seiko") &&
    /\bgrand seiko\b/i.test(`${t.model_family} ${t.variant} ${t.visible_dial_text.join(" ")}`)
    ? { ...t, brand: "Grand Seiko" }
    : t;

/** `models` may hold every brand. Only the watch's own brand is ever matched. */
export function matchModel(read: Traits, models: Models, refs: References): Match {
  const t = placed(read);
  if (!t.brand.trim()) return { kind: "unknown" };

  const votes = [...new Set(t.optional_candidate_refs)].flatMap((reference) => {
    const model = modelOfReference(t.brand, reference, models, refs);
    return model ? [model] : [];
  });
  const sure = (model: CanonicalModel): Match => ({ kind: "sure", model });

  const name = modelFromName(t, models), dial = modelFromDial(t, models);
  let model = name ?? dial;
  if (name && dial && dial !== name && dial.rank > 0) {
    if (name.rank === 0 || isVersionOf(dial, name)) model = dial;
    else if (!isVersionOf(name, dial)) return choice([name, dial, ...votes], refs);
  }

  if (!model) {
    const isNamed = namingWords(t.brand, t.model_family).length > 0;
    const first = votes[0];
    if (!isNamed && first && votes.some((v) => v !== first)) return choice(votes, refs);
    if (!isNamed && first && votes.length >= ENOUGH_VOTES) return sure(first);
    const brand = models.find((m) => sameBrand(m.brand, t.brand))?.brand ?? t.brand.trim();
    return { kind: "unlisted", brand, name: isNamed ? t.model_family.trim() : "" };
  }

  // An umbrella name on file, such as Speedmaster, does not argue against one of its versions.
  const others = [...new Set(votes)].filter((v) => v !== model && v.rank > 0);
  const other = others[0];
  if (!other) return sure(model);
  const hasOwnVote = votes.includes(model);
  if (model.rank === 0 && !hasOwnVote && others.length === 1 && votes.length >= ENOUGH_VOTES) return sure(other);
  return choice([model, ...others], refs);
}

/** Require a complete catalog reference read by the image reader and also present in phone OCR.
 * Never promote a guessed, partial, serial or movement number to an exact version.
 */
export function matchCaseback(
  traits: Traits, models: Models, refs: References, observed: string, ocr: readonly string[], consistent = true,
): { match: Match; reference: string | null } {
  if (!consistent) return { match: { kind: "unknown" }, reference: null };
  const base = matchModel(traits, models, refs);
  const exactKey = (s: string) => plain(s).replace(/[^a-z0-9]/g, "");
  const key = exactKey(observed);
  // Keep token boundaries: 1234 must not match a serial 99123499. Formatting punctuation may differ.
  const printed = ocr.some((line, index) => {
    if (/\b(serial|s\/?n|calib(?:re|er)|movement)\b/i.test(line)) return false;
    if (index > 0 && /^\s*(serial(?: number)?|s\/?n|calib(?:re|er)|movement)\W*$/i.test(ocr[index - 1]!)) return false;
    const words = line.match(/[a-zA-Z0-9]+(?:[.\-/][a-zA-Z0-9]+)*/g) ?? [];
    return words.some((word) => exactKey(word) === key) || exactKey(line) === key;
  });
  if (key.length < 4 || !/\d/.test(key) || !printed) return { match: base, reference: null };
  const own = new Set(models.filter((m) => sameBrand(m.brand, traits.brand)).map((m) => m.id));
  const hits = refs.filter((r) => own.has(r.model_id) && exactKey(r.reference) === key);
  const ids = new Set(hits.map((r) => r.model_id));
  if (ids.size !== 1) return { match: base, reference: null };
  const hit = hits[0];
  if (!hit) return { match: base, reference: null };
  const model = models.find((m) => m.id === hit.model_id)!;
  const named = matchModel({ ...traits, optional_candidate_refs: [] }, models, refs);
  if (named.kind === "choose") return { match: named, reference: null };
  if (named.kind === "sure" && named.model.id !== model.id && !isVersionOf(model, named.model)) {
    return { match: choice([named.model, model], refs), reference: null };
  }
  const fits = hits.some((r) =>
    (traits.dial_color === "unknown" || r.dial_color === "unknown" || r.dial_color === traits.dial_color) &&
    (traits.case_material === "unknown" || r.case_material === "unknown" || r.case_material === traits.case_material)
  );
  if (!fits) return { match: base, reference: null };
  return { match: { kind: "sure", model }, reference: hit.reference };
}
