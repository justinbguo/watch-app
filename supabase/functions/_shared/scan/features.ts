// Complications set one version of a model far from another in price, so listings are matched on them.
import { plain } from "./models.ts";
import {
  isCalibreIn,
  isMovementNumber,
  namesReference,
  refKey,
  sellerOf,
} from "./references.ts";
import type { Traits } from "./types.ts";

export type Feature =
  | "perpetual calendar"
  | "annual calendar"
  | "tourbillon"
  | "minute repeater"
  | "split seconds"
  | "world time"
  | "chronograph"
  | "gmt";

interface Words {
  /** A seller's way of saying the watch has it. */
  readonly has: RegExp;
  /** Words clear enough to mean the complication on any watch. "Oyster Perpetual" is not a perpetual calendar. */
  readonly names: RegExp;
  /** Rare enough that a plain watch is never one, and sellers always say it. */
  readonly isHard: boolean;
}
const hard = (names: RegExp, has = names): Words => ({
  has,
  names,
  isHard: true,
});
const soft = (names: RegExp): Words => ({ has: names, names, isHard: false });
const FEATURES: Record<Feature, Words> = {
  "perpetual calendar": hard(
    /\bperpetual\s+cal|\bperpetual\s+chronograph\b|\bquantieme\s+perpetuel|\bqp\b/,
    /(?<!\boyster\s)\bperpetual\b(?!\s+date)|\bquantieme\s+perpetuel|\bqp\b/,
  ),
  "annual calendar": hard(/\bannual\s+cal|\bquantieme\s+annuel/),
  tourbillon: hard(/\btourbillon\b/),
  "minute repeater": hard(/\bminute\s+repeat|\brepetition\s+minutes?\b/),
  "split seconds": hard(/\bsplit[\s-]+seconds?\b|\brattrapante\b/),
  "world time": soft(/\bworld[\s-]*time/),
  chronograph: soft(/\bchronographe?\b|\bchrono\b/),
  gmt: soft(/\bgmt\b|\bdual[\s-]*time\b/),
};
const ALL = Object.keys(FEATURES) as Feature[];

/** Watches that always have it, or mostly do, so their sellers often leave it out. */
const BUILT_IN: Partial<Record<Feature, RegExp>> = {
  chronograph:
    /speedmaster|daytona|navitimer|carrera|monaco|speedtimer|autavia|chronomat|el primero|offshore|top time/,
  gmt: /\bgmt|explorer ii|sky-dweller/,
  "annual calendar": /sky-dweller/,
  // A cheap quartz function on these brands, not a complication that sets the price.
  "perpetual calendar": /casio|citizen|seiko|junghans|bulova|timex/,
};
const isBuiltIn = (feature: Feature, name: string) =>
  FEATURES[feature].names.test(plain(name)) ||
  (BUILT_IN[feature]?.test(plain(name)) ?? false);

/** The complications the photo shows that tell this watch from others with its name. */
export function featuresOf(traits: Traits, name: string): Feature[] {
  const seen = plain(
    [...traits.complications, traits.variant, traits.model_family].join(" , "),
  );
  return ALL.filter((f) =>
    FEATURES[f].names.test(seen) && !isBuiltIn(f, `${traits.brand} ${name}`)
  );
}
/** True for a watch so much rarer than its model name that another version's price says nothing about it. */
export const isRare = (features: readonly Feature[] | undefined) =>
  features?.some((f) => FEATURES[f].isHard) ?? false;
export const rareFeatures = (features: readonly Feature[] | undefined) =>
  features?.filter((f) => FEATURES[f].isHard) ?? [];

export const softFeatures = (features: readonly Feature[] | undefined) =>
  features?.filter((f) => !FEATURES[f].isHard) ?? [];
export const says = (feature: Feature, title: string) =>
  FEATURES[feature].has.test(plain(title));

interface Watch {
  readonly brand: string;
  readonly name: string;
  readonly features?: readonly Feature[];
}
/** True when the title lacks a rare complication the watch has, or names one it does not have. */
export function isOtherBuild(watch: Watch, title: string): boolean {
  const own = watch.features ?? [], who = `${watch.brand} ${watch.name}`;
  return ALL.some((f) =>
    FEATURES[f].isHard &&
    (own.includes(f)
      ? !says(f, title)
      : !isBuiltIn(f, who) && FEATURES[f].names.test(plain(title)))
  );
}
/** Chronograph, GMT or world time in the title of a watch without it. Only telling when few sellers say it. */
export function namesExtra(watch: Watch, title: string): boolean {
  const said = plain(title), who = `${watch.brand} ${watch.name}`;
  return ALL.some((f) =>
    !FEATURES[f].isHard && !watch.features?.includes(f) && !isBuiltIn(f, who) &&
    FEATURES[f].names.test(said)
  );
}

/** The codes in a title that look like a reference: Q4178180, 5270P-001, L3.781.4.96.6. */
function referencesIn(brand: string, title: string): string[] {
  return (title.match(/[A-Za-z0-9][A-Za-z0-9.\/-]*[A-Za-z0-9]/g) ?? []).filter((
    w,
  ) =>
    (w.match(/\d/g)?.length ?? 0) >= 4 && !/^(19|20)\d\d([\/-]\d+)?$/.test(w) &&
    !/(mm|atm|ft|vph|bph|m)$/i.test(w) &&
    !isCalibreIn(w, title) && !isMovementNumber(brand, w)
  );
}

/** The reference most sellers of these listings print, when two or more do. It is the watch's SKU. */
export function agreedReference(
  brand: string,
  listings: readonly { title: string; url: string; seller?: string }[],
): string | null {
  const sellers = new Map<string, { reference: string; by: Set<string> }>(),
    any = new Set<string>();
  for (const l of listings) {
    for (const reference of referencesIn(brand, l.title)) {
      const key = refKey(reference),
        entry = sellers.get(key) ?? { reference, by: new Set<string>() };
      entry.by.add(sellerOf(l));
      any.add(sellerOf(l));
      sellers.set(key, entry);
    }
  }
  const [top, next] = [...sellers.values()].sort((a, b) =>
    b.by.size - a.by.size
  );
  const isAgreed = top !== undefined && top.by.size >= 2 &&
    top.by.size > (next?.by.size ?? 0) && top.by.size * 2 >= any.size;
  return isAgreed ? top.reference.toUpperCase() : null;
}
/** True when the title prints a reference and it is not this one. */
export const printsAnother = (
  brand: string,
  reference: string,
  title: string,
): boolean =>
  referencesIn(brand, title).length > 0 && !namesReference(reference, title);
