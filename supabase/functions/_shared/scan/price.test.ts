import { assertEquals, assertRejects } from "@std/assert";
import { MODELS } from "./models.ts";
import { findPrice, isSoldAs, type Listing, priceFrom, priceKey, type PriceSubject } from "./price.ts";

const T80: PriceSubject = { brand: "Timex", name: "T80", case_material: "steel" };
const l = (n: number, price: number, over: Partial<Listing> = {}): Listing => ({
  url: `https://www.shop${n}.com/w/${n}?utm_source=openai`, title: "Timex T80 34mm", price,
  currency: "USD", condition: "used", ...over,
});
const pages = [1, 2, 3, 4, 5].map((n) => `https://shop${n}.com/w/${n}`);
const run = (found: Listing[], sources = pages, subject = T80) => priceFrom(subject, found, sources);

Deno.test("the price is the middle of listings that agree, with links to them", () => {
  const { estimate } = run([l(1, 90), l(2, 100), l(3, 120)]);
  assertEquals([estimate?.low_cents, estimate?.value_cents, estimate?.high_cents], [9000, 10000, 12000]);
  assertEquals(estimate?.sources?.map((s) => s.site), ["shop1.com", "shop2.com", "shop3.com"]);
});

Deno.test("too few listings, or one seller alone, give no price", () => {
  assertEquals(run([]).estimate, null);
  assertEquals(run([l(1, 90), l(2, 100)]).estimate, null);
  const shop = [1, 2, 3].map((n) => `https://shop.com/w/${n}`);
  assertEquals(run(shop.map((url, i) => l(1, 90 + i, { url })), shop).estimate, null);
});

Deno.test("listings that disagree by more than double give no price", () => {
  assertEquals(run([l(1, 1000), l(2, 1500), l(3, 2100)]).estimate, null);
  assertEquals(run([l(1, 1000), l(2, 1500), l(3, 2000)]).estimate?.value_cents, 150000);
});

Deno.test("one watch on two pages of a shop counts once", () => {
  const twice = l(1, 100, { url: "https://shop1.com/collections/timex" });
  assertEquals(run([l(1, 100), twice, l(2, 110)], [...pages, twice.url]).estimate, null);
});

Deno.test("drops pages never opened, other models, other currencies, blocked sites and parts", () => {
  const blocked = ["https://www.ebay.co.uk/itm/1", "https://www.chrono24.com/w/1", "https://watchcharts.com/w"];
  const p = run([
    l(1, 90), l(2, 100), l(3, 20), l(4, 95, { currency: "EUR" }), l(5, 95, { title: "Timex Marlin" }),
    l(9, 97), l(1, 98, { url: "not a link" }), ...blocked.map((url, i) => l(1, 101 + i, { url })),
  ], [...pages, ...blocked]);
  assertEquals(p.listings.length, 2);
  assertEquals(p.rejected, 8);
});

Deno.test("new stock is left out when pre-owned listings are enough", () => {
  const used = [l(1, 90), l(2, 100), l(3, 110)];
  assertEquals(run([...used, l(4, 160, { condition: "new" })]).estimate?.value_cents, 10000);
});

Deno.test("a price is kept per name and metal, whatever the spelling", () => {
  assertEquals(priceKey({ ...T80, brand: "TIMEX " }), priceKey(T80));
  assertEquals(priceKey({ ...T80, case_material: "yellow_gold" }) === priceKey(T80), false);
});

Deno.test("a name joins the list only when separate sellers use it for a watch we lack", () => {
  const named = (brand: string, name: string, titles: string[], sites = [1, 2, 3]) =>
    isSoldAs({ brand, name, case_material: "steel" }, titles.map((title, i) => l(sites[i]!, 90, { title })), MODELS);
  const ssq = ["Timex SSQ Vintage Digital Watch", "Timex ssq watch", "RARE Timex SSQ Digital"];
  assertEquals(named("Timex", "SSQ", ssq), true);
  assertEquals(named("Timex", "SSQ", ssq, [1, 1, 1]), false);
  assertEquals(named("Timex", "550", ssq), false);
  assertEquals(named("Casio", "SSQ", ssq), false);
  assertEquals(named("Timex", "80", Array(3).fill("Timex 80 watch")), false);
  assertEquals(named("Timex", "Steel", Array(3).fill("Timex steel watch")), false);
  // A word from the dial of a watch we have is not a new model.
  assertEquals(named("Omega", "Professional", Array(3).fill("Omega Speedmaster Professional 42mm")), false);
});

const reply = (listings: Listing[]) => ({
  output: [
    { type: "web_search_call", action: { type: "search", sources: listings.map((x) => ({ url: x.url })) } },
    { type: "message", content: [{ text: JSON.stringify({ listings }) }] },
  ],
  usage: { input_tokens: 0, output_tokens: 0 },
});

Deno.test("searches again only when the first try finds too little, and blocks the banned sites", async () => {
  const bodies: Record<string, unknown>[] = [];
  const replies = [[l(1, 90)], [l(2, 100), l(3, 110)]];
  const fetchFn = ((_: unknown, init: RequestInit) => {
    bodies.push(JSON.parse(String(init.body)));
    return Promise.resolve(Response.json(reply(replies[bodies.length - 1]!)));
  }) as typeof fetch;
  const found = await findPrice(T80, { model: "gpt-6-luna", openaiKey: "k", fetchFn });
  assertEquals(found.estimate?.value_cents, 10000);
  assertEquals([bodies.length, found.usd], [2, 0.02]);
  assertEquals(JSON.stringify(bodies[0]!.tools).includes("chrono24.com"), true);
});

Deno.test("a missing key or an unreadable answer is an error, never a price", async () => {
  await assertRejects(() => findPrice(T80, { model: "gpt-6-luna", openaiKey: "" }));
  const fetchFn = (() => Promise.resolve(Response.json({ output: [], usage: {} }))) as typeof fetch;
  await assertRejects(() => findPrice(T80, { model: "gpt-6-luna", openaiKey: "k", fetchFn }));
});
