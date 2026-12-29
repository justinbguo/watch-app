import { type BezelColor, type CaseMaterial, DIAL_COLORS } from "../../supabase/functions/_shared/scan/types.ts";

export const DIALS = DIAL_COLORS;

export interface Variant {
  id: string;
  brand: string;
  model: string;
  reference: string;
  dial: string;
  bezel: string;
  bracelet: string;
  image: string;
}

// Dial, bezel and bracelet describe the bundled picture, read by eye.
const rows: [string, string, string, string, string, string, string][] = [
  ["rolex-submariner-124060", "Rolex", "Submariner", "124060", "black", "black", "steel bracelet"],
  ["omega-speedmaster-professional", "Omega", "Speedmaster Professional", "310.30.42.50.01.001", "black", "black tachymeter", "steel bracelet"],
  ["tudor-black-bay-58", "Tudor", "Black Bay 58", "M79030N-0001", "black", "black, gilt markings", "steel bracelet"],
  ["cartier-santos-medium", "Cartier", "Santos Medium", "WSSA0029", "silver", "steel, screws", "steel bracelet"],
  ["seiko-skx007", "Seiko", "SKX007", "SKX007K2", "black", "black", "steel jubilee"],
  ["grand-seiko-snowflake", "Grand Seiko", "Snowflake", "SBGA211", "white", "plain metal", "titanium bracelet"],
  ["ap-royal-oak-15500", "Audemars Piguet", "Royal Oak 15500ST", "15500ST.OO.1220ST.01", "blue", "steel octagon", "steel bracelet"],
  ["breitling-navitimer", "Breitling", "Navitimer B01 Chronograph", "AB0137211C1A1", "blue", "slide rule", "steel bracelet"],
  ["casio-gshock-oak", "Casio", "G-Shock GA-2100", "GA-2100-1A1", "black", "black octagon", "black resin"],
  ["iwc-portugieser", "IWC", "Portugieser Chronograph", "IW371605", "white", "plain steel", "blue leather"],
  ["jlc-reverso", "Jaeger-LeCoultre", "Reverso Classic", "Q2548440", "silver", "rectangular steel", "black leather"],
  ["panerai-luminor", "Panerai", "Luminor Marina", "PAM01312", "black", "plain steel", "black leather"],
  ["patek-nautilus-5711", "Patek Philippe", "Nautilus 5711/1A", "5711/1A-010", "blue", "steel, rounded octagon", "steel bracelet"],
  ["tag-heuer-monaco", "TAG Heuer", "Monaco Calibre 11", "CAW211P.FC6356", "blue", "square steel", "black perforated leather"],
  ["rolex-datejust-126334", "Rolex", "Datejust", "126334", "blue", "fluted", "steel jubilee"],
  ["rolex-daytona-126500ln", "Rolex", "Daytona", "126500LN", "white", "black tachymeter", "steel bracelet"],
  ["rolex-gmt-master-ii-126710blnr", "Rolex", "GMT-Master II", "126710BLNR", "black", "blue and black", "steel jubilee"],
  ["omega-seamaster-300m", "Omega", "Seamaster Diver 300M", "210.30.42.20.01.001", "black", "black", "steel bracelet"],
  ["omega-constellation-39", "Omega", "Constellation", "131.10.39.20.02.001", "silver", "steel, Roman numerals", "steel bracelet"],
  ["tudor-pelagos-25600tn", "Tudor", "Pelagos", "25600TN", "black", "black", "titanium bracelet"],
  ["patek-aquanaut-5167a", "Patek Philippe", "Aquanaut", "5167A-001", "black", "steel, rounded octagon", "black rubber"],
  ["patek-calatrava-5227g", "Patek Philippe", "Calatrava", "5227G-001", "cream", "plain white gold", "black leather"],
  ["ap-royal-oak-offshore", "Audemars Piguet", "Royal Oak Offshore", "26470ST.OO.A027CA.01", "blue", "steel octagon", "blue rubber"],
  ["cartier-tank-must", "Cartier", "Tank Must", "WSTA0041", "silver", "rectangular steel", "black leather"],
  ["seiko-5-sports-srpd55", "Seiko", "5 Sports", "SRPD55K1", "black", "black", "steel bracelet"],
  ["grand-seiko-heritage-sbgh273", "Grand Seiko", "Heritage", "SBGH273", "blue", "plain steel", "steel bracelet"],
  ["breitling-superocean", "Breitling", "Superocean", "A17376211B1A1", "black", "black", "steel bracelet"],
  ["tag-heuer-carrera", "TAG Heuer", "Carrera", "CBS2210.FC6534", "black", "plain steel", "black perforated leather"],
];

/** The case in each bundled picture. The rest are steel. */
const NOT_STEEL: Record<string, CaseMaterial> = {
  "grand-seiko-snowflake": "titanium",
  "tudor-pelagos-25600tn": "titanium",
  "patek-calatrava-5227g": "white_gold",
  "casio-gshock-oak": "resin",
};
export const seedMetal = (id: string): CaseMaterial => NOT_STEEL[id] ?? "steel";

/** The bezel in each bundled picture, as the scan names it. The rest are bare metal. */
const NOT_SILVER: Record<string, BezelColor> = {
  "rolex-submariner-124060": "black",
  "rolex-daytona-126500ln": "black",
  "rolex-gmt-master-ii-126710blnr": "blue", // Blue and black.
  "omega-speedmaster-professional": "black",
  "omega-seamaster-300m": "black",
  "tudor-black-bay-58": "black",
  "tudor-pelagos-25600tn": "black",
  "seiko-skx007": "black",
  "seiko-5-sports-srpd55": "black",
  "breitling-superocean": "black",
  "casio-gshock-oak": "black",
};
export const seedBezelColor = (id: string): BezelColor => NOT_SILVER[id] ?? "silver";

const assets = new URL(
  "../../apps/ios/WatchApp/Resources/Assets.xcassets/",
  import.meta.url,
).pathname;

export const SEED: Variant[] = rows.map(
  ([id, brand, model, reference, dial, bezel, bracelet]) => ({
    id, brand, model, reference, dial, bezel, bracelet,
    image: `${assets}watch-${id}.imageset/watch-${id}.png`,
  }),
);
