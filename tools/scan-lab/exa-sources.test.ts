import { Allowance, allowedPage } from "./exa-lab.ts";
import { probeSource, SOURCE_ARMS, sourceRequest } from "./exa-sources.ts";
const subject = { brand: "Rolex", name: "Submariner", reference: "124060", case_material: "steel" as const };
function eq(a: unknown, b: unknown) { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`Expected ${JSON.stringify(b)}, got ${JSON.stringify(a)}`); }
function fake(domain: string, offerType = "fixed_price", sellerType = "marketplace"): typeof fetch {
  const url = `https://${domain}/listing/SENSITIVE_ITEM`;
  return async (input) => String(input).endsWith("/search") ? Response.json({
    results: [{ url, title: "SENSITIVE_TITLE", highlights: ["SENSITIVE_HIGHLIGHT"] }], costDollars: { total: .007 },
  }) : Response.json({
    results: [{ id: url, url, summary: JSON.stringify({ title: "Rolex Submariner 124060", price: 12345,
      currency: "USD", condition: "used", available: true, is_product_page: true,
      offer_type: offerType, seller_type: sellerType, offer_evidence: "SENSITIVE_QUOTE" }) }],
    statuses: [{ id: url, status: "success", source: "crawled" }], costDollars: { total: .001 },
  });
}
Deno.test("marketplace research exceptions are explicit and do not weaken normal pricing policy", () => {
  eq(allowedPage("https://www.chrono24.com/watch"), false);
  eq(allowedPage("https://www.chrono24.com/watch", ["chrono24.com"]), true);
  eq(allowedPage("https://www.ebay.com/watch", ["ebay.com"]), true);
  eq(allowedPage("https://ebay.com.evil.example/watch", ["ebay.com"]), false);
  eq(allowedPage("https://watchcharts.com/watch", ["watchcharts.com"]), false);
  eq(allowedPage("https://user:password@ebay.com/watch", ["ebay.com"]), false);
  const request = sourceRequest(subject, SOURCE_ARMS[0]);
  eq("includeDomains" in request ? request.includeDomains : [], ["chrono24.com"]);
  const dealer = sourceRequest(subject, SOURCE_ARMS[4]);
  eq("excludeDomains" in dealer && dealer.excludeDomains.includes("grailzee.com"), true);
});
Deno.test("eBay source probing returns aggregates with no listing content or request body", async () => {
  const result = await probeSource(subject, SOURCE_ARMS[1], "SECRET_KEY", new Allowance(1), fake("ebay.com"));
  eq(result.matchingUsdAsks, 1);
  eq(result.retention, "aggregate_counts_only");
  eq(result.evidence, null);
  for (const text of ["SENSITIVE", "12345", "SECRET_KEY", "Rolex", "124060", "https://"]) eq(JSON.stringify(result).includes(text), false);
});
Deno.test("auction bids and non-dealer marketplaces cannot count as dealer asking offers", async () => {
  for (const type of ["active_auction", "ended_unknown", "sold"]) {
    const auction = await probeSource(subject, SOURCE_ARMS[2], "key", new Allowance(1), fake("grailzee.com", type));
    eq(auction.matchingUsdAsks, 0);
    eq(auction.offerTypes, { [type]: 1 });
  }
  const marketplace = await probeSource(subject, SOURCE_ARMS[4], "key", new Allowance(1), fake("market.example"));
  eq(marketplace.matchingUsdAsks, 0);
  const dealer = await probeSource(subject, SOURCE_ARMS[4], "key", new Allowance(1), fake("dealer.example", "fixed_price", "independent_dealer"));
  eq(dealer.matchingUsdAsks, 1);
});
Deno.test("each probe stays on its requested source even when search ignores the domain filter", async () => {
  let calls = 0;
  const result = await probeSource(subject, SOURCE_ARMS[3], "key", new Allowance(1), async () => {
    calls++;
    return Response.json({ results: [{ url: "https://unrelated.example/watch" }], costDollars: { total: .007 } });
  });
  eq(calls, 1);
  eq(result.discovered, 0);
  eq(result.fetched, 0);
});

Deno.test("source objective excludes inferred reference guesses and caller metadata", () => {
  const request = sourceRequest({ ...subject, guesses: ["UNCONFIRMED_GUESS"], price_group_id: "PRIVATE_ID" }, SOURCE_ARMS[0]);
  eq(JSON.stringify(request).includes("UNCONFIRMED_GUESS"), false);
  eq(JSON.stringify(request).includes("PRIVATE_ID"), false);
});

Deno.test("unknown extractor classification cannot leak eBay content through aggregate keys", async () => {
  const result = await probeSource(subject, SOURCE_ARMS[1], "key", new Allowance(1), fake("ebay.com", "SENSITIVE_ITEM"));
  eq(result.offerTypes, { unknown: 1 });
  eq(JSON.stringify(result).includes("SENSITIVE"), false);
});
