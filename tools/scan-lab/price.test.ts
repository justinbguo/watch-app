import { type Listing, priceFrom } from "./price.ts";

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}
const l = (n: number, price: number, over: Partial<Listing> = {}): Listing => ({
  url: `https://www.dealer${n}.com/w/${n}?utm_source=openai`, reference: "126711CHNR", price,
  currency: "USD", condition: "used", ...over,
});
const pages = [1, 2, 3, 4, 5].map((n) => `https://dealer${n}.com/w/${n}`);
const run = (ls: Listing[], sources = pages) => priceFrom("Rolex", "126711CHNR-0002", ls, sources);

Deno.test("the price is the middle of listings that check out", () => {
  const p = run([l(1, 18000), l(2, 19000), l(3, 21000)]);
  eq(p.typical, 19000);
  eq(p.low, 18000);
  eq(p.high, 21000);
});

Deno.test("too few listings give no price", () => {
  eq(run([l(1, 18000), l(2, 19000)]).typical, null);
  eq(run([]).typical, null);
});

Deno.test("drops pages never opened, other references, currencies, blocked sites, repeats and parts", () => {
  const ebay = "https://www.ebay.com/itm/1";
  const p = run([
    l(1, 18000), l(1, 18000), l(2, 19000), l(3, 300),
    l(4, 15000, { reference: "126710BLRO" }), l(5, 17000, { currency: "EUR" }),
    l(9, 18500), l(1, 18500, { url: ebay }), l(1, 18500, { url: "not a link" }),
  ], [...pages, ebay]);
  eq(p.listings.length, 2);
  eq(p.rejected, 7);
  eq(p.typical, null);
});

Deno.test("one seller's listings are not a market price", () => {
  const same = [1, 2, 3].map((n) => `https://shop.com/w/${n}`);
  const p = run(same.map((url, i) => l(1, 18000 + i * 1000, { url })), same);
  eq(p.listings.length, 3);
  eq(p.typical, null);
});

Deno.test("new watches don't raise a price that pre-owned listings can set", () => {
  const used = [l(1, 18000), l(2, 18500), l(3, 19000)];
  const p = run([...used, l(4, 27000, { condition: "new" }), l(5, 28000, { condition: "new" })]);
  eq(p.basis, "used");
  eq(p.typical, 18500);
  eq(run([l(1, 18000), l(4, 27000, { condition: "new" }), l(5, 28000, { condition: "new" })]).basis, "mixed");
});

Deno.test("a shop with many listings gets one vote", () => {
  const shop = [1, 2, 3, 4].map((n) => `https://shop.com/w/${n}`);
  const p = run([...shop.map((url) => l(1, 25000, { url })), l(2, 20500), l(3, 19300)], [...pages, ...shop]);
  eq(p.typical, 20500);
});

Deno.test("a model's price leaves out listings for other models", () => {
  const ls = [l(1, 9000), l(2, 9500), l(3, 10000), l(4, 12000, { reference: "116500LN" })];
  const p = priceFrom("Rolex", "", ls, pages, (r) => r === "116500LN");
  eq(p.listings.length, 3);
  eq(p.typical, 9500);
});
