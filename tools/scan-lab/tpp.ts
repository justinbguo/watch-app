// Reads the Timepiecepedia CSV. Its rights are unclear, so it stays in ./data and never ships.
import { DIALS } from "./seed.ts";

export interface TppSource {
  brand: string;
  model: string;
  reference: string;
  /** Reference as listed, with its "(aka: ...)" part. */
  raw: string;
  name: string;
  dial: string;
  material: string;
  size: string;
  year: string;
}

export function parseCsvLine(line: string): string[] {
  const out: string[] = [];
  let cur = "", inQ = false;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (inQ) {
      if (c === '"' && line[i + 1] === '"') { cur += '"'; i++; }
      else if (c === '"') inQ = false;
      else cur += c;
    } else if (c === '"') inQ = true;
    else if (c === ",") { out.push(cur); cur = ""; }
    else cur += c;
  }
  out.push(cur);
  return out;
}

const DIAL_WORDS: Record<string, string> = {
  gray: "grey", rhodium: "grey", anthracite: "grey", slate: "grey", ivory: "cream",
  burgundy: "red", bordeaux: "red", salmon: "pink", navy: "blue", mop: "other",
};
const DIAL_RE = new RegExp(
  `\\b(${[...DIALS.filter((d) => d !== "other" && d !== "unknown"), ...Object.keys(DIAL_WORDS)].join("|")})\\b`,
  "i",
);
// Color words that describe the case or the model, not the dial.
const NOT_DIAL = /\b(white|pink|rose|red|yellow|grey|gray|black|blue|brown|sand|beige)\s+gold\b|\bblack bay\b|\bblack steel\b/gi;

/** Names read "Model Metal / Dial / Strap", so the dial is looked for after the first slash. */
export function guessDial(name: string): string {
  const s = name.replace(NOT_DIAL, " ");
  const word = (s.includes("/") ? s.slice(s.indexOf("/")) : s).match(DIAL_RE)?.[1].toLowerCase();
  return word ? DIAL_WORDS[word] ?? word : "unknown";
}

export function parseTpp(text: string): TppSource[] {
  return text.split(/\r?\n/).slice(1).filter(Boolean).map(parseCsvLine).filter((c) => c.length >= 4)
    .map(([brand, family, raw, name, , material = "", size = "", , year = ""]) => ({
      brand, model: family || name, reference: raw, raw, name, dial: guessDial(name), material, size, year,
    }));
}
