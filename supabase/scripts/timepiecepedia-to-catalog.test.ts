import {
  caseFrom,
  convertRows,
  dialFrom,
  isGenericFamily,
  parseCsv,
  primaryReference,
  sizeFrom,
  SourceRow,
} from "./timepiecepedia-to-catalog.ts";

function eq(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

const row = (over: Partial<SourceRow>): SourceRow => ({
  brand: "Rolex",
  family: "Submariner",
  reference: "124060-0001",
  name: "Submariner No-Date 41 / Stainless Steel / Black / Cerachrom",
  material: "Stainless Steel",
  diameter_mm: "41.00",
  year_produced: "2020",
  ...over,
});

Deno.test("parseCsv keeps quoted commas and doubled quotes", () => {
  const rows = parseCsv('brand,name\r\nA,"Oyster, ""Perpetual"""\r\n');
  eq(rows, [{ brand: "A", name: 'Oyster, "Perpetual"' }]);
});

Deno.test("primaryReference drops the aka list", () => {
  eq(primaryReference("124060-0001 (aka: M124060-0001)"), "124060-0001");
  eq(primaryReference("117.025 (aka: 117025)"), "117.025");
  eq(primaryReference("SBGA211"), "SBGA211");
});

Deno.test("dialFrom skips metal segments", () => {
  eq(
    dialFrom("Submariner No-Date 41 / Stainless Steel / Black / Cerachrom"),
    "black",
  );
  eq(dialFrom("Yellow Gold / Black"), "black");
  eq(dialFrom("Lange 1 Timezone Pink Gold / Silver"), "silver");
  eq(
    dialFrom("Spring Drive Stainless Steel / Snowflake / Bracelet"),
    "unknown",
  );
});

Deno.test("caseFrom maps known metals and leaves the rest unknown", () => {
  eq(caseFrom("Stainless Steel"), "steel");
  eq(caseFrom("Yellow Gold"), "yellow_gold");
  eq(caseFrom("Two-Tone"), "two_tone");
  eq(caseFrom("Mother of Pearl"), "unknown");
});

Deno.test("sizeFrom rejects values outside numeric(4,1)", () => {
  eq(sizeFrom("41.00"), 41);
  eq(sizeFrom(""), null);
  eq(sizeFrom("0"), null);
  eq(sizeFrom("1500"), null);
});

Deno.test("convertRows links curated models and generates models for unlisted brands and families", () => {
  const { models, rows, report } = convertRows([
    row({}),
    row({ brand: "Nobody Watches", family: "Nothing", reference: "NW-1" }),
    row({
      family: "Zzz Unlisted Family",
      name: "Zzz Unlisted Family 9",
      reference: "Z-9",
    }),
  ]);
  eq(rows.length, 3);
  eq(models.length, 2);
  eq(report.models_curated, 1);
  eq(report.models_generated, 2);
  eq(
    rows.find((r) => r.reference === "124060-0001")?.model_id,
    "rolex-submariner",
  );
  eq(
    rows.find((r) => r.reference === "NW-1")?.model_id,
    "nobody-watches-nothing",
  );
  eq(
    rows.find((r) => r.reference === "Z-9")?.model_id,
    "rolex-zzz-unlisted-family",
  );
});

Deno.test("convertRows keeps the richer duplicate", () => {
  const sparse = row({
    reference: "124060-0001 (aka: M124060-0001)",
    name: "Submariner",
    material: "",
    diameter_mm: "",
    year_produced: "",
  });
  const full = row({ reference: "124060-0001" });
  const { rows, report } = convertRows([sparse, full]);
  eq(rows.length, 1);
  eq(rows[0].size_mm, 41);
  eq(report.skipped.duplicate, 1);
});

Deno.test("convertRows never maps an unlisted family to a generic rank-0 model through the row name", () => {
  const { models, rows } = convertRows([
    row({
      family: "Zzz Unlisted Family",
      name: "Oyster Perpetual 36 Steel",
      reference: "Z-1",
    }),
  ]);
  eq(rows.length, 1);
  eq(rows[0].model_id, "rolex-zzz-unlisted-family");
  eq(models.length, 1);
});

Deno.test("isGenericFamily drops bucket names and keeps model names", () => {
  for (
    const f of [
      "Classic",
      "Pocket Watches",
      "Ladies Watches",
      "Three-hand Models",
      "39mm Midsize",
      "1950'S",
      "1966",
      "Special & Limited",
      "Pilot Watches",
    ]
  ) {
    eq(isGenericFamily(f), true);
  }
  for (
    const f of [
      "Lady Serenade",
      "Senator",
      "Submariner",
      "Pano",
      "DS-8",
      "Royal Oak",
    ]
  ) {
    eq(isGenericFamily(f), false);
  }
});

Deno.test("convertRows skips generic families and counts them", () => {
  const { rows, report } = convertRows([
    row({
      family: "Ladies Watches",
      name: "Ladies Watches 28",
      reference: "LW-1",
    }),
  ]);
  eq(rows.length, 0);
  eq(report.skipped.generic_family, 1);
});
