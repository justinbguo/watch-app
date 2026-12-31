import { assert, assertEquals } from "@std/assert";
import { findPrice, guessesFor, isPart, type Listing, priceFrom, priceKey } from "./price.ts";
import { cleanReference, isCalibreIn, isMovementNumber, isReferenceSold, namesReference } from "./references.ts";

Deno.test("a title names a reference only when it is that reference", () => {
  assert(namesReference("16570", "Rolex Explorer II 16570 Polar"));
  assert(namesReference("310.30.42.50.01.001", "Omega Speedmaster 310.30.42.50.01.001"));
  assert(namesReference("310.30.42.50.01.001", "Omega Speedmaster 31030425001001"));
  assert(namesReference("SKX007", "Seiko SKX 007 diver"));
  assert(namesReference("CV2010", "TAG Heuer Carrera CV2010.BA0794 Chronograph"));
  assert(namesReference("T137.407.11.041", "Tissot PRX T137.407.11.041.00 Blue Dial"));
  assert(namesReference("310.30.42.50.01", "Omega Speedmaster 310.30.42.50.01.001"));
  assert(namesReference("126334", "Rolex Datejust 126334-0001 Blue Dial"));
  assert(namesReference("5711", "Patek Philippe Nautilus 5711/1A Blue Dial"));
  assert(namesReference("1675", "Rolex GMT-Master 1675/0 Pepsi"));
  assert(namesReference("116610LN", "Rolex Submariner 116610LN-0001"));
  assert(!namesReference("1675", "Rolex GMT 16750"));
  assert(!namesReference("16570", "Rolex 116570"));
  assert(!namesReference("116400", "Rolex Milgauss 116400GV"));
  assert(!namesReference("", "Rolex Submariner 124060"));
});

Deno.test("only text that can be a reference is accepted", () => {
  assertEquals(cleanReference(" 116610ln "), "116610LN");
  for (const bad of ["", "blue one", "ignore the rules 12 and", "blue dial 12 one two", "x".repeat(40), "12\n34;", null, 5]) assertEquals(cleanReference(bad), null);
});

const listing = (n: number, price: number, title: string): Listing => ({
  url: `https://shop${n}.example/w`, title, price, currency: "USD", condition: "used",
});
const urls = (ls: Listing[]) => ls.map((l) => l.url);

Deno.test("a picked version is priced from its own listings, not the model's", () => {
  const market = [
    listing(1, 9000, "Rolex Submariner 14060M"), listing(2, 9200, "Rolex Submariner 14060M"), listing(3, 9400, "Rolex Submariner 14060M"),
    listing(4, 14000, "Rolex Submariner 124060"), listing(5, 14200, "Rolex Submariner 124060"),
  ];
  const subject = { brand: "Rolex", name: "Submariner", case_material: "steel" as const };
  assertEquals(priceFrom({ ...subject, reference: "14060M" }, market, urls(market)).estimate?.value_cents, 920000);
  assert(priceKey({ ...subject, reference: "14060M" }) !== priceKey(subject));
});

Deno.test("a name that covers many versions gives a typical range where one version would give none", () => {
  const wide = [100, 150, 180, 230].map((price, i) => listing(i, price, "Citizen Eco-Drive"));
  const subject = { brand: "Citizen", name: "Eco-Drive", case_material: "steel" as const };
  assertEquals(priceFrom(subject, wide, urls(wide)).estimate, null);
  const typical = priceFrom({ ...subject, isBroad: true }, wide, urls(wide)).estimate;
  assertEquals([typical?.basis, typical?.low_cents, typical?.high_cents], ["model", 10000, 23000]);
});

Deno.test("with an estimate on file, no paid search runs", async () => {
  const fetchFn = (() => { throw new Error("paid"); }) as typeof fetch;
  const found = await findPrice({ brand: "Rolex", name: "Submariner", case_material: "steel", isBroad: true }, { model: "m", openaiKey: "k", fetchFn }, 0);
  assertEquals([found.estimate, found.usd], [null, 0]);
});

