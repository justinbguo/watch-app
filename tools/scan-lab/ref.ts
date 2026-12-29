// Turns a printed reference into keys that compare equal however it was typed.
// variantKey names one exact version. baseKey drops only the strap or dial code,
// never the case metal, so a short reference still points at the right watch.

import { brandKey } from "../../supabase/functions/_shared/scan/models.ts";

export interface RefKeys {
  display: string;
  variantKey: string;
  baseKey: string;
  aliases: string[];
}

export const stripPunct = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");

/** Letter O and zero look alike in photos, and sources mix them (15500ST.OO vs .00). */
export const refKey = (s: string) => stripPunct(s).replace(/o/g, "0");

export function splitAka(raw: string): { display: string; akas: string[] } {
  const clean = raw.replace(/^[\s|]+/, "").trim();
  const m = clean.match(/^(.*?)\s*\(\s*aka:\s*(.+?)\s*\)?\s*$/i);
  if (!m) return { display: clean, akas: [] };
  return { display: m[1].trim(), akas: m[2].split(",").map((s) => s.trim()).filter(Boolean) };
}

interface Rule {
  /** Removes an optional prefix, so both spellings share a key. */
  clean?: (s: string) => string;
  base?: (s: string) => string;
  /** Prefixes people may or may not type. */
  prefixes?: string[];
}

const beforeFirst = (sep: string) => (s: string) => s.split(sep)[0];
const rolex: Rule = {
  clean: (s) => s.replace(/^m(?=\d)/i, ""), // M126334-0001
  base: (s) => s.replace(/(-\d{4}|\s).*$/, ""), // -0001 is dial and bracelet
  prefixes: ["m"],
};

const RULES: Record<string, Rule> = {
  rolex,
  tudor: rolex,
  iwc: { clean: (s) => s.replace(/^iw\s*(?=\d)/i, ""), prefixes: ["iw"] },
  jaegerlecoultre: { clean: (s) => s.replace(/^q(?=\d)/i, ""), prefixes: ["q"] },
  baumemercier: { clean: (s) => s.replace(/^m[0o]a0*/i, ""), prefixes: ["m0a"] },
  panerai: {
    // PAM01312, PAM1312 and 1312. The ".2" in PAM00233.2 is a version, so it must not
    // run into the number and become PAM2332.
    clean: (s) =>
      s.replace(/^(?:pam)?\s*0*(\d{1,5})(?=\D|$)/i, "pam$1").replace(/^(pam\d+)\.(\d)/i, "$1v$2"),
    base: (s) => s.replace(/^(pam\d+)v\d.*$/i, "$1"),
  },
  patekphilippe: { base: (s) => s.replace(/-\d{3}.*$/, "") }, // 5711/1A-010
  audemarspiguet: {
    clean: (s) => s.replace(/^(\d{5})\.([a-z]{2})\./i, "$1$2."), // 26571.OR.OO
    base: beforeFirst("."), // 15500ST.OO.1220ST.01
  },
  tagheuer: { base: beforeFirst(".") }, // CAW211P.FC6356
  breguet: { base: beforeFirst("/") }, // 7137BR/15/9VU
  zenith: { base: beforeFirst("/") }, // 18.2520.4805/98.C713
  seiko: { base: (s) => s.replace(/[kjp]\d$/i, "") }, // SKX007K2
  breitling: {
    // Old A3239011/G778/152S is watch/dial/strap. New A13381111B1W1 ends in the strap.
    base: (s) => /[./]/.test(s) ? s.split(/[./]/)[0] : s.length === 13 ? s.slice(0, 11) : s,
  },
  casio: { base: (s) => s.replace(/-\d(?:[a-z]\d?)?[a-z]{0,3}$/i, "") }, // GA-100-1A1ER, not F-91W
  omega: { base: (s) => s.replace(/^(\d{4}\.\d{2})\.00$/, "$1") }, // 3570.50.00
  longines: { base: (s) => s.replace(/^(L\d\.\d{3}\.\d).*$/i, "$1") }, // L2.628.4.51.6
  tissot: { base: (s) => s.replace(/^(T\d{3}\.\d{3}\.\d{2}).*$/i, "$1") },
  oris: {
    clean: (s) => s.replace(/^01\s*(?=\d{3}\s*\d{4})/, ""),
    base: (s) => s.replace(/^(\d{3}\s*\d{4}\s*\d{4}).*$/, "$1"), // 733 7670 4351-07 5 21 70FC
  },
};

function keys(brand: string, raw: string) {
  // "N/A" and "Series III" name no single watch, so they must never match anything.
  if (!/\d/.test(raw)) return { variantKey: "", baseKey: "" };
  const rule = RULES[brandKey(brand)] ?? {};
  const s = rule.clean?.(raw.trim()) ?? raw.trim();
  return { variantKey: refKey(s), baseKey: refKey(rule.base?.(s) ?? s) };
}

export function standardizeRef(brand: string, raw: string): RefKeys {
  const { display, akas } = splitAka(raw);
  const primary = keys(brand, display);
  const prefixes = RULES[brandKey(brand)]?.prefixes ?? [];
  const aliases = new Set<string>();
  const add = (k: { variantKey: string; baseKey: string }) => {
    for (const key of [k.variantKey, k.baseKey]) {
      if (!key) continue;
      aliases.add(key);
      for (const p of prefixes) aliases.add(p + key);
    }
  };
  add(primary);
  for (const aka of akas) {
    aliases.add(refKey(aka)); // Also keeps nicknames, such as Batgirl.
    add(keys(brand, aka));
  }
  aliases.delete("");
  return { display, ...primary, aliases: [...aliases] };
}

/** Maps `brand|key` of an old or alternate number to the main variantKey. */
export type Alternates = Map<string, string>;

export type RefMatch = "same" | "base" | "different";

/** "base" means the same parent reference with conflicting version codes. */
export function compareRefs(brand: string, a: string, b: string, alt?: Alternates): RefMatch {
  const x = keys(brand, splitAka(a).display), y = keys(brand, splitAka(b).display);
  if (!x.variantKey || !y.variantKey) return "different";
  const main = (k: string) => alt?.get(`${brandKey(brand)}|${k}`) ?? k;
  if (main(x.variantKey) === main(y.variantKey)) return "same";
  if (x.baseKey !== y.baseKey) return "different";
  // A shorter reference leaves the version out, so it contradicts nothing.
  return x.variantKey.startsWith(y.variantKey) || y.variantKey.startsWith(x.variantKey)
    ? "same"
    : "base";
}

/** Keeps only alternates that point at one watch and are not another watch's own number. */
export function buildAlternates(rows: { brand: string; raw: string }[]): Alternates {
  const own = new Set<string>();
  const seen = new Map<string, Set<string>>();
  for (const { brand, raw } of rows) {
    const { display, akas } = splitAka(raw);
    const b = brandKey(brand), k = keys(brand, display);
    if (!k.variantKey) continue;
    own.add(`${b}|${k.variantKey}`).add(`${b}|${k.baseKey}`);
    for (const aka of akas) {
      const v = keys(brand, aka).variantKey;
      // Short ones are nicknames or model numbers: 007, BB58, 79210.
      if (v.length < 6 || v === k.variantKey) continue;
      const id = `${b}|${v}`;
      (seen.get(id) ?? seen.set(id, new Set()).get(id)!).add(k.variantKey);
    }
  }
  return new Map(
    [...seen].filter(([id, to]) => to.size === 1 && !own.has(id)).map(([id, to]) => [id, [...to][0]]),
  );
}
