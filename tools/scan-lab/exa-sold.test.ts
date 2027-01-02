import { Allowance } from "./exa-lab.ts";
import {
  decodeSold,
  grailzeeSold,
  reviewSale,
  saleDate,
  soldContents,
  soldSearch,
} from "./exa-sold.ts";

const subject = {
  brand: "Longines",
  name: "HydroConquest",
  reference: "L3.780.4.56.6",
  case_material: "steel" as const,
  variant: "39 mm black dial automatic",
};
const url = "https://grailzee.com/collections/longines-hydroconquest";
const title =
  "2025 Longines HydroConquest 39MM Black Dial Steel Bracelet (L3.780.4.56.6)";
const sale = `${title} Sold for $1,500 on 12/26/26`;
const identity = `${title} Automatic movement, pre-owned.`;
const text = `${sale}\n${identity}`;
const record = {
  title,
  reference: subject.reference,
  outcome: "sold",
  price: 1500,
  currency: "USD",
  sale_date: "2026-12-26",
  date_evidence: "12/26/26",
  condition: "used",
  identity_match: "match",
  identity_evidence: identity,
  sale_evidence: sale,
  price_basis: "unknown",
  fee_evidence: "",
};
const eq = (a: unknown, b: unknown) => {
  if (JSON.stringify(a) !== JSON.stringify(b)) {
    throw new Error(`Expected ${JSON.stringify(b)}; got ${JSON.stringify(a)}`);
  }
};
const review = (patch: Record<string, unknown> = {}, pageText = text) =>
  reviewSale({ ...record, ...patch }, subject, url, pageText, "2027-01-01");
function replies(
  records: unknown[] = [record],
  source = "crawled",
  pageUrl = url,
  pageText = text,
) {
  const statuses = [{ id: url, status: "success", source }];
  return [
    {
      results: [{
        id: url,
        url: pageUrl,
        summary: JSON.stringify({ records }),
      }],
      statuses,
    },
    { results: [{ id: url, url: pageUrl, text: pageText }], statuses },
  ] as const;
}

