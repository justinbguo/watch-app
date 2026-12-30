import { assertEquals, assertRejects } from "@std/assert";
import { MODELS } from "./models.ts";
import { findPrice, isSoldAs, type Listing, priceFrom, priceKey, type PriceSubject, storable, type VersionPrice, type VersionPrices } from "./price.ts";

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

const ebayItem = (n: number, price: number, over: Record<string, unknown> = {}) => ({
  itemWebUrl: `https://www.ebay.com/itm/${n}?hash=x`, title: "Timex T80 Digital Watch 34mm", conditionId: "3000",
  price: { value: String(price), currency: "USD" }, seller: { username: `person${n}` }, ...over,
});
/** Fakes both services and counts the paid searches. */
function market(items: unknown[], web: Listing[] = [], status = 200) {
  const seen = { paid: 0, urls: [] as string[] };
  const fetchFn = ((url: string) => {
    seen.urls.push(url);
    if (url.includes("/oauth2/token")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
    if (url.includes("/buy/browse/")) return Promise.resolve(Response.json({ itemSummaries: items }, { status }));
    seen.paid++;
    return Promise.resolve(Response.json(reply(web)));
  }) as typeof fetch;
  const ebay = { clientId: "id", clientSecret: "secret", fetchFn };
  return { seen, find: () => findPrice(T80, { model: "gpt-6-luna", openaiKey: "k", fetchFn, ebay }) };
}

Deno.test("enough eBay sellers give a price with no paid search, and nothing from eBay is kept", async () => {
  const { seen, find } = market([ebayItem(1, 90), ebayItem(2, 100), ebayItem(3, 120)]);
  const found = await find();
  assertEquals([found.estimate?.value_cents, found.usd, seen.paid], [10000, 0, 0]);
  assertEquals(found.estimate?.sources, [{ site: "ebay.com", url: "https://www.ebay.com/sch/31387/i.html?_nkw=Timex+T80" }]);
  assertEquals(storable(found.listings), []);
  assertEquals(isSoldAs(T80, found.listings, []), true);
});

Deno.test("one eBay seller is not a market, and eBay and shops count together", async () => {
  const same = { seller: { username: "one" } };
  const alone = market([ebayItem(1, 90, same), ebayItem(2, 100, same), ebayItem(3, 120, same)]);
  assertEquals((await alone.find()).estimate, null);
  assertEquals(alone.seen.paid, 2);
  const mixed = await market([ebayItem(1, 90), ebayItem(2, 100)], [l(3, 120)]).find();
  assertEquals([mixed.estimate?.value_cents, mixed.estimate?.sources?.length], [10000, 2]);
});

Deno.test("eBay parts, other brands, other metals and other currencies do not count", async () => {
  const found = await market([
    ebayItem(1, 90, { conditionId: "7000" }), ebayItem(2, 95, { title: "Timex T80 box only" }),
    ebayItem(3, 95, { title: "T80 watch by Casio" }), ebayItem(4, 95, { title: "Timex T80 14k gold" }),
    ebayItem(5, 95, { price: { value: "95", currency: "GBP" } }), ebayItem(6, 100),
  ]).find();
  assertEquals(found.listings.map((x) => x.price), [100]);
});

Deno.test("in a crowd of eBay listings, a few odd prices do not hide the middle", async () => {
  const crowd = [55, 90, 95, 98, 100, 102, 105, 110, 190].map((price, i) => ebayItem(i + 1, price));
  const { estimate } = await market(crowd).find();
  assertEquals([estimate?.low_cents, estimate?.value_cents, estimate?.high_cents], [9500, 10000, 10500]);
});

Deno.test("when eBay fails, the web search still answers", async () => {
  const { seen, find } = market([], [l(1, 90), l(2, 100), l(3, 110)], 500);
  assertEquals([(await find()).estimate?.value_cents, seen.paid], [10000, 1]);
});

Deno.test("the AI cannot pass off a blocked link by naming a seller", async () => {
  const fake = [1, 2, 3].map((n) => l(n, 90 + n, { url: `https://www.ebay.com/itm/${n}`, seller: `s${n}` }));
  assertEquals((await market([], fake).find()).estimate, null);
});

Deno.test("a missing key or an unreadable answer is an error, never a price", async () => {
  await assertRejects(() => findPrice(T80, { model: "gpt-6-luna", openaiKey: "" }));
  assertEquals((await findPrice(T80, { model: "gpt-6-luna", openaiKey: "" }, 0)).estimate, null);
  const fetchFn = (() => Promise.resolve(Response.json({ output: [], usage: {} }))) as typeof fetch;
  await assertRejects(() => findPrice(T80, { model: "gpt-6-luna", openaiKey: "k", fetchFn }));
});

const PRX: PriceSubject = { brand: "Tissot", name: "PRX", case_material: "steel", dial_color: "blue", isBroad: true };
/** eBay with a price for some searches. `most` is how many searches were open at once. */
function ebayWith(answers: (query: URLSearchParams) => number[] | "down" | "limit") {
  const seen = { searches: [] as string[], tokens: 0, open: 0, most: 0 };
  const fetchFn = (async (url: string) => {
    if (url.includes("/oauth2/token")) {
      seen.tokens++;
      await new Promise((r) => setTimeout(r, 1));
      return Response.json({ access_token: "t", expires_in: 7200 });
    }
    const query = new URL(url).searchParams, name = `${query.get("q")}${query.get("aspect_filter")?.includes("Dial") ? " +dial" : query.has("aspect_filter") ? " +metal" : ""}`;
    seen.searches.push(name);
    seen.most = Math.max(seen.most, ++seen.open);
    await new Promise((r) => setTimeout(r, 1));
    seen.open--;
    const prices = answers(query);
    if (prices === "down" || prices === "limit") return new Response("", { status: prices === "down" ? 500 : 429 });
    return Response.json({ itemSummaries: prices.map((p, i) => ebayItem(i, p, { title: query.get("q") })) });
  }) as typeof fetch;
  const ask = (over: Partial<PriceSubject> = {}, versions?: VersionPrices, takeCall?: () => Promise<boolean>) =>
    findPrice({ ...PRX, ...over }, { model: "none", openaiKey: "", versions, ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn, takeCall } }, 0);
  return { seen, ask };
}

