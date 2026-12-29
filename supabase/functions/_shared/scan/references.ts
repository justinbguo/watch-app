// Which exact versions a photo could show. The AI's guess and eBay's look-alikes each miss often,
// so together they only suggest. The person decides.
import { closeReferences, findReferences, modelOfReference } from "./match.ts";
import type { CanonicalModel, CloseMatch, KnownReference, Match, Traits } from "./types.ts";

export interface Lookalike {
  title: string;
  seller: string;
}

const MAX_VERSIONS = 3;
// One seller's typo is not a version.
const MIN_SELLERS = 2;
const MIN_CONFIRMING_SELLERS = 3;

export const refKey = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");
const wordsIn = (title: string) => title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*[A-Za-z0-9]/g) ?? [];
const YEAR = /^(18|19|20)\d\d(s|(18|19|20)?\d\d)?$/;
// At most 4 digits: 1000m is a depth, 14060M is a Submariner.
const MEASURE = /^\d{1,4}([.,]\d+)?(mm|m|cm|k|kt|ct|atm|bar|ft|g)$/i;

function isReference(word: string): boolean {
  const key = refKey(word);
  return key.length >= 4 && key.length <= 20 && key.replace(/\D/g, "").length >= 3 &&
    !YEAR.test(key) && !MEASURE.test(word) && !key.startsWith("cal");
}
const referencesIn = (title: string) => [...new Set(wordsIn(title).filter(isReference))];

/** A picked or typed reference, or null when the text cannot be one. It reaches a prompt and a shared key. */
export function cleanReference(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim().replace(/\s+/g, " ");
  const words = text.split(" ");
  const isCode = words.length <= 4 && words.every((w) => /\d/.test(w) || w.length <= 4);
  return isCode && /^[A-Za-z0-9][A-Za-z0-9 .\/-]{2,29}$/.test(text) && /\d{2}/.test(refKey(text)) ? text.toUpperCase() : null;
}

/** 1675 is not 16750. A longer code after the reference is still that watch: 116610LN-0001. */
export function namesReference(reference: string, title: string): boolean {
  const key = refKey(reference);
  const isIt = (word: string) =>
    word === key || (key.length >= 5 && word.startsWith(key) && !(/\d$/.test(key) && /^\d/.test(word.slice(key.length))) &&
      !/^[a-z]/.test(word.slice(key.length)));
  const words = wordsIn(title);
  return words.some((w, i) => isIt(refKey(w)) || isIt(refKey(w + (words[i + 1] ?? ""))));
}

const has = (title: string, name: string) => {
  const text = refKey(title.normalize("NFD").replace(/[\u0300-\u036f]/g, ""));
  return (name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").match(/[A-Za-z0-9]+/g) ?? []).every((w) => text.includes(w.toLowerCase()));
};

/** References that several sellers of this brand print on watches that look like the photo, most sellers first. */
export function referencesOf(brand: string, lookalikes: readonly Lookalike[]): string[] {
  if (!brand.trim()) return [];
  const sellers = new Map<string, { text: string; by: Set<string> }>();
  for (const { title, seller } of lookalikes) {
    if (!has(title, brand)) continue;
    for (const text of referencesIn(title)) {
      const key = refKey(text), entry = sellers.get(key) ?? { text, by: new Set<string>() };
      sellers.set(key, entry);
      entry.by.add(seller);
    }
  }
  return [...sellers.values()].filter((s) => s.by.size >= MIN_SELLERS).sort((a, b) => b.by.size - a.by.size)
    .map((s) => s.text.toUpperCase());
}

/** Up to 3 versions of one model: the AI's guess, then two from eBay, then more of each, then our list. */
export function versionsOf(
  model: CanonicalModel,
  traits: Traits,
  models: readonly CanonicalModel[],
  refs: readonly KnownReference[],
  lookalikes: readonly Lookalike[],
): CloseMatch[] {
  const [guess, ...moreGuesses] = traits.optional_candidate_refs;
  const seen = referencesOf(traits.brand, lookalikes);
  const onFile = closeReferences(model, traits, new Set(), refs);
  const picked = new Map<string, CloseMatch>();
  for (const text of [guess, ...seen.slice(0, 2), ...moreGuesses, ...seen.slice(2), ...onFile.map((r) => r.reference)]) {
    if (picked.size === MAX_VERSIONS) break;
    const reference = cleanReference(text);
    if (!reference || picked.has(refKey(reference))) continue;
    // A number we know belongs to another model is not a version of this one.
    const owner = modelOfReference(model.brand, reference, models, refs);
    if (owner && owner.id !== model.id) continue;
    const known = findReferences(model.brand, reference, models, refs).find((r) => refKey(r.reference) === refKey(reference));
    picked.set(refKey(reference), {
      model_id: model.id,
      model: model.name,
      reference_id: known?.id ?? null,
      reference: known?.reference ?? reference,
      difference: onFile.find((r) => r.reference_id === known?.id)?.difference ?? "",
    });
  }
  return [...picked.values()];
}

/** Adds the versions the person can pick from, for each model the scan offers. */
export function withVersions(
  match: Match,
  traits: Traits,
  models: readonly CanonicalModel[],
  refs: readonly KnownReference[],
  lookalikes: readonly Lookalike[],
): Match {
  if (match.kind === "sure") return { ...match, refine: versionsOf(match.model, traits, models, refs, lookalikes) };
  if (match.kind !== "choose") return match;
  const offered = [...new Set(match.options.map((o) => o.model_id))].flatMap((id) => models.find((m) => m.id === id) ?? []);
  return { ...match, refine: offered.flatMap((m) => versionsOf(m, traits, models, refs, lookalikes)) };
}

/** True when enough sellers print this reference on this model, so it can join the shared list. */
export function isReferenceSold(
  subject: { brand: string; name: string; reference: string }, listings: readonly { title: string; url: string; seller?: string }[],
): boolean {
  const sellers = listings
    .filter((l) => has(l.title, subject.brand) && has(l.title, subject.name) && namesReference(subject.reference, l.title))
    .map((l) => l.seller ?? new URL(l.url).hostname);
  return new Set(sellers).size >= MIN_CONFIRMING_SELLERS;
}
