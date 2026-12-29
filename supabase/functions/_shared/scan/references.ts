// Reads and compares reference numbers. A scan never shows one: only a person can say which version they own.
const MIN_CONFIRMING_SELLERS = 3;

export const refKey = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");
const wordsIn = (title: string) => title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*[A-Za-z0-9]/g) ?? [];
/** A picked or typed reference, or null when the text cannot be one. It reaches a prompt and a shared key. */
export function cleanReference(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const text = value.trim().replace(/\s+/g, " ");
  const words = text.split(" ");
  const isCode = words.length <= 4 && words.every((w) => /\d/.test(w) || w.length <= 4);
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

/** True when enough sellers print this reference on this model, so it can join the shared list. */
export function isReferenceSold(
  subject: { brand: string; name: string; reference: string }, listings: readonly { title: string; url: string; seller?: string }[],
): boolean {
  const sellers = listings
    .filter((l) => has(l.title, subject.brand) && has(l.title, subject.name) && namesReference(subject.reference, l.title))
    .map((l) => l.seller ?? new URL(l.url).hostname);
  return new Set(sellers).size >= MIN_CONFIRMING_SELLERS;
}
