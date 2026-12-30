// Watches for sale on eBay now. These are asking prices: eBay gives sold prices only to partners it approves.
import type { Listing, PriceSubject } from "./price.ts";
import type { CaseMaterial, DialColor } from "./types.ts";

export interface EbayConfig {
  readonly clientId: string;
  readonly clientSecret: string;
  readonly timeoutMs?: number;
  readonly fetchFn?: typeof fetch;
  /** Counts one search. False when today's share is used up. */
  readonly takeCall?: () => Promise<boolean>;
}

/** No more searches today, so asking again would fail too. */
export class NoCallsLeft extends Error {}

const API = "https://api.ebay.com";
const WRISTWATCHES = "31387";
const PARTS_CONDITION = 7000;
const NOT_A_WATCH =
  /\b(for parts|parts only|not working|for repair|(box|dial|case|strap|band|bracelet|movement|manual) only|homage|replica)\b/i;
const PRECIOUS = /\b(9|10|14|18)\s?(k|kt|ct)\b|\bsolid gold\b|\bplatinum\b/i;

let token: { readonly id: string; readonly value: string; readonly until: number } | null = null;
// Searches that start together share one request for a token. eBay limits those too.
let tokenRequest: Promise<string> | null = null;

// deno-lint-ignore no-explicit-any
async function call(url: string, init: RequestInit, cfg: EbayConfig): Promise<any> {
  const res = await (cfg.fetchFn ?? fetch)(url, { ...init, signal: AbortSignal.timeout(cfg.timeoutMs ?? 10_000) });
  if (!res.ok) {
    await res.body?.cancel();
    if (res.status === 401) token = null;
    if (res.status === 429) throw new NoCallsLeft("eBay answered 429");
    throw new Error(`eBay answered ${res.status}`);
  }
  return await res.json();
}

async function accessToken(cfg: EbayConfig): Promise<string> {
  if (token?.id === cfg.clientId && token.until > Date.now()) return token.value;
  return await (tokenRequest ??= requestToken(cfg).finally(() => tokenRequest = null));
}

async function requestToken(cfg: EbayConfig): Promise<string> {
  const r = await call(`${API}/identity/v1/oauth2/token`, {
    method: "POST",
    headers: {
      authorization: `Basic ${btoa(`${cfg.clientId}:${cfg.clientSecret}`)}`,
      "content-type": "application/x-www-form-urlencoded",
    },
    body: new URLSearchParams({ grant_type: "client_credentials", scope: `${API}/oauth/api_scope` }).toString(),
  }, cfg);
  if (!r.access_token) throw new Error("eBay gave no token");
  token = { id: cfg.clientId, value: r.access_token, until: Date.now() + (Number(r.expires_in) - 60) * 1000 };
  return r.access_token;
}

export function wordsFor(s: PriceSubject): string {
  // A reference already fixes the metal.
  if (s.reference) return `${s.brand} ${s.reference}`;
  const metal = s.case_material.includes("gold") ? " gold" : s.case_material === "platinum" ? " platinum" : "";
  return `${s.brand} ${s.name}${metal}${s.edition ? ` ${s.edition}` : ""}`;
}

/** A search page stays good after the listings behind a price are sold. */
export const ebaySearchPage = (s: PriceSubject) =>
  `https://www.ebay.com/sch/${WRISTWATCHES}/i.html?${new URLSearchParams({ _nkw: wordsFor(s) })}`;

// How sellers fill in eBay's own fields. eBay has no value for two-tone.
const CASE: Partial<Record<CaseMaterial, string>> = {
  steel: "Stainless Steel", yellow_gold: "Yellow Gold", rose_gold: "Rose Gold", white_gold: "White Gold",
  platinum: "Platinum", titanium: "Titanium", ceramic: "Ceramic", bronze: "Bronze", carbon: "Carbon Fiber", resin: "Resin",
};
const DIAL: Partial<Record<DialColor, string>> = {
  black: "Black", white: "White", silver: "Silver", grey: "Gray", blue: "Blue", green: "Green", cream: "Cream|Ivory|Beige",
  champagne: "Champagne|Gold", gold: "Gold|Champagne", brown: "Brown", red: "Red", orange: "Orange", yellow: "Yellow",
  pink: "Pink", purple: "Purple", turquoise: "Turquoise|Blue",
};

/** Keeps listings whose own fields match what the photo shows. */
export function aspectsOf(s: PriceSubject): string[] {
  const metal = CASE[s.case_material], dial = s.dial_color && DIAL[s.dial_color];
  return [...(metal ? [`Case Material:{${metal}}`] : []), ...(dial ? [`Dial Color:{${dial}}`] : [])];
}

/** Up to 50 Buy It Now listings. `seller` is only for counting sellers and must never be stored. */
export async function ebayListings(subject: PriceSubject, cfg: EbayConfig, isFiltered = false): Promise<Listing[]> {
  const query = new URLSearchParams({ q: wordsFor(subject), category_ids: WRISTWATCHES, limit: "50" });
  if (isFiltered) query.set("aspect_filter", [`categoryId:${WRISTWATCHES}`, ...aspectsOf(subject)].join(","));
  const bearer = await accessToken(cfg);
  if (cfg.takeCall && !await cfg.takeCall()) throw new NoCallsLeft("Today's eBay calls are used up");
  const r = await call(`${API}/buy/browse/v1/item_summary/search?${query}`, {
    headers: { authorization: `Bearer ${bearer}`, "x-ebay-c-marketplace-id": "EBAY_US" },
  }, cfg);
  // deno-lint-ignore no-explicit-any
  return (r.itemSummaries ?? []).flatMap((item: any): Listing[] => {
    const title = String(item.title ?? ""), condition = Number(item.conditionId);
    if (!item.itemWebUrl || !item.seller?.username || !item.price) return [];
    const drop = condition === PARTS_CONDITION || NOT_A_WATCH.test(title)
      ? "not_a_watch"
      : !subject.reference && subject.case_material === "steel" && PRECIOUS.test(title)
      ? "other_metal"
      : undefined;
    return [{
      url: item.itemWebUrl,
      title,
      price: Number(item.price.value),
      currency: String(item.price.currency),
      condition: !condition ? "unknown" : condition < 2000 ? "new" : "used",
      seller: `ebay:${item.seller.username}`,
      ...(drop && { drop }),
    }];
  });
}
