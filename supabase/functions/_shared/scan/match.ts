// Turns what the AI read into one model, a short choice, or an honest "not in our list".
// Pure: no network, no clock, no storage.
import { brandKey, plain, sameBrand } from "./models.ts";
import type { CanonicalModel, CaseMaterial, CloseMatch, KnownReference, Match, Traits } from "./types.ts";

type Models = readonly CanonicalModel[];
type References = readonly KnownReference[];

const wordsOf = (s: string): string[] => plain(s).replace(/['’]/g, "").match(/[a-z0-9]+/g) ?? [];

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
  if (key.length < 4 || !/\d/.test(key) || !compact(long).startsWith(key)) return false;
  if (key === compact(long)) return true;
  if (brandKey(brand) === "iwc" && key.length === 4) return true; // IW3714 is the family of IW371446.
  let seen = 0, i = 0;
  while (seen < key.length) if (isAlnum(long.charAt(i++))) seen++;
  // 1655 is not 16550, but 126710 is 126710BLNR.
  return !isAlnum(long.charAt(i)) || (/\d/.test(long.charAt(i - 1)) && /[a-z]/.test(long.charAt(i)));
}

/** Known references that a number could mean. An exact hit rules out looser ones. */
export function findReferences(brand: string, reference: string, models: Models, refs: References): KnownReference[] {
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

const METALS: Partial<Record<CaseMaterial, string>> = {
  steel: "steel case", titanium: "titanium case", yellow_gold: "yellow gold case", rose_gold: "rose gold case",
  white_gold: "white gold case", platinum: "platinum case", two_tone: "two-tone case", ceramic: "ceramic case",
  bronze: "bronze case", carbon: "carbon case", resin: "resin case",
};
const span = (ns: number[]) => {
  const low = Math.min(...ns), high = Math.max(...ns);
  return low === high ? `${low}` : `${low} to ${high}`;
};
const yearsIn = (refs: References) =>
  refs.flatMap((r) => (r.years.match(/\b(?:18|19|20)\d\d\b/g) ?? []).map(Number));

/** Facts in plain words. An unknown fact is "". */
interface Facts {
  metal: string;
  dial: string;
  size: string;
  years: string;
}
const factsOf = (r: KnownReference): Facts => ({
  metal: METALS[r.case_material] ?? "",
  dial: ["unknown", "other"].includes(r.dial_color) ? "" : `${r.dial_color} dial`,
  size: r.size_mm ? `${r.size_mm} mm` : "",
  years: yearsIn([r]).length ? `dated ${span(yearsIn([r]))}` : "",
});
function modelFacts(m: CanonicalModel, refs: References): Facts {
  const mine = refs.filter((r) => r.model_id === m.id);
  const sizes = mine.flatMap((r) => r.size_mm ? [r.size_mm] : []), years = yearsIn(mine);
  return {
    metal: "", dial: "", // One model comes in many metals and colors, so neither tells two models apart.
    size: sizes.length ? `${span(sizes)} mm` : "",
    years: years.length ? `dated ${span(years)}` : "",
  };
}

/** Says only what the records say, and only where they differ. */
function differences(all: Facts[]): string[] {
  const differs = (["metal", "dial", "size", "years"] as const)
    .filter((k) => new Set(all.map((f) => f[k]).filter(Boolean)).size > 1);
  const isVisible = differs.includes("metal") || differs.includes("dial");
  return all.map((f) => {
    const mine = differs.map((k) => f[k]).filter(Boolean).join(", ");
    if (!mine) return "We have no recorded difference for this one.";
    return `${mine.charAt(0).toUpperCase()}${mine.slice(1)}.${isVisible ? "" : " This cannot be seen in the photo."}`;
  });
}

function closeReferences(model: CanonicalModel, t: Traits, voted: Set<string>, refs: References): CloseMatch[] {
  const fit = (known: string, seen: string) =>
    [known, seen].some((x) => x === "unknown" || x === "other") ? 0 : known === seen ? 2 : -2;
  const score = (r: KnownReference) =>
    (voted.has(r.id) ? 3 : 0) + fit(r.dial_color, t.dial_color) + fit(r.case_material, t.case_material);
  const ranked = refs.filter((r) => r.model_id === model.id)
    .map((r) => ({ r, points: score(r), facts: factsOf(r) }))
    .sort((a, b) => b.points - a.points || (a.r.id < b.r.id ? -1 : 1));
  const seen = new Set<string>();
  const picked = ranked.filter(({ facts }) => {
    const key = Object.values(facts).join("|");
    return !seen.has(key) && seen.add(key);
  }).slice(0, 3);
  // Two that look identical on file still beat an empty list.
  if (picked.length < 2) picked.push(...ranked.filter((x) => !picked.includes(x)).slice(0, 2 - picked.length));
  if (picked.length < 2) return [];
  const text = differences(picked.map((p) => p.facts));
  return picked.map(({ r }, i) => ({
    model_id: model.id, model: model.name, reference_id: r.id, reference: r.reference, difference: text[i] ?? "",
  }));
}

function singleReference(model: CanonicalModel, refs: References): KnownReference | null {
  const own = refs.filter((r) => r.model_id === model.id);
  return own.length === 1 ? (own[0] ?? null) : null;
}

function choice(options: CanonicalModel[], refs: References): Match {
  const picked = [...new Set(options)].slice(0, 3);
  const text = differences(picked.map((m) => modelFacts(m, refs)));
  return {
    kind: "choose",
    options: picked.map((m, i) => {
      const single = singleReference(m, refs);
      return {
        model_id: m.id,
        model: m.name,
        reference_id: single?.id ?? null,
        reference: single?.reference ?? null,
        difference: text[i] ?? "",
      };
    }),
  };
}

// Words for a kind of watch. Alone, they name no model.
export const GENERIC = new Set(
  ("analog automatic casual chrono chronograph classic date day digital diver divers dive dress field gmt hand " +
    "manual mechanical men mens model ladies quartz sport sports vintage watch wind winding wound wristwatch unknown " +
    "unidentified").split(" "),
);
/** Two references that agree carry a model when no clear name does. One could be a slip. */
const ENOUGH_VOTES = 2;

export function matchModel(t: Traits, models: Models, refs: References): Match {
  if (!t.brand.trim()) return { kind: "unknown" };

  const voted = new Set<string>();
  const votes = [...new Set(t.optional_candidate_refs)].flatMap((reference) => {
    const model = modelOfReference(t.brand, reference, models, refs);
    if (!model) return [];
    for (const r of findReferences(t.brand, reference, models, refs)) voted.add(r.id);
    return [model];
  });
  const sure = (model: CanonicalModel): Match => {
    const single = singleReference(model, refs);
    return {
      kind: "sure",
      model,
      reference_id: single?.id ?? null,
      refine: single ? [] : closeReferences(model, t, voted, refs),
    };
  };

  const name = modelFromName(t, models), dial = modelFromDial(t, models);
  let model = name ?? dial;
  if (name && dial && dial !== name && dial.rank > 0) {
    if (name.rank === 0 || isVersionOf(dial, name)) model = dial;
    else if (!isVersionOf(name, dial)) return choice([name, dial, ...votes], refs);
  }

  if (!model) {
    const read = wordsOf(t.model_family).filter((w) => !wordsOf(t.brand).includes(w));
    const isNamed = read.some((w) => !GENERIC.has(w));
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
