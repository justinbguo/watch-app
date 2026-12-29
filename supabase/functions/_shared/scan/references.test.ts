import { assert, assertEquals } from "@std/assert";
import { findPrice, isPart, type Listing, priceFrom, priceKey } from "./price.ts";
import { cleanReference, isReferenceSold, namesReference, referencesOf, versionsOf } from "./references.ts";
import type { CanonicalModel, KnownReference, Traits } from "./types.ts";

const sub: CanonicalModel = { id: "sub", brand: "Rolex", name: "Submariner", aliases: [], rank: 1 };
const gmt: CanonicalModel = { id: "gmt", brand: "Rolex", name: "GMT-Master II", aliases: [], rank: 1 };
const ref = (id: string, model_id: string, reference: string): KnownReference => ({
  id, model_id, reference, dial_color: "black", case_material: "steel", size_mm: 40, years: "",
});
const traits = (refs: string[]) => ({
  brand: "Rolex", model_family: "Submariner", variant: "", dial_color: "black", bezel_type: "dive", bezel_color: "black",
  complications: [], case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", visible_dial_text: [],
  optional_candidate_refs: refs,
} as Traits);
const seen = (reference: string, sellers: number) =>
  Array.from({ length: sellers }, (_, i) => ({ title: `Rolex Submariner ${reference} 40mm 2008`, seller: `${reference}-${i}` }));
const names = (list: { reference: string | null }[]) => list.map((v) => v.reference);

Deno.test("a model with nothing on file still offers versions, the AI's guess first", () => {
  const found = versionsOf(sub, traits(["16610"]), [sub], [], [...seen("14060M", 5), ...seen("5513", 3), ...seen("168000", 2)]);
  assertEquals(names(found), ["16610", "14060M", "5513"]);
  assert(found.every((v) => v.reference_id === null && v.model_id === "sub"));
});

Deno.test("one version on file is offered, never assumed", () => {
  const found = versionsOf(sub, traits(["5513"]), [sub], [ref("a", "sub", "124060")], seen("5513", 4));
  assertEquals(names(found), ["5513"]);
});

Deno.test("a reference we know belongs to another model is not offered", () => {
  const refs = [ref("g", "gmt", "16710")];
  assertEquals(names(versionsOf(sub, traits(["16710"]), [sub, gmt], refs, seen("16610", 2))), ["16610"]);
});

Deno.test("look-alikes of another brand, one seller alone, sizes and years give no reference", () => {
  const titles = [["Tudor Submariner 79090", "a"], ["Tudor Submariner 79090", "b"], ["Rolex 16610 40mm 2008 300m", "a"], ["Rolex 14060 40mm 2008 300m", "b"]];
  assertEquals(referencesOf("Rolex", titles.map(([title, seller]) => ({ title: title!, seller: seller! }))), []);
});

Deno.test("a title names a reference only when it is that reference", () => {
  assert(namesReference("16570", "Rolex Explorer II 16570 Polar"));
  assert(namesReference("310.30.42.50.01.001", "Omega Speedmaster 310.30.42.50.01.001"));
  assert(namesReference("310.30.42.50.01.001", "Omega Speedmaster 31030425001001"));
  assert(namesReference("SKX007", "Seiko SKX 007 diver"));
  assert(!namesReference("1675", "Rolex GMT 16750"));
  assert(!namesReference("16570", "Rolex 116570"));
  assert(!namesReference("116400", "Rolex Milgauss 116400GV"));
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
});

Deno.test("a typical range reaches the cheap and the dear versions", () => {
  const market = [3100, 3500, 4000, 4500, 5000, 5100, 5300, 5500, 7300, 8500, 9300]
    .map((price, i) => ({ ...listing(i, price, "Rolex Air-King"), seller: `ebay:${i}` }));
  const subject = { brand: "Rolex", name: "Air-King", case_material: "steel" as const, isBroad: true };
  const found = priceFrom(subject, market, urls(market)).estimate;
  assertEquals([found?.low_cents, found?.value_cents, found?.high_cents], [350000, 510000, 850000]);
});