Deno.test("sold comparable preserves source evidence and unknown fees without generating a valuation", () => {
  const result = review();
  eq(result.reason, "accepted");
  eq(result.comparable?.price, 1500);
  eq(result.comparable?.priceBasis, "unknown");
  eq(result.comparable?.settlementVerified, false);
  eq(result.comparable?.matchScope, "confirmed_reference");
  eq("estimate" in result, false);
  const [summary, raw] = replies();
  eq(
    decodeSold(
      summary,
      raw,
      [url],
      { ...subject, reference: undefined },
      "2027-01-01",
    ).comparables[0].matchScope,
    "model_and_traits",
  );
});
Deno.test("live bids, ended auctions and unsold results never become sold comps", () => {
  for (const outcome of ["bid_only", "ended_unknown", "active", "unknown"]) {
    eq(review({ outcome }).reason, "not_explicitly_sold");
  }
  for (
    const label of [
      "Bid to",
      "Not sold",
      "Unsold",
      "Reserve not met",
      "Sold out",
      "Winning Bid",
      "Auction ended",
    ]
  ) {
    const quote = `${title} ${label} $1,500 on 12/26/26`;
    eq(
      review({ sale_evidence: quote }, `${quote}\n${identity}`).reason,
      "ambiguous_outcome",
    );
  }
});
Deno.test("invented quotes, prices, dates and currency are rejected", () => {
  eq(
    review({ sale_evidence: `${sale} fabricated` }).reason,
    "sale_quote_unverified",
  );
  eq(review({ price: 1501 }).reason, "price_quote_unverified");
  eq(review({ price: 0 }).reason, "invalid_fields");
  eq(review({ sale_date: "2026-12-25" }).reason, "date_unverified");
  const partialDate = sale.replace("12/26/26", "11/02/26");
  eq(
    review({
      sale_date: "2026-01-02",
      date_evidence: "1/02/26",
      sale_evidence: partialDate,
    }, `${partialDate}\n${identity}`).reason,
    "date_unverified",
  );
  eq(review({ currency: "CAD" }).reason, "not_usd");
  const cad = sale.replace("$", "C$");
  eq(
    review({ sale_evidence: cad }, `${cad}\n${identity}`).reason,
    "price_quote_unverified",
  );
  eq(
    review({ identity_evidence: identity + " fictional" }).reason,
    "identity_quote_unverified",
  );
});
Deno.test("calendar bounds exclude impossible, future and stale sales", () => {
  eq(saleDate("02/29/26"), null);
  eq(saleDate("2026-13-01"), null);
  eq(saleDate("2/29/24"), "2024-02-29");
  for (
    const [date, quoted, reason] of [["2027-01-02", "1/02/27", "future_sale"], [
      "2025-12-31",
      "12/31/25",
      "stale_sale",
    ]]
  ) {
    const evidence = sale.replace("12/26/26", quoted);
    eq(
      review({
        sale_date: date,
        date_evidence: quoted,
        sale_evidence: evidence,
      }, `${evidence}\n${identity}`).reason,
      reason,
    );
  }
});
Deno.test("reference, family and trait conflicts cannot be rescued by sold status", () => {
  eq(review({ reference: "L3.780.4.96.6" }).reason, "reference_unverified");
  eq(
    reviewSale(
      record,
      { ...subject, reference: "L3.780.4.96.6" },
      url,
      text,
      "2027-01-01",
    ).reason,
    "reference_conflict",
  );
  eq(
    reviewSale(
      record,
      { ...subject, name: "Conquest" },
      url,
      text,
      "2027-01-01",
    ).reason,
    "identity_conflict",
  );
  eq(review({ identity_match: "unknown" }).reason, "variant_unproven");
  eq(review({ identity_match: "conflict" }).reason, "variant_conflict");
});
Deno.test("multiple sale records in one evidence block are rejected", () => {
  const mixed = `${sale}\nDifferent watch Sold for $2,000 on 12/26/26`;
  eq(
    review({ sale_evidence: mixed }, `${mixed}\n${identity}`).reason,
    "ambiguous_outcome",
  );
  const extraPrice = `${sale} Retail $2,000`;
  eq(
    review({ sale_evidence: extraPrice }, `${extraPrice}\n${identity}`).reason,
    "price_quote_unverified",
  );
});
Deno.test("fees stay unknown unless a record-specific quote supports their basis", () => {
  eq(
    review({ price_basis: "hammer", fee_evidence: "5% buyer fee" }).comparable
      ?.priceBasis,
    "unknown",
  );
  const fee = `${sale} (${subject.reference} hammer price)`;
  eq(
    review(
      { price_basis: "hammer", fee_evidence: fee, sale_evidence: fee },
      `${fee}\n${identity}`,
    ).comparable?.priceBasis,
    "hammer",
  );
});
Deno.test("cached, missing, foreign-domain and mismatched fetches fail closed", () => {
  for (const source of ["cached", "unknown"]) {
    const [s, t] = replies([record], source);
    eq(decodeSold(s, t, [url], subject, "2027-01-01").comparables.length, 0);
  }
  const [s, t] = replies();
  // A summary can reuse the freshly fetched text; a cached text fetch cannot establish freshness.
  eq(
    decodeSold(replies([record], "cached")[0], t, [url], subject, "2027-01-01")
      .comparables.length,
    1,
  );
  for (
    const bad of [
      { ...t, statuses: [] },
      { ...t, results: [] },
      replies([record], "crawled", "https://grailzee.com.evil.example/lot")[1],
      replies([record], "crawled", "https://grailzee.com/products/other")[1],
    ]
  ) {
    eq(decodeSold(s, bad, [url], subject, "2027-01-01").comparables.length, 0);
  }
});
Deno.test("malformed page extraction does not discard neighboring records and duplicates are conservative", () => {
  const [s, t] = replies([{}, record, record]);
  const result = decodeSold(s, t, [url], subject, "2027-01-01");
  eq(result.comparables.length, 1);
  eq(result.pages[0].reviews.map((r) => r.reason), [
    "not_explicitly_sold",
    "accepted",
    "possible_duplicate",
  ]);
  eq(
    decodeSold(
      { ...s, results: [{ id: url, url, summary: "bad json" }] },
      t,
      [url],
      subject,
      "2027-01-01",
    ).pages[0].reason,
    "invalid_summary",
  );
});
Deno.test("Grailzee search excludes private scan metadata and guessed references", () => {
  const request = soldSearch({
    ...subject,
    guesses: ["PRIVATE_GUESS"],
    price_group_id: "PRIVATE_ID",
  });
  eq(JSON.stringify(request).includes("PRIVATE"), false);
  eq(request.includeDomains, ["grailzee.com"]);
  eq(soldContents(subject, [url]).maxAgeHours, 0);
});
Deno.test("live pipeline corroborates summaries with a separate text request and never logs keys", async () => {
  const [summary, raw] = replies();
  const bodies: Record<string, unknown>[] = [];
  const fetchFn: typeof fetch = async (_input, init) => {
    const body = JSON.parse(String(init?.body));
    bodies.push(body);
    return Response.json({
      ...(bodies.length === 1
        ? {
          results: [{ url }, { url: url + "/?utm_source=test" }, {
            url: "https://ebay.com/lot",
          }],
        }
        : body.summary
        ? summary
        : raw),
      costDollars: { total: .01 },
    });
  };
  const result = await grailzeeSold(
    subject,
    "SECRET_KEY",
    new Allowance(1),
    fetchFn,
    "2027-01-01",
  );
  eq(result.error, null);
  eq(result.comparables.length, 1);
  eq(result.costUsd, .03);
  eq(bodies.length, 3);
  eq(bodies[1].urls, [url]);
  eq(bodies[1].text, true);
  eq("summary" in bodies[1], false);
  eq("text" in bodies[2], false);
  eq(JSON.stringify(result).includes("SECRET_KEY"), false);
});
Deno.test("failed verification preserves partial evidence and unknown costs stop before further calls", async () => {
  let count = 0;
  const [, raw] = replies();
  const result = await grailzeeSold(
    subject,
    "SECRET_KEY",
    new Allowance(1),
    async () => {
      count++;
      if (count === 3) return new Response("SECRET_KEY", { status: 503 });
      return Response.json({
        ...(count === 1 ? { results: [{ url }] } : raw),
        costDollars: { total: .01 },
      });
    },
  );
  eq(!!result.error, true);
  eq(result.comparables.length, 0);
  eq(!!result.partialResponses?.textReply, true);
  eq(result.requests[2].status, 503);
  eq(JSON.stringify(result).includes("SECRET_KEY"), false);
  count = 0;
  const unknown = await grailzeeSold(
    subject,
    "key",
    new Allowance(1),
    async () => {
      count++;
      return Response.json({ results: [{ url }] });
    },
  );
  eq(count, 1);
  eq(unknown.costUsd, null);
  eq(!!unknown.error, true);
});
