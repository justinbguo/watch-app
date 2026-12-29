import { Database, type Details } from "./db.ts";
import { parseTpp } from "./tpp.ts";

function eq(actual: unknown, expected: unknown) {
  if (actual !== expected) throw new Error(`expected ${expected}, got ${actual}`);
}
const csv = `brand,family,reference,name,movement,material,diameter_mm,water_resistance,year_produced,image_url,url
Rolex,Datejust 41,126334-0001,Datejust 41 Steel / Oyster / Blue,,Steel,41,,,,
Rolex,Datejust 41,126334-0002,Datejust 41 Steel / Jubilee / Blue,,Steel,41,,,,
Rolex,Datejust 41,126334-0013,Datejust 41 Steel / Oyster / Black,,Steel,41,,,,
Rolex,GMT-Master,126710BLNR-0002 (aka: Batgirl),GMT-Master II Steel / BLNR / Jubilee,,Steel,40,,,,
Omega,Aqua Terra,231.10.39.21.06.001 (aka: 23110392106001),Seamaster Aqua Terra 150M / Grey / Bracelet,,Steel,38.5,,,,
Lorier,Falcon,N/A,Falcon Black,,Steel,36,,,,
`;
const open = () => {
  const db = new Database(":memory:");
  db.importRows(parseTpp(csv), "test");
  return db;
};
const d = (brand: string, reference: string, dial: string): Details => ({ brand, model: "x", reference, dial });
const scan = (db: Database, id: string, hash: string) => db.putScan({ id, at: id, hash } as never);

Deno.test("resolve knows a watch however the reference is typed", () => {
  const db = open();
  eq(db.count(), 5);
  const r = db.resolve(d("Omega", "23110392106001", "grey"));
  eq(r.kind, "known");
  eq(db.resolve(d("Rolex", "M126334-0013", "black")).kind, "known");
  eq(db.resolve(d("Rolex", "126334", "black")).kind, "known");
  db.close();
});

Deno.test("resolve asks instead of guessing", () => {
  const db = open();
  const many = db.resolve(d("Rolex", "126334", "blue"));
  eq(many.kind === "choose" && many.options.length, 2);
  eq(db.resolve(d("Rolex", "126334-0001", "green")).kind, "conflict");
  eq(db.resolve(d("Rolex", "999999", "green")).kind, "new");
  eq(db.resolve(d("Lorier", "N/A", "black")).kind, "new");
  db.close();
});

Deno.test("a new watch is stored once, then recognized and confirmed by a second photo", () => {
  const db = open();
  const mine = d("Cartier", "WSSA0029", "silver");
  scan(db, "s1", "h1");
  const first = db.saveWatch(mine);
  eq(first.added, true);
  db.linkScan("s1", first.watch.id, "h1");
  eq(db.get(first.watch.id)!.status, "provisional");

  scan(db, "s2", "h1");
  db.linkScan("s2", first.watch.id, "h1");
  eq(db.get(first.watch.id)!.status, "provisional"); // the same file twice proves nothing

  const again = db.resolve({ ...mine, reference: "wssa 0029" });
  eq(again.kind === "known" && again.watch.id, first.watch.id);
  scan(db, "s3", "h2");
  db.linkScan("s3", first.watch.id, "h2");
  eq(db.get(first.watch.id)!.status, "confirmed");
  db.close();
});

Deno.test("a scan fills missing facts but never overwrites one", () => {
  const db = open();
  const r = db.resolve(d("Rolex", "126710BLNR", "black"));
  if (r.kind !== "known") throw new Error(r.kind);
  eq(r.watch.dial, "unknown");
  eq(db.saveWatch(d("Rolex", "126710BLNR", "black"), r.watch.id).watch.dial, "black");
  eq(db.saveWatch(d("Rolex", "126710BLNR", "white"), r.watch.id).watch.dial, "black");
  db.close();
});

Deno.test("import can run again without duplicates, and search finds by words", () => {
  const db = open();
  eq(db.importRows(parseTpp(csv), "test"), 0);
  eq(db.search("batgirl")[0].reference, "126710BLNR-0002");
  eq(db.search("omega aqua terra grey").length, 1);
  db.close();
});

Deno.test("a short reference on file does not hide its longer versions", () => {
  const db = new Database(":memory:");
  const d = { brand: "Rolex", model: "Datejust" };
  db.saveWatch({ ...d, reference: "126334", dial: "blue" });
  db.saveWatch({ ...d, reference: "126334-0001", dial: "blue" });
  db.saveWatch({ ...d, reference: "126334-0013", dial: "grey" });
  eq(db.resolve({ ...d, reference: "126334", dial: "blue" }).kind, "choose");
  const grey = db.resolve({ ...d, reference: "126334", dial: "grey" });
  eq(grey.kind === "known" && grey.watch.reference, "126334-0013");
  eq(db.resolve({ ...d, reference: "126334-0001", dial: "blue" }).kind, "known");
  db.close();
});

Deno.test("without a color, only a single version is known", () => {
  const db = open();
  eq(db.resolve(d("Omega", "231.10.39.21.06.001", "unknown")).kind, "known");
  eq(db.resolve(d("Rolex", "126334", "unknown")).kind, "choose");
  eq(db.resolve(d("Rolex", "126334-0013", "unknown")).kind, "known");
  eq(db.resolve(d("Rolex", "999999", "unknown")).kind, "new");
  db.close();
});

Deno.test("a price belongs to a model and metal until a reference is chosen", () => {
  const db = open();
  const price = (typical: number) => ({
    typical, low: 1, high: 2, basis: "used" as const, listings: [], rejected: 0, at: "", usd: 0,
  });
  const w = { brand: "Rolex", modelKey: "rolex-datejust", metal: "steel", reference: "" };
  db.putPrice(w, price(8000));
  db.putPrice({ ...w, metal: "two_tone" }, price(11000));
  db.putPrice({ ...w, reference: "126334" }, price(9500));
  eq(db.price(w)?.typical, 8000);
  eq(db.price({ ...w, metal: "two_tone" })?.typical, 11000);
  eq(db.price({ ...w, reference: "M126334" })?.typical, 9500);
  eq(db.price({ ...w, metal: "platinum" }), undefined);
  db.close();
});

Deno.test("a model waits for review once, however often it is scanned", () => {
  const db = open();
  const r = { brand: "Benjamin James", name: "Scarifour", status: "unchecked" as const, sources: [], note: "", usd: .01, at: "1" };
  db.putReview(r);
  db.putReview({ ...r, brand: "BENJAMIN JAMES", name: "scarifour", status: "found", sources: ["https://a.com/x"], at: "2" });
  eq(db.reviews().length, 1);
  eq(db.review("benjamin james", "Scarifour")?.seen, 2);
  eq(db.reviews()[0].status, "found");
  eq(db.reviews()[0].usd, .02);
  db.close();
});
