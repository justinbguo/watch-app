import { assertEquals, assertRejects } from "@std/assert";
import { MODELS } from "./models.ts";
import { colorsIn, isOtherColor, isOtherEdition } from "./looks.ts";
import { findPrice, isSoldAs, type Listing, priceFrom, priceKey, priceSubject, type PriceSubject, reportListings, storable, storableChecked, type VersionPrice, type VersionPrices } from "./price.ts";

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
  assertEquals([estimate?.sample_count, estimate?.seller_count], [3, 3]);
});

Deno.test("sibling versions in one price group share a lookup key", () => {
  assertEquals(
    priceKey({ ...T80, reference: "124060", price_group_id: "rolex-submariner:a" }),
    "group.rolex-submariner:a",
  );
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
  assertEquals(named("Seiko", "Seiko Automatic Power Reserve", Array(3).fill("Seiko Automatic Power Reserve watch")), false);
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

const SILVER: PriceSubject = { brand: "Timex", name: "T80", case_material: "unknown", dial_color: "silver", isBroad: true };

Deno.test("a title counts against a watch only when it names another color of it", () => {
  const steel = { ...SILVER, case_material: "steel" as const };
  assertEquals(colorsIn("Seiko 5 Black Dial Silver Case Blue Strap"), ["black"]);
  assertEquals(isOtherColor(SILVER, "TIMEX T80 TW2R67000 INDIGLO BLACK DIGITAL WATCH"), true);
  assertEquals(isOtherColor(SILVER, "Timex T80 Gold Tone"), true);
  assertEquals(["Timex T80 Silver", "Timex T80 34mm", "Timex T80 on a black leather strap"].map((t) => isOtherColor(SILVER, t)), [false, false, false]);
  // The seller may mean the case, and a photo that shows no color rules nothing out.
  assertEquals(isOtherColor({ ...steel, dial_color: "black" }, "Seiko silver watch"), false);
  assertEquals(isOtherColor({ ...steel, dial_color: "unknown" }, "Seiko red watch"), false);
});

Deno.test("special editions and Minis count only when the photo shows one", () => {
  const titles = ["Timex T80 Space Invaders", "Timex T80 x Coca-Cola", "Timex Mini T80", "Timex T80 Limited Edition", "TIMEX T80 TEENY TINY TW2Y46500"];
  assertEquals(titles.map((t) => isOtherEdition(SILVER, t)), [true, true, true, true, true]);
  assertEquals(isOtherEdition(SILVER, "Timex T80 34 x 40 mm"), false);
  assertEquals(isOtherEdition({ name: "T80 Mini" }, "Timex Mini T80"), false);
  assertEquals(["Timex T80 Space Invaders", "Timex T80"].map((t) => isOtherEdition({ ...SILVER, edition: "space invaders" }, t)), [false, true]);
  assertEquals(priceKey({ ...SILVER, edition: "space invaders" }) === priceKey(SILVER), false);
});

Deno.test("one watch on Mercari and Poshmark counts once, and the T80 that started this gets no price", () => {
  const title = "TIMEX T80 TW2R67000 INDIGLO BLACK DIGITAL ALARM CHRONOGRAPH 34MM MEN'S WATCH";
  const found = [
    l(1, 102.77, { title, url: "https://www.mercari.com/us/item/m1/" }), l(2, 100, { title, url: "https://poshmark.com/listing/a" }),
    l(3, 125, { title: "Timex T80 Mens Watch 35mm Green Digital Black Resin Indiglo", url: "https://poshmark.com/listing/b" }),
  ];
  const look = (s: PriceSubject, anyColor = false) => priceFrom(s, found, found.map((x) => x.url), anyColor);
  assertEquals(look(SILVER).checked.map((c) => c.dropped), ["other_color", "other_color", "other_color"]);
  assertEquals([look(SILVER, true).estimate, look(SILVER, true).checked[1]!.dropped], [null, "duplicate"]);
  assertEquals(look({ ...SILVER, dial_color: "black" }).estimate, null);
});

/** eBay with set titles for each search. */
function titled(answers: (q: URLSearchParams) => [string, number][]) {
  const searches: string[] = [];
  const fetchFn = ((url: string) => {
    if (url.includes("/oauth2/token")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
    const q = new URL(url).searchParams;
    searches.push(`${q.get("q")}${q.get("aspect_filter")?.includes("Dial") ? " +dial" : ""}`);
    return Promise.resolve(Response.json({ itemSummaries: answers(q).map(([title, price], i) => ebayItem(i, price, { title })) }));
  }) as typeof fetch;
  return { searches, ask: (s: PriceSubject, versions?: VersionPrices) =>
    findPrice(s, { model: "none", openaiKey: "", versions, ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn } }, 0) };
}

Deno.test("the price uses this color when it can, and says so when it had to use others", async () => {
  const own = titled((q) => q.has("aspect_filter") ? [["Timex T80 Silver", 60], ["Timex T80", 70], ["Timex T80 Silver Digital", 80], ["Timex T80 Space Invaders", 290]] : []);
  const silver = await own.ask(SILVER);
  assertEquals([silver.estimate?.value_cents, silver.estimate?.has_other_colors], [7000, undefined]);
  assertEquals(silver.searches, [{ site: "ebay", query: "Timex T80, silver dial", is_guess: false, found: 4, used: 3, dropped: { special_edition: 1 }, result: "priced" }]);
  const mixed = titled((q) => q.has("aspect_filter") ? [] : [["Timex T80 Black", 50], ["Timex T80 Gold", 55], ["Timex T80", 60]]);
  const other = await mixed.ask(SILVER);
  assertEquals([other.estimate?.value_cents, other.estimate?.has_other_colors, other.estimate?.basis], [5500, true, "model"]);
  // With no metal to filter by, a third search would repeat the one by name.
  assertEquals(mixed.searches, ["Timex T80 +dial", "Timex T80"]);
});

Deno.test("a guessed version in another color does not set the price, now or from the shelf", async () => {
  const { versions } = shelf(), black: [string, number][] = [1, 2, 3].map((n) => [`Timex T80 Black TW2R67000 no ${n}`, 100 + n]);
  const { searches, ask } = titled((q) => q.get("q")!.includes("TW2R67000") ? black : [["Timex T80", 50], ["Timex T80 Silver", 55], ["Timex T80", 60]]);
  const guess = { ...SILVER, guesses: ["TW2R67000"] };
  const first = await ask(guess, versions), again = await ask(guess, versions), owner = await ask({ ...guess, dial_color: "black" }, versions);
  assertEquals([first, again, owner].map((f) => f.estimate?.value_cents), [5500, 5500, 10000]);
  assertEquals([first, again].map((f) => f.searches.map((x) => [x.result, x.is_guess])[0]), [["other_color", true], ["other_color", true]]);
  assertEquals(searches.filter((q) => q.includes("TW2R67000")).length, 1);
});

Deno.test("the report lists what counted first, with a reason for the rest, and eBay's can be left out", async () => {
  const found = await market([ebayItem(1, 90), ebayItem(2, 95, { title: "Timex T80 box only" })], [l(3, 100), l(4, 110)]).find();
  assertEquals(reportListings(found.checked).map((x) => [x.site, x.dropped]), [["ebay.com", null], ["shop3.com", null], ["shop4.com", null], ["ebay.com", "not_a_watch"]]);
  assertEquals(reportListings(found.checked.filter((c) => !c.listing.seller)).length, 2);
  assertEquals(found.searches.map((x) => [x.site, x.result]), [["ebay", "too_few"], ["web", "priced"]]);
});

Deno.test("a listing an earlier search kept did not set the price, so the report leaves it out", async () => {
  const { ask } = titled((q) => q.get("q")!.includes("TW2V74200")
    ? [["Timex T80 TW2V74200", 115], ["Timex Marlin TW2V74200X", 118]]
    : [["Timex T80 Silver", 60], ["Timex T80 Silver Digital", 70], ["Timex T80 34mm", 80], ["Timex T80 Space Invaders", 290]]);
  const found = await ask({ ...SILVER, guesses: ["TW2V74200"] });
  assertEquals(found.searches.map((x) => [x.is_guess, x.result]), [[true, "too_few"], [false, "priced"]]);
  const shown = reportListings(found.checked);
  assertEquals(shown.filter((x) => !x.dropped).map((x) => x.price_cents), [6000, 7000, 8000]);
  assertEquals(shown.some((x) => x.title === "Timex T80 TW2V74200"), false);
});

Deno.test("a guessed reference whose listings name another model falls back to the model name", async () => {
  const models = [
    { id: "longines-hydroconquest", brand: "Longines", name: "HydroConquest", aliases: [], rank: 1 as const },
    { id: "longines-conquest", brand: "Longines", name: "Conquest", aliases: [], rank: 1 as const },
  ];
  const hydro: PriceSubject = {
    brand: "Longines", name: "HydroConquest", case_material: "steel", dial_color: "black", isBroad: true, guesses: ["L3.720.4.52.6"],
  };
  const found = await findPrice(hydro, {
    model: "none", openaiKey: "", models,
    ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn: ((u: string) => {
      if (String(u).includes("oauth2")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
      const rows = String(u).includes("L3.720")
        ? [1, 2, 3, 4].map((n) => ebayItem(n, 1900 + n * 10, { title: `Longines Conquest L3.720.4.52.6 no ${n}` }))
        : [1, 2, 3, 4].map((n) => ebayItem(n + 10, 1200 + n * 10, { title: `Longines HydroConquest Black no ${n}` }));
      return Promise.resolve(Response.json({ itemSummaries: rows }));
    }) as typeof fetch },
  }, 0);
  assertEquals(found.estimate?.value_cents, 125000);
});

Deno.test("a guessed reference with over a third price outliers falls back to the model name", async () => {
  const { ask } = titled((q) => q.get("q")!.includes("TW2R79100")
    ? [
      ["Timex T80 TW2R79100 a", 40],
      ["Timex T80 TW2R79100 b", 45],
      ["Timex T80 TW2R79100 c", 210],
      ["Timex T80 TW2R79100 d", 275],
      ["Timex T80 TW2R79100 e", 350],
    ]
    : [
      ["Timex T80 Silver a", 75],
      ["Timex T80 Silver b", 80],
      ["Timex T80 Silver c", 85],
    ]);
  const found = await ask({ ...SILVER, guesses: ["TW2R79100"] });
  assertEquals(found.estimate?.value_cents, 8000);
});

Deno.test("wrong-model and noisy guesses stay rejected on version-cache hit", async () => {
  const models = [
    { id: "longines-hydroconquest", brand: "Longines", name: "HydroConquest", aliases: [], rank: 1 as const },
    { id: "longines-conquest", brand: "Longines", name: "Conquest", aliases: [], rank: 1 as const },
  ];
  const { versions } = shelf();
  const hydro: PriceSubject = {
    brand: "Longines", name: "HydroConquest", case_material: "steel", dial_color: "black", isBroad: true, guesses: ["L3.720.4.52.6"],
  };
  const fetchFn = ((u: string) => {
    if (String(u).includes("oauth2")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
    const rows = String(u).includes("L3.720")
      ? [1, 2, 3, 4].map((n) => ebayItem(n, 1900 + n * 10, { title: `Longines Conquest L3.720.4.52.6 no ${n}` }))
      : [1, 2, 3, 4].map((n) => ebayItem(n + 10, 1200 + n * 10, { title: `Longines HydroConquest Black no ${n}` }));
    return Promise.resolve(Response.json({ itemSummaries: rows }));
  }) as typeof fetch;
  const cfg = { model: "none", openaiKey: "", models, versions, ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn } };
  assertEquals((await findPrice(hydro, cfg, 0)).estimate?.value_cents, 125000);
  // Second scan hits ebay_version_prices and must still reject Conquest for HydroConquest.
  assertEquals((await findPrice(hydro, cfg, 0)).estimate?.value_cents, 125000);
  // A Conquest scan reuses the cached Conquest price.
  const conquest: PriceSubject = { ...hydro, name: "Conquest" };
  assertEquals((await findPrice(conquest, cfg, 0)).estimate?.value_cents, 195000);

  // Noisy guess (far_price > 1/3) must also stay rejected on the second scan.
  const { versions: v2 } = shelf();
  const { ask } = titled((q) => q.get("q")!.includes("TW2R79100")
    ? [["Timex T80 TW2R79100 a", 40], ["Timex T80 TW2R79100 b", 45], ["Timex T80 TW2R79100 c", 210], ["Timex T80 TW2R79100 d", 275], ["Timex T80 TW2R79100 e", 350]]
    : [["Timex T80 Silver a", 75], ["Timex T80 Silver b", 80], ["Timex T80 Silver c", 85]]);
  assertEquals((await ask({ ...SILVER, guesses: ["TW2R79100"] }, v2)).estimate?.value_cents, 8000);
  assertEquals((await ask({ ...SILVER, guesses: ["TW2R79100"] }, v2)).estimate?.value_cents, 8000);
});

Deno.test("rejected guess listings never leak into fallback pricing when eBay stops early", async () => {
  let n = 0;
  const fetchFn = ((u: string) => {
    if (String(u).includes("oauth2")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
    if (++n === 1) {
      return Promise.resolve(Response.json({
        itemSummaries: [40, 45, 210, 275, 350].map((p, i) => ebayItem(i, p, { title: `Timex T80 TW2R79100 no ${i}` })),
      }));
    }
    return Promise.resolve(new Response("", { status: 429 }));
  }) as typeof fetch;
  const found = await findPrice(
    { ...SILVER, guesses: ["TW2R79100"] },
    { model: "none", openaiKey: "", ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn } },
    0,
  );
  assertEquals([found.estimate, found.isIncomplete], [null, true]);
});

Deno.test("one seller flooding listings cannot override other sellers or set the range", () => {
  const flood: Listing[] = [
    ...Array.from({ length: 10 }, (_, i) => ({
      url: `https://www.ebay.com/itm/${i}`, title: "Rolex Submariner 124060", price: 2000 + i,
      currency: "USD", condition: "used" as const, seller: "ebay:shopA",
    })),
    { url: "https://www.ebay.com/itm/100", title: "Rolex Submariner 124060", price: 1100, currency: "USD", condition: "used", seller: "ebay:sellerB" },
    { url: "https://www.ebay.com/itm/101", title: "Rolex Submariner 124060", price: 1150, currency: "USD", condition: "used", seller: "ebay:sellerC" },
  ];
  const res = priceFrom({ brand: "Rolex", name: "Submariner", case_material: "steel", reference: "124060" }, flood, flood.map((x) => x.url));
  assertEquals(res.estimate?.value_cents, 115000);
});

Deno.test("new retail stock cannot skew far_price median and drop used watches", () => {
  const listings: Listing[] = [
    l(1, 100, { condition: "used" }), l(2, 110, { condition: "used" }), l(3, 120, { condition: "used" }),
    l(4, 350, { condition: "new" }), l(5, 360, { condition: "new" }), l(6, 370, { condition: "new" }), l(7, 380, { condition: "new" }),
  ];
  const res = priceFrom(T80, listings, listings.map((x) => x.url));
  assertEquals(res.estimate?.value_cents, 11000);
});

Deno.test("web listings enforce brand, not-a-watch, and precious-metal filters", () => {
  const seiko = [1, 2, 3].map((n) => l(n, 150 + n * 5, { title: `Seiko Tank Quartz Watch #${n}` }));
  assertEquals(priceFrom({ brand: "Cartier", name: "Tank", case_material: "steel" }, seiko, seiko.map((x) => x.url)).estimate, null);
  const bad = [
    l(1, 15000, { title: "Rolex Submariner 18k Solid Gold Case Watch" }),
    l(2, 16000, { title: "Rolex Submariner Box Only Original Green" }),
    l(3, 17000, { title: "Rolex Submariner Replica For Parts Not Working" }),
  ];
  assertEquals(priceFrom({ brand: "Rolex", name: "Submariner", case_material: "steel" }, bad, bad.map((x) => x.url)).estimate, null);
});

Deno.test("non-Latin names do not match arbitrary listings and priceKey cleans guesses", () => {
  const other = [1, 2, 3].map((n) => l(n, 100 + n * 5, { title: `Casio F-91W Watch ${n}` }));
  assertEquals(priceFrom({ brand: "Восток", name: "Амфибия", case_material: "steel" }, other, other.map((x) => x.url)).estimate, null);
  const gshock: PriceSubject = { brand: "Casio", name: "G-Shock", case_material: "resin", dial_color: "black", isBroad: true };
  assertEquals(priceKey({ ...gshock, guesses: ["3208"] }), priceKey(gshock));
  assertEquals(priceKey({ ...gshock, guesses: ["---"] }), priceKey(gshock));
});

Deno.test("realistic listing title accuracy: model color names, editions, brands, and metals", async () => {
  // Model name color ("Black Bay") must not count as a black dial on a blue-dial watch.
  const bbBlue = { brand: "Tudor", name: "Black Bay 58", case_material: "steel" as const, dial_color: "blue" as const, isBroad: true };
  assertEquals(isOtherColor(bbBlue, "Tudor Black Bay 58 M79030B 39mm"), false);
  assertEquals(isOtherColor(bbBlue, "Tudor Black Bay 58 Black 79030N 39mm"), true);
  assertEquals(colorsIn("Seiko 5 Black Case Blue"), ["blue"]);

  // X Serial, Limited Warranty, and edition accent/spacing normalization.
  assertEquals(isOtherEdition({ name: "Submariner" }, "Rolex Submariner X Serial 1991"), false);
  assertEquals(isOtherEdition({ name: "Submariner" }, "Rolex Submariner 124060 2 Year Limited Warranty"), false);
  assertEquals(isOtherEdition({ name: "G-Shock", edition: "pokémon" }, "Casio G-Shock Pokemon Watch"), false);
  assertEquals(isOtherEdition({ name: "T80", edition: "coca cola" }, "Timex T80 CocaCola"), false);

  // Substring model names must not cross-match (Date vs Datejust, Conquest vs HydroConquest).
  const dj = [1, 2, 3].map((n) => l(n, 10000 + n * 100, { title: `Rolex Datejust 126334 #${n}` }));
  assertEquals(priceFrom({ brand: "Rolex", name: "Date", case_material: "steel" }, dj, dj.map((x) => x.url)).estimate, null);
  const hc = [1, 2, 3].map((n) => l(n, 1200 + n * 20, { title: `Longines HydroConquest 41mm #${n}` }));
  assertEquals(priceFrom({ brand: "Longines", name: "Conquest", case_material: "steel" }, hc, hc.map((x) => x.url)).estimate, null);

  // Multi-word brands (Nomos Glashütte) and Roman numeral II <-> 2.
  const nomos = [1, 2, 3].map((n) => ({
    url: `https://www.ebay.com/itm/${n}`, title: `NOMOS Tangente 38mm Manual Wind #${n}`, price: 1400 + n * 20,
    currency: "USD", condition: "used" as const, seller: `ebay:s${n}`,
  }));
  assertEquals(priceFrom({ brand: "Nomos Glashütte", name: "Tangente", case_material: "steel" }, nomos, nomos.map((x) => x.url)).estimate?.value_cents, 145000);

  // Steel Rolex Rolesor with 18k white gold fluted bezel survives; empty box & bezel insert are dropped.
  const { ask } = titled(() => [
    ["Rolex Datejust 41 126334 Stainless Steel 18k White Gold Fluted Bezel Blue Dial", 12000],
    ["Rolex Datejust 16234 Steel 18kt WG Bezel Watch", 12200],
    ["Rolex Datejust 126334 Steel Blue Dial", 12400],
    ["Rolex Datejust 126334 Empty Box & Papers", 350],
    ["Rolex Datejust 126334 Ceramic Bezel Insert", 450],
  ]);
  const res = await ask({ brand: "Rolex", name: "Datejust", case_material: "steel", dial_color: "blue", isBroad: true });
  assertEquals(res.estimate?.value_cents, 1220000);
  assertEquals(res.checked.filter((c) => c.dropped === "not_a_watch").length, 2);

  // A steel Yacht-Master is sold as "Steel & Platinum"; a solid platinum one is another watch.
  const ym = ["Steel & Platinum", "Platinum Bezel", "Steel/Platinum 40mm", "Solid Platinum Case"].map((metal, n) =>
    l(n + 1, 12000 + n * 100, { title: `Rolex Yacht-Master 116622 ${metal}` })
  );
  const rolesium = priceFrom({ brand: "Rolex", name: "Yacht-Master", case_material: "steel" }, ym, ym.map((x) => x.url));
  assertEquals(rolesium.checked.map((c) => c.dropped), [null, null, null, "other_metal"]);
});

Deno.test("a cached miss logs too_few rather than saved", async () => {
  const { versions } = shelf();
  const { ask } = titled((q) => q.get("q")!.includes("TW2V74200") ? [] : [["Timex T80 Silver a", 60], ["Timex T80 Silver b", 70], ["Timex T80 Silver c", 80]]);
  await ask({ ...SILVER, guesses: ["TW2V74200"] }, versions);
  const second = await ask({ ...SILVER, guesses: ["TW2V74200"] }, versions);
  assertEquals(second.searches[0]?.result, "too_few");
});

Deno.test("storableChecked strips eBay and international eBay or blocked sites from saved reports", () => {
  const kept = storableChecked([
    { listing: l(1, 100, { url: "https://www.ebay.co.uk/itm/123" }), dropped: null },
    { listing: l(2, 100, { url: "https://www.ebay.com/itm/456" }), dropped: null },
    { listing: l(3, 100, { url: "https://www.chrono24.com/rolex/1" }), dropped: "blocked_site" },
    { listing: l(4, 100, { url: "https://www.jomashop.com/watch-1.html" }), dropped: null },
  ]);
  assertEquals(kept.map((c) => c.listing.url), ["https://www.jomashop.com/watch-1.html"]);
});

const QP: PriceSubject = {
  brand: "Jaeger-LeCoultre", name: "Master Control", case_material: "steel", isBroad: true, features: ["perpetual calendar"],
};
const qp = (n: number, price: number, title: string) => l(n, price, { title: `Jaeger-LeCoultre ${title}` });

Deno.test("a perpetual calendar is priced only from perpetual calendars and listings of its reference", () => {
  const p = priceFrom(QP, [
    qp(1, 43000, "Master Control Perpetual Calendar Q4178180"),
    qp(2, 45000, "Master Control Chronometre Perpetual Calendar Q4178180 39mm"),
    qp(3, 46000, "Master Control Q4178180"),
    qp(4, 9000, "Master Control Date"),
    qp(5, 27000, "Master Control Perpetual Calendar Q149842A"),
  ], pages);
  assertEquals([p.estimate?.value_cents, p.estimate?.basis], [4500000, "listings"]);
  assertEquals(p.checked.map((c) => c.dropped), [null, null, null, "other_version", "other_version"]);
});

Deno.test("a plain watch is not priced from its chronograph or perpetual calendar", () => {
  const plain: PriceSubject = { brand: "Jaeger-LeCoultre", name: "Master Control", case_material: "steel", isBroad: true };
  const p = priceFrom(plain, [
    qp(1, 9000, "Master Control Date"), qp(2, 9500, "Master Control"), qp(3, 10000, "Master Control"),
    qp(4, 15000, "Master Control Chronograph"), qp(5, 30000, "Master Control Perpetual Calendar"),
  ], pages);
  assertEquals(p.checked.map((c) => c.dropped), [null, null, null, "other_version", "other_version"]);
});

Deno.test("chronograph narrows the listings only when enough sellers say it", () => {
  const chrono: PriceSubject = { brand: "Casio", name: "Edifice", case_material: "steel", isBroad: true, features: ["chronograph"] };
  const titled = (n: number, price: number, title: string) => l(n, price, { title: `Casio Edifice ${title}` });
  const one = [titled(1, 100, "Chronograph"), titled(2, 110, "watch"), titled(3, 120, "watch")];
  assertEquals(priceFrom(chrono, one, pages).listings.length, 3);
  const enough = [...one, titled(4, 105, "Chronograph"), titled(5, 115, "Chrono")];
  assertEquals(priceFrom(chrono, enough, pages).listings.length, 3);
});

Deno.test("a complication is read from the photo unless the name or brand always has it", () => {
  const read = (brand: string, model_family: string, complications: string[]) =>
    priceSubject({ kind: "unlisted", brand, name: model_family } as never, {
      brand, model_family, variant: "", complications, visible_dial_text: [], optional_candidate_refs: [],
      dial_color: "blue", case_material: "steel",
    } as never, null, null)?.features;
  assertEquals(read("Jaeger-LeCoultre", "Master Control", ["perpetual calendar", "moonphase"]), ["perpetual calendar"]);
  assertEquals(read("Omega", "Speedmaster", ["chronograph"]), undefined);
  assertEquals(read("Citizen", "Attesa", ["perpetual calendar", "world time"]), ["world time"]);
  assertEquals(read("Rolex", "Datejust", ["Oyster Perpetual", "date"]), undefined);
  assertEquals(priceKey(QP) === priceKey({ ...QP, features: undefined }), false);
});

/** The lookup answers with pages, the listing search with listings, and every page counts as opened. */
function looker(stated: { url: string; reference: string }[], listings: Listing[]) {
  const asked: string[] = [];
  const fetchFn = ((_: unknown, init: RequestInit) => {
    const body = JSON.parse(String(init.body)), isLookUp = body.text.format.name === "pages";
    asked.push(body.input);
    const rows = isLookUp ? { pages: stated } : { listings };
    return Promise.resolve(Response.json({
      output: [
        { type: "web_search_call", action: { type: "search", sources: [...stated, ...listings].map((x) => ({ url: x.url })) } },
        { type: "message", content: [{ text: JSON.stringify(rows) }] },
      ],
      usage: { input_tokens: 0, output_tokens: 0 },
    }));
  }) as typeof fetch;
  return { asked, find: () => findPrice(QP, { model: "gpt-6-luna", openaiKey: "k", fetchFn }) };
}

Deno.test("a rare watch's reference is looked up, then searched for, once two sites agree", async () => {
  const listed = [
    qp(1, 43000, "Master Control Q4178180"), qp(2, 45000, "Master Control Q4178180"),
    qp(3, 46000, "Master Control Q4178180"),
  ];
  const stated = [{ url: "https://maker.com/w", reference: "Q4178180" }, { url: "https://dealer.com/w", reference: "q4178180" }];
  const two = looker(stated, listed);
  const found = await two.find();
  assertEquals([found.estimate?.value_cents, found.estimate?.basis, two.asked.length], [4500000, "listings", 2]);
  assertEquals(two.asked[1]!.includes("reference Q4178180"), true);
  assertEquals(found.usd, 0.02);
  // One site is not agreement, so listings that print only that reference do not count.
  const one = looker(stated.slice(0, 1), listed);
  assertEquals((await one.find()).estimate, null);
  assertEquals(one.asked.some((input) => input.includes("reference Q4178180")), false);
});