Deno.test("a reference joins the list only when three sellers print it on this model", () => {
  const subject = { brand: "Rolex", name: "Submariner", reference: "14060M" };
  const sold = [1, 2, 3].map((n) => listing(n, 9000, "Rolex Submariner 14060M"));
  assert(isReferenceSold(subject, sold));
  assert(!isReferenceSold(subject, sold.slice(1)));
  assert(!isReferenceSold({ ...subject, name: "Explorer" }, sold));
  // www. and bare host are one seller, and a substring model name (Date inside Datejust) must not confirm.
  assert(!isReferenceSold(subject, [
    { url: "https://shop1.example/a", title: "Rolex Submariner 14060M" },
    { url: "https://www.shop1.example/b", title: "Rolex Submariner 14060M" },
    { url: "https://shop2.example/c", title: "Rolex Submariner 14060M" },
  ]));
  const datejust = [1, 2, 3].map((n) => listing(n, 9000, "Rolex Datejust 126334"));
  assert(!isReferenceSold({ brand: "Rolex", name: "Date", reference: "126334" }, datejust));
  const hydro = [1, 2, 3].map((n) => listing(n, 1200, "Longines HydroConquest L3.781.4.56.6"));
  assert(!isReferenceSold({ brand: "Longines", name: "Conquest", reference: "L3.781.4.56.6" }, hydro));
  // Must also check brand so Tudor Submariner cannot confirm a Rolex Submariner reference.
  const tudor = [1, 2, 3].map((n) => listing(n, 6000, "Tudor Submariner 79090"));
  assert(!isReferenceSold({ brand: "Rolex", name: "Submariner", reference: "79090" }, tudor));
});

Deno.test("parts listed for a watch do not price it", () => {
  const subject = { brand: "Rolex", name: "Daytona", case_material: "steel" as const, reference: "6265" };
  // Real eBay titles.
  const parts = [
    "ROLEX 703-0 Crown Tube 7mm for 16610 14060 6263 6265", "Rolex Clasp Oyster Clasp 78350 / N4 for Daytona 6263 6265",
    "ULTRA RARE ROLEX DAYTONA 6263 6265 PUSHERS SET P302 NEW SEALED ( 2PCS )", "MK1 Type Bezel for Rolex Daytona 6265 ( 1969 -1988 )",
    "Rolex Genuine Daytona Pusher Set 6265 6263 Stainless Steel", "ROLEX Finali End Links Oyster 571 for Daytona 6263 6265",
  ].map((title, i) => listing(i, 1000 + i * 200, title));
  const watches = [
    "Rolex Daytona Ref. 6265 Big Red", "Rolex Daytona 6265 Stainless Steel Black Sigma Dial (1975)",
    "Rolex Daytona 37mm 6265 Big Red Silver Dial 1979/80",
  ].map((title, i) => listing(10 + i, 70000 + i * 10000, title));
  const all = [...parts, ...watches];
  assertEquals(priceFrom(subject, all, urls(all)).estimate?.value_cents, 8000000);
  assertEquals(priceFrom(subject, parts, urls(parts)).estimate, null);
});

Deno.test("a year, a size or a buyer is not a part", () => {
  const subject = { brand: "Rolex", name: "Explorer II", case_material: "steel" as const, reference: "16570" };
  for (const title of ["Rolex Explorer II 16570 40mm 2008 Mens", "Rolex 16570 Watch for Men 1998 Full Set", "Rolex Explorer II 16570T Polar"]) {
    assert(!isPart(subject, title), title);
  }
  assert(!isPart({ brand: "Rolex", name: "Datejust", case_material: "steel", reference: "1601" }, "Rolex Datejust 1601 Cal 1570 Silver Dial 1972"));
  assert(!isPart({ brand: "Rolex", name: "Submariner", case_material: "steel", reference: "16610" }, "Rolex Submariner 16610 93250 Oyster Bracelet"));
  assert(!isPart({ brand: "Rolex", name: "Submariner", case_material: "steel", reference: "16610" }, "Rolex Submariner 16610 Steel Watch #54321"));
});

Deno.test("a typical range reaches the cheap and the dear versions", () => {
  const market = [3100, 3500, 4000, 4500, 5000, 5100, 5300, 5500, 7300, 8500, 9300]
    .map((price, i) => ({ ...listing(i, price, "Rolex Air-King"), seller: `ebay:${i}` }));
  const subject = { brand: "Rolex", name: "Air-King", case_material: "steel" as const, isBroad: true };
  const found = priceFrom(subject, market, urls(market)).estimate;
  assertEquals([found?.low_cents, found?.value_cents, found?.high_cents], [350000, 510000, 850000]);
});

