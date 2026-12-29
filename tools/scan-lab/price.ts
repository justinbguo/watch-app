// Checks listings found on the web and works out a price from them.
import { compareRefs } from "./ref.ts";

export interface Listing {
  url: string;
  reference: string;
  price: number;
  currency: string;
  condition: "new" | "used" | "unknown";
}
export interface Price {
  /** Null when too few listings survive the checks. */
  typical: number | null;
  low: number | null;
  high: number | null;
  /** "used" when pre-owned listings alone were enough; "mixed" can run high. */
  basis: "used" | "mixed";
  listings: Listing[];
  rejected: number;
  at: string;
  usd: number;
}

const MIN_LISTINGS = 3;
// One shop's stock is not a market.
const MIN_SELLERS = 2;
// The user ruled out eBay and WatchCharts. Reddit does not allow this use.
const BLOCKED = ["ebay", "watchcharts", "reddit"];

export const pageKey = (url: string) => {
  try {
    const u = new URL(url);
    if (!/^https?:$/.test(u.protocol)) return "";
    return u.hostname.replace(/^www\./, "") + u.pathname.replace(/\/$/, "");
  } catch {
    return "";
  }
};
export const siteOf = (url: string) => pageKey(url).split("/")[0];

function quantile(sorted: number[], q: number): number {
  const i = (sorted.length - 1) * q, lo = Math.floor(i), hi = Math.ceil(i);
  return sorted[lo] + (sorted[hi] - sorted[lo]) * (i - lo);
}
const round = (n: number) => {
  const step = n >= 10_000 ? 100 : n >= 1_000 ? 50 : 5;
  return Math.round(n / step) * step;
};

export const isBlocked = (url: string) => siteOf(url).split(".").some((p) => BLOCKED.includes(p));

/** Keeps listings for this watch, in dollars, on pages the search really opened. With no reference,
 * `isOther` drops a listing whose own reference belongs to another model. */
export function priceFrom(
  brand: string, reference: string, found: Listing[], sources: string[],
  isOther: (reference: string) => boolean = () => false,
): Omit<Price, "at" | "usd"> {
  const opened = new Set(sources.map(pageKey).filter(Boolean));
  const seen = new Set<string>();
  let ok = found.filter((l) => {
    const page = pageKey(l.url);
    const good = opened.has(page) && l.currency.toUpperCase() === "USD" && l.price > 0 &&
      !isBlocked(l.url) && !isOther(l.reference) &&
      (!reference || compareRefs(brand, l.reference, reference) !== "different");
    const id = `${page}|${l.price}`;
    if (!good || seen.has(id)) return false;
    seen.add(id);
    return true;
  });
  const sorted = (ls: Listing[]) => ls.map((l) => l.price).sort((a, b) => a - b);
  if (ok.length) {
    // Drops parts, deposits and typos, such as a strap priced at $300.
    const mid = quantile(sorted(ok), .5);
    ok = ok.filter((l) => l.price >= mid / 2 && l.price <= mid * 2);
  }
  const isEnough = (ls: Listing[]) =>
    ls.length >= MIN_LISTINGS && new Set(ls.map((l) => siteOf(l.url))).size >= MIN_SELLERS;
  const used = ok.filter((l) => l.condition === "used");
  const basis = isEnough(used) ? "used" : "mixed";
  if (basis === "used") ok = used;
  const prices = sorted(ok), enough = isEnough(ok);
  // One vote per seller, so a shop with many listings can't set the price.
  const perSeller = [...new Set(ok.map((l) => siteOf(l.url)))]
    .map((site) => quantile(sorted(ok.filter((l) => siteOf(l.url) === site)), .5))
    .sort((a, b) => a - b);
  return {
    typical: enough ? round(quantile(perSeller, .5)) : null,
    low: enough ? round(prices[0]) : null,
    high: enough ? round(prices[prices.length - 1]) : null,
    basis,
    listings: ok,
    rejected: found.length - ok.length,
  };
}
