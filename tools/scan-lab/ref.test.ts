import { buildAlternates, compareRefs, type RefMatch, standardizeRef } from "./ref.ts";
import { guessDial } from "./tpp.ts";

function eq(actual: unknown, expected: unknown, label = "") {
  if (actual !== expected) throw new Error(`${label} expected ${expected}, got ${actual}`);
}

const cases: [string, string, string, RefMatch][] = [
  ["Rolex", "126334", "M126334-0001", "same"],
  ["Rolex", "126334-0001", "126334-0002", "base"],
  ["Rolex", "126710BLNR", "126710BLRO-0001", "different"],
  ["Tudor", "M79030N-0001", "79030N", "same"],
  ["IWC", "3716-05", "IW371605", "same"],
  ["Jaeger-LeCoultre", "Q2548440", "2548440", "same"],
  ["Baume & Mercier", "M0A08809", "MOA8809", "same"],
  ["Baume & Mercier", "10342", "M0A10342", "same"],
  ["Panerai", "PAM01312", "1312", "same"],
  ["Panerai", "PAM00233.2", "PAM02332", "different"],
  ["Panerai", "PAM00233", "PAM00233.2", "same"],
  ["Patek Philippe", "5711/1A-010", "5711/1A-011", "base"],
  ["Patek Philippe", "5711/1A-010", "5711/1R-001", "different"],
  ["Audemars Piguet", "15500ST", "15500ST.OO.1220ST.01", "same"],
  ["Audemars Piguet", "15500ST.00.1220ST.01", "15500ST.OO.1220ST.01", "same"],
  ["Audemars Piguet", "15500ST.OO.1220ST.01", "15500ST.OO.1220ST.02", "base"],
  ["Audemars Piguet", "15500ST", "15500OR", "different"],
  ["TAG Heuer", "CAW211P", "CAW211P.FC6356", "same"],
  ["Seiko", "SKX007", "SKX007K2", "same"],
  ["Omega", "3570.50", "3570.50.00", "same"],
  ["Omega", "310.30.42.50.01.001", "310.30.42.50.01.002", "different"],
  ["Longines", "L2.628.4", "L2.628.4.51.6", "same"],
  ["Tissot", "T137.407.11.041.00", "T137.407.11.051.00", "base"],
  ["Oris", "733 7670 4351", "01 733 7670 4351-07 5 21 70FC", "same"],
  ["Breitling", "A13381111B1W1", "A13381111B1A1", "base"],
  ["Lorier", "N/A", "N/A", "different"],
  ["Rolex", "", "", "different"],
];

Deno.test("references compare by brand convention, in both directions", () => {
  for (const [brand, a, b, want] of cases) {
    eq(compareRefs(brand, a, b), want, `${brand} ${a} ~ ${b}:`);
    eq(compareRefs(brand, b, a), want, `${brand} ${b} ~ ${a}:`);
  }
});

Deno.test("alternates join old and new numbers, but never two real watches", () => {
  const alt = buildAlternates([
    { brand: "Breitling", raw: "A13381111B1W1 (aka: A1338111/BC32/109W)" },
    { brand: "IWC", raw: "IW3752-03 (aka: 3752-04)" },
    { brand: "IWC", raw: "IW3752-04" },
    { brand: "Tudor", raw: "79030B-0001 (aka: BB58)" },
  ]);
  eq(compareRefs("Breitling", "A1338111.BC32.109W", "A13381111B1W1", alt), "same");
  eq(compareRefs("IWC", "IW375203", "IW375204", alt), "different");
  eq(alt.size, 1);
});

Deno.test("nicknames and prefixed forms are searchable", () => {
  const r = standardizeRef("Rolex", "126710BLNR-0002 (aka: Batgirl)");
  eq(r.display, "126710BLNR-0002");
  eq(r.aliases.includes("batgirl"), true);
  eq(r.aliases.includes("m126710blnr0002"), true);
});

Deno.test("dial color ignores case metal and model names", () => {
  eq(guessDial("Lange 1 Timezone Pink Gold / Silver"), "silver");
  eq(guessDial("Lange 1 Soirée White Gold"), "unknown");
  eq(guessDial("Day-Date 36 Yellow Gold / Fluted / President"), "unknown");
  eq(guessDial("Black Bay Bronze"), "unknown");
  eq(guessDial("Datejust 41 Stainless Steel / Jubilee / Rhodium"), "grey");
  eq(guessDial("Pilot's Watch Stainless Steel / Burgundy"), "red");
  eq(guessDial("Datejust 31 White Gold / Diamond / MOP / President"), "other");
});

Deno.test("Casio color codes don't make a different watch, but model numbers do", () => {
  eq(compareRefs("Casio", "GA-100", "GA-100-1A1ER"), "same");
  eq(compareRefs("G-Shock", "GW-9400-1", "GW-9400-3"), "base");
  eq(compareRefs("Casio", "GA-100", "GA-110"), "different");
  eq(compareRefs("Casio", "F-91W", "F-105W"), "different");
});