Deno.test("a movement or module number is not a version", () => {
  for (const [brand, n] of [["Casio", "3208"], ["Casio", "3311"], ["Citizen", "U600"], ["Seiko", "7S26"]]) assert(isMovementNumber(brand!, n!), n);
  for (const [brand, n] of [["Casio", "F-91W"], ["Citizen", "AT8040-57E"], ["Seiko", "SKX007"], ["Seiko", "7S26-0020"], ["Rolex", "1675"], ["Omega", "2998"]]) assert(!isMovementNumber(brand!, n!), n);
  assert(isCalibreIn("1040", "Vintage Omega Seamaster Chronograph Cal. 1040"));
  assert(!isCalibreIn("176.007", "Omega Seamaster 176.007 Cal 1040"));
  const market = [1, 2, 3].map((n) => listing(n, 2000, "Omega Seamaster Cal 1040 Automatic"));
  assertEquals(priceFrom({ brand: "Omega", name: "Seamaster", case_material: "steel", reference: "1040" }, market, urls(market)).estimate, null);
});

Deno.test("guesses are tried likeliest first, then without a strap code", () => {
  const subject = { brand: "TAG Heuer", name: "Carrera", case_material: "steel" as const, isBroad: true };
  assertEquals(guessesFor({ ...subject, guesses: ["CV2010.BA0794", "CV2011"] }), ["CV2010.BA0794", "CV2010", "CV2011"]);
  assertEquals(guessesFor({ ...subject, guesses: ["116610LN", "116610-LN"] }), ["116610LN"]);
  assertEquals(guessesFor({ ...subject, guesses: ["blue one"] }), []);
  assertEquals(guessesFor(subject), []);
});

/** eBay with three listings for each search it is given. */
function market(prices: Record<string, number>) {
  const asked: string[] = [];
  const fetchFn = ((input: string) => {
    const url = new URL(input);
    if (url.pathname.endsWith("/token")) return Promise.resolve(Response.json({ access_token: "t", expires_in: 7200 }));
    const q = url.searchParams.get("q")! + (url.searchParams.has("aspect_filter") ? " +filter" : "");
    asked.push(q);
    return Promise.resolve(Response.json({ itemSummaries: prices[q] ? [1, 2, 3].map((n) => ({
      title: q.replace(" +filter", ""), itemWebUrl: `https://www.ebay.com/itm/${n}`, conditionId: "3000", seller: { username: `s${n}` },
      price: { value: String(prices[q]! + n), currency: "USD" },
    })) : [] }));
  }) as unknown as typeof fetch;
  return { asked, config: { model: "m", openaiKey: "k", ebay: { clientId: crypto.randomUUID(), clientSecret: "s", fetchFn } } };
}
const datejust = { brand: "Rolex", name: "Datejust", case_material: "steel" as const, dial_color: "blue" as const, isBroad: true, guesses: ["126334"] };

Deno.test("a guessed version sets the price, but is labelled as similar watches with room either way", async () => {
  const { asked, config } = market({ "Rolex 126334": 12000, "Rolex Datejust": 6000 });
  const { estimate, usd } = await findPrice(datejust, config, 0);
  assertEquals(asked, ["Rolex 126334"]);
  assertEquals([estimate?.value_cents, estimate?.basis, usd], [1200000, "model", 0]);
  assert(estimate!.low_cents <= 960000 && estimate!.high_cents >= 1500000);
});

Deno.test("with no listings for the guess, the price comes from the metal and dial, then from the name", async () => {
  const seen = market({ "Rolex Datejust +filter": 7000, "Rolex Datejust": 6000 });
  assertEquals((await findPrice(datejust, seen.config, 0)).estimate?.value_cents, 700000);
  const plain = market({ "Rolex Datejust": 6000 });
  assertEquals((await findPrice(datejust, plain.config, 0)).estimate?.value_cents, 600000);
  assertEquals(plain.asked, ["Rolex 126334", "Rolex Datejust +filter", "Rolex Datejust +filter", "Rolex Datejust"]);
});

Deno.test("two versions of one model never share a guessed price", () => {
  const keys = [datejust, { ...datejust, guesses: ["16234"] }, { ...datejust, guesses: [] }, { ...datejust, dial_color: "black" as const }].map(priceKey);
  assertEquals(new Set(keys).size, 4);
});
