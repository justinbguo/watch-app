import {
  caseFrom,
  convertRows,
  dialFrom,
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

Deno.test("convertRows links a listed family to its model and drops unlisted brands and families", () => {
  const { rows, report } = convertRows([
    row({}),
    row({ brand: "Nobody Watches", family: "Nothing" }),
    row({ family: "Zzz Unlisted Family", name: "Zzz Unlisted Family 9" }),
  ]);
  eq(rows.length, 1);
  eq(rows[0].model_id, "rolex-submariner");
  eq(rows[0].reference, "124060-0001");
  eq(rows[0].dial_color, "black");
  eq(rows[0].case_material, "steel");
  eq(rows[0].size_mm, 41);
  eq(report.skipped.brand_not_listed, 1);
  eq(report.skipped.family_not_listed, 1);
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

Deno.test("convertRows never maps a generic rank-0 name to a model through the row name", () => {
  const { rows } = convertRows([
    row({
      family: "Zzz Unlisted Family",
      name: "Oyster Perpetual 36 Steel",
      reference: "Z-1",
    }),
  ]);
  eq(rows.length, 0);
});
