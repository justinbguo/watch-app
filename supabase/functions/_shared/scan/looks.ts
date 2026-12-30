// What a listing's title says about how the watch looks: its color, and whether it is a special edition.
import type { CaseMaterial, DialColor } from "./types.ts";

type Named = Exclude<DialColor, "other" | "unknown">;
const WORDS: Record<string, Named> = {
  black: "black", white: "white", silver: "silver", grey: "grey", gray: "grey", anthracite: "grey", rhodium: "grey",
  blue: "blue", navy: "blue", green: "green", olive: "green", cream: "cream", ivory: "cream", beige: "cream",
  champagne: "champagne", gold: "gold", golden: "gold", goldtone: "gold", brown: "brown", chocolate: "brown", red: "red",
  burgundy: "red", orange: "orange", yellow: "yellow", pink: "pink", salmon: "pink", purple: "purple", turquoise: "turquoise", teal: "turquoise",
};
/** Colors a photo or a seller can mix up. */
const ALIKE: Record<Named, readonly Named[]> = {
  black: ["black"], white: ["white", "silver", "cream"], silver: ["silver", "white", "grey"], grey: ["grey", "silver", "black"],
  blue: ["blue", "turquoise"], green: ["green"], cream: ["cream", "white", "champagne", "silver"],
  champagne: ["champagne", "gold", "cream", "silver"], gold: ["gold", "champagne", "yellow"], brown: ["brown"], red: ["red"],
  orange: ["orange"], yellow: ["yellow", "gold"], pink: ["pink"], purple: ["purple"], turquoise: ["turquoise", "blue", "green"],
};
/** A seller may mean the case, so its color never counts against a listing. */
const CASE_COLOR: Partial<Record<CaseMaterial, readonly Named[]>> = {
  steel: ["silver", "grey"], titanium: ["silver", "grey"], white_gold: ["silver", "white", "gold"], platinum: ["silver", "grey"],
  yellow_gold: ["gold", "yellow"], rose_gold: ["gold", "pink"], two_tone: ["gold", "silver"],
  ceramic: ["black", "white"], carbon: ["black"], resin: ["black"], bronze: ["brown", "gold"],
};
const ANY = Object.keys(WORDS).join("|");
const RUN = `(?:${ANY})(?:[\\s/&-]+(?:and\\s+)?(?:${ANY}))*`;
const DIAL = new RegExp(`\\b(${RUN})\\s+(?:\\w+\\s+)?dial\\b`, "gi");
const NOT_THE_DIAL = new RegExp(`\\b${RUN}\\s+(?:strap|leather|rubber|nato|band|bezel|ceramic|hands?|box|subdials?)\\b|\\b(?:white|rose|yellow) gold\\b`, "gi");

/** The colors a title gives. When it names the dial, only that counts. */
export function colorsIn(title: string): Named[] {
  const dials = [...title.matchAll(DIAL)].map((m) => m[1]!).join(" ");
  const said = dials || title.replace(NOT_THE_DIAL, " ");
  return [...new Set((said.toLowerCase().match(/[a-z]+/g) ?? []).flatMap((w) => Object.hasOwn(WORDS, w) ? [WORDS[w]!] : []))];
}
const isNamed = (dial: DialColor | undefined): dial is Named => dial !== undefined && Object.hasOwn(ALIKE, dial);

interface Watch { readonly dial_color?: DialColor; readonly case_material: CaseMaterial }
const fits = (watch: Watch, color: Named) =>
  !isNamed(watch.dial_color) || ALIKE[watch.dial_color].includes(color) || (CASE_COLOR[watch.case_material]?.includes(color) ?? false);
/** True when the title names colors and none of them fits. A title with no color says nothing either way. */
export function isOtherColor(watch: Watch, title: string): boolean {
  const said = colorsIn(title);
  return said.length > 0 && !said.some((color) => fits(watch, color));
}

/**
 * The color most listings of one version name, or null. Silence counts against it: a few sellers of a Daytona 6265
 * write "Big Red" for the text on its dial.
 */
export function agreedColor(titles: readonly string[]): DialColor | null {
  if (titles.length < 3) return null;
  const said = titles.map(colorsIn), count = (c: Named) => said.filter((colors) => colors.includes(c)).length;
  const top = [...new Set(said.flat())].sort((a, b) => count(b) - count(a))[0];
  return top && count(top) > titles.length / 2 ? top : null;
}
/** True when this version is sold in a color the photo does not show. */
export const isOtherVersionColor = (watch: Watch, version: DialColor | null) => isNamed(version ?? undefined) && !fits(watch, version as Named);

/** Partners whose editions sell far from the plain watch. */
const PARTNERS =
  /\b(space invaders|coca[\s-]?cola|peanuts|snoopy|pac[\s-]?man|star wars|disney|mickey|hello kitty|pok[eé]mon|marvel|james bond|stranger things|nasa|supreme|bape|hodinkee|todd snyder)\b/i;
const SPECIAL = /\b(limited|special edition|collab(?:oration)?)\b/i;
const SMALL = /\b(mini|teeny)\b/i;
/** "Timex T80 x Coca-Cola", but not "34 x 40 mm". */
const CROSSED = /[a-z][\w.]*\s+[x×]\s+[a-z]/i;

/** The partner printed on the watch, in plain words. */
export const editionIn = (seen: readonly string[]) => seen.join(" ").match(PARTNERS)?.[0].toLowerCase().replace(/[\s-]+/g, " ");
/** True for an edition the photo does not show. */
export function isOtherEdition(watch: { readonly name: string; readonly edition?: string }, title: string): boolean {
  const partner = editionIn([title]);
  if (watch.edition) return partner !== watch.edition;
  const isNew = (pattern: RegExp) => pattern.test(title) && !pattern.test(watch.name);
  return isNew(PARTNERS) || isNew(SPECIAL) || isNew(SMALL) || isNew(CROSSED);
}
