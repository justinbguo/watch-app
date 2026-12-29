// The AI only collects listings. price.ts checks them and works out the price.
import { type Ask, searchWeb } from "./openai.ts";
import { type Listing, type Price, priceFrom, siteOf } from "./price.ts";
import { AiError } from "../../supabase/functions/_shared/scan/read.ts";

const text = { type: "string" };
const schema = {
  type: "object", additionalProperties: false, required: ["listings"],
  properties: {
    listings: {
      type: "array",
      items: {
        type: "object", additionalProperties: false,
        required: ["url", "reference", "price", "currency", "condition"],
        properties: {
          url: text, reference: text, price: { type: "number" }, currency: text,
          condition: { type: "string", enum: ["new", "used", "unknown"] },
        },
      },
    },
  },
};

export async function findPrice(
  ask: Ask, w: { brand: string; model: string; reference: string; metal: string },
  isOther?: (reference: string) => boolean,
): Promise<Price> {
  const found: Listing[] = [], sources: string[] = [];
  const price = () => priceFrom(w.brand, w.reference, found, sources, isOther);
  const metal = w.metal === "unknown" || w.metal === "other" ? "" : ` with a ${w.metal.replaceAll("_", " ")} case`;
  let usd = 0, result = price();
  for (let search = 0; search < 2 && !(result.typical && result.basis === "used"); search++) {
    const used = [...new Set(result.listings.map((l) => siteOf(l.url)))];
    const r = await searchWeb(ask, `Search the web for complete watches for sale now, priced in US dollars: ${w.brand} ${w.model}${w.reference ? `, reference ${w.reference}` : metal}.
Look for pre-owned watches first, then new ones.
Return up to 10 listings from as many different sellers as you can, at most 2 from each site. Copy the price, the reference and the page URL exactly as the page shows them.
Leave out any listing whose price or reference you did not see on the page. Leave out parts, straps, estimates, retail list prices and price guides.
Do not use ${["eBay", "WatchCharts", "Reddit", ...used].join(", ")}. Return an empty list rather than guess.`, schema);
    try {
      found.push(...(JSON.parse(r.text) as { listings: Listing[] }).listings);
    } catch {
      throw new AiError("bad_reply", "The price search gave no answer that can be read.");
    }
    sources.push(...r.sources);
    usd += r.usd;
    result = price();
  }
  return { ...result, at: new Date().toISOString(), usd };
}