Deno.test("the likeliest version alone is searched when it has a price", async () => {
  const { seen, ask } = ebayWith(() => [600, 620, 640]);
  const { estimate } = await ask({ guesses: ["T137.407.11.041.00", "T137.410.11.041.00"] });
  assertEquals(seen.searches, ["Tissot T137.407.11.041.00"]);
  // The guess is never passed off as exact: the basis is the model and the range is at least 1.25x either way.
  assertEquals([estimate?.basis, estimate!.low_cents <= 49600, estimate!.high_cents >= 77500], ["model", true, true]);
});

Deno.test("searches run one at a time and stop at the closest match", async () => {
  const { seen, ask } = ebayWith((q) => q.has("aspect_filter") ? q.get("aspect_filter")!.includes("Dial") ? [500, 510, 520] : [300, 310, 320] : []);
  assertEquals((await ask()).estimate?.value_cents, 51000);
  assertEquals([seen.searches, seen.most], [["Tissot PRX +dial"], 1]);
});

Deno.test("no search is made twice", async () => {
  const { seen, ask } = ebayWith(() => []);
  const found = await ask({ guesses: ["T137.407.11.041.00"] });
  assertEquals([found.estimate, found.isIncomplete], [null, false]);
  assertEquals(new Set(seen.searches).size, seen.searches.length);
});

Deno.test("one refused eBay search does not lose the others, and no price is then marked incomplete", async () => {
  const some = ebayWith((q) => q.has("aspect_filter") ? "down" : [600, 620, 640]);
  assertEquals((await some.ask()).estimate?.value_cents, 62000);
  const found = await ebayWith(() => "down").ask();
  assertEquals([found.estimate, found.isIncomplete], [null, true]);
});

/** Shared version prices, kept in memory. */
function shelf() {
  const kept = new Map<string, VersionPrice>();
  const versions: VersionPrices = {
    load: (s) => Promise.resolve(kept.get(priceKey(s)) ?? null),
    save: (s, price) => Promise.resolve(void kept.set(priceKey(s), price)),
  };
  return { kept, versions };
}
const REF = "T137.407.11.041.00";

Deno.test("one search prices a version for every dial that points to it and for the person who types it", async () => {
  const { seen, ask } = ebayWith(() => [600, 620, 640]), { versions } = shelf();
  const blue = await ask({ guesses: [REF] }, versions), black = await ask({ guesses: [REF], dial_color: "black" }, versions);
  const typed = await ask({ isBroad: false, reference: "T137 407 11 041 00" }, versions);
  assertEquals(seen.searches.length, 1);
  assertEquals([blue, black, typed].map((f) => f.estimate?.value_cents), [62000, 62000, 62000]);
  // Sharing never turns a guess into an exact price, or the other way round.
  assertEquals([blue, black, typed].map((f) => f.estimate?.basis), ["model", "model", "listings"]);
});

Deno.test("a guess nobody sells is not searched again, but a typed one is", async () => {
  const { seen, ask } = ebayWith((q) => q.get("q")!.includes("T137") ? [] : [500, 510, 520]), { versions } = shelf();
  await ask({ guesses: [REF] }, versions);
  const before = seen.searches.length;
  await ask({ guesses: [REF] }, versions);
  assertEquals(seen.searches.slice(before), ["Tissot PRX +dial"]);
  await ask({ isBroad: false, reference: REF }, versions);
  assertEquals(seen.searches.at(-1), `Tissot ${REF}`);
});

Deno.test("an outage is never kept as a version nobody sells", async () => {
  const { kept, versions } = shelf();
  await ebayWith(() => "down").ask({ guesses: [REF] }, versions);
  assertEquals(kept.size, 0);
});

Deno.test("with no calls left, the search stops at once and is marked incomplete", async () => {
  const limit = ebayWith(() => "limit"), ours = ebayWith(() => [600, 620, 640]);
  const refused = await limit.ask({ guesses: [REF] }), stopped = await ours.ask({ guesses: [REF] }, undefined, () => Promise.resolve(false));
  assertEquals([refused.estimate, refused.isIncomplete, limit.seen.searches.length], [null, true, 1]);
  assertEquals([stopped.estimate, stopped.isIncomplete, ours.seen.searches.length], [null, true, 0]);
});
