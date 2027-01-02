import type { Match } from "./types.ts";

/** Bound to the reader's original name, before matching or later reads can replace it. */
export interface WatchFact {
  brand: string;
  model: string;
  text: string;
}

export function cleanWatchFact(raw: unknown, brand: string, model: string, confidence: number): WatchFact | undefined {
  if (typeof raw !== "string" || !brand || !model || !Number.isFinite(confidence) || confidence < 0.8) return undefined;
  const text = raw.trim().replace(/\s+/g, " ");
  if (!text || /^(unknown|none|n\/?a|null)$/i.test(text) || text.length > 240 || text.split(" ").length > 40 ||
    /[<>\u0000-\u001f]|https?:|www\.|\b(authentic|counterfeit|guaranteed|investment|profit)\b/i.test(text)) return undefined;
  return { brand, model, text };
}

const key = (s: string) => s.normalize("NFKD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
const name = (s: string, brand: string) => {
  const normalized = key(s), prefix = key(brand) + " ";
  return normalized.startsWith(prefix) ? normalized.slice(prefix.length) : normalized;
};

/** A curated fact wins. A reader's story cannot follow a changed or ambiguous identity. */
export function watchFactForMatch(curated: string | null | undefined, fact: WatchFact | undefined, match: Match): string | undefined {
  if (match.kind !== "sure" && match.kind !== "unlisted") return undefined;
  const brand = match.kind === "sure" ? match.model.brand : match.brand;
  const names = match.kind === "sure" ? [match.model.name, ...match.model.aliases] : [match.name];
  if (!brand || !names[0]) return undefined;
  if (curated?.trim()) return curated.trim();
  if (!fact || key(brand) !== key(fact.brand) || !names.some((n) => name(n, brand) === name(fact.model, brand))) return undefined;
  return fact.text;
}
