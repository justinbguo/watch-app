// Watches for sale on eBay now. These are asking prices: eBay gives sold prices only to partners it approves.
import type { Listing, PriceSubject } from "./price.ts";

export interface EbayConfig {
  readonly clientId: string;
  readonly clientSecret: string;
  readonly timeoutMs?: number;
  readonly fetchFn?: typeof fetch;
}

const API = "https://api.ebay.com";
const WRISTWATCHES = "31387";
const PARTS_CONDITION = 7000;
const NOT_A_WATCH =
  /\b(for parts|parts only|not working|for repair|(box|dial|case|strap|band|bracelet|movement|manual) only|homage|replica)\b/i;
const PRECIOUS = /\b(9|10|14|18)\s?(k|kt|ct)\b|\bsolid gold\b|\bplatinum\b/i;

let token: { readonly id: string; readonly value: string; readonly until: number } | null = null;

// deno-lint-ignore no-explicit-any
async function call(url: string, init: RequestInit, cfg: EbayConfig): Promise<any> {
  const res = await (cfg.fetchFn ?? fetch)(url, { ...init, signal: AbortSignal.timeout(cfg.timeoutMs ?? 10_000) });
  if (!res.ok) {
    await res.body?.cancel();
    if (res.status === 401) token = null;
    throw new Error(`eBay answered ${res.status}`);
  }
  return await res.json();
}

async function accessToken(cfg: EbayConfig): Promise<string> {
  if (token?.id === cfg.clientId && token.until > Date.now()) return token.value;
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

function wordsFor(s: PriceSubject): string {
  const metal = s.case_material.includes("gold") ? " gold" : s.case_material === "platinum" ? " platinum" : "";
  return `${s.brand} ${s.name}${metal}`;
}

/** A search page stays good after the listings behind a price are sold. */
export const ebaySearchPage = (s: PriceSubject) =>
  `https://www.ebay.com/sch/${WRISTWATCHES}/i.html?${new URLSearchParams({ _nkw: wordsFor(s) })}`;

/** Up to 50 Buy It Now listings. `seller` is only for counting sellers and must never be stored. */
export async function ebayListings(subject: PriceSubject, cfg: EbayConfig): Promise<Listing[]> {
  const query = new URLSearchParams({ q: wordsFor(subject), category_ids: WRISTWATCHES, limit: "50" });
  const r = await call(`${API}/buy/browse/v1/item_summary/search?${query}`, {
    headers: { authorization: `Bearer ${await accessToken(cfg)}`, "x-ebay-c-marketplace-id": "EBAY_US" },
  }, cfg);
  // deno-lint-ignore no-explicit-any
  return (r.itemSummaries ?? []).flatMap((item: any): Listing[] => {
    const title = String(item.title ?? ""), condition = Number(item.conditionId);
    if (!item.itemWebUrl || !item.seller?.username || !item.price) return [];
    if (condition === PARTS_CONDITION || NOT_A_WATCH.test(title)) return [];
    if (subject.case_material === "steel" && PRECIOUS.test(title)) return [];
    return [{
      url: item.itemWebUrl,
      title,
      price: Number(item.price.value),
      currency: String(item.price.currency),
      condition: !condition ? "unknown" : condition < 2000 ? "new" : "used",
      seller: `ebay:${item.seller.username}`,
    }];
  });
}
