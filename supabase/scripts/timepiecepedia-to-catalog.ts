// Turns the Timepiecepedia reference CSV into rows for import-catalog.ts.
// Keeps only brands and families that map to a model on our list. Writes no database.
//
//   deno run --allow-read --allow-write supabase/scripts/timepiecepedia-to-catalog.ts \
//     --csv references.csv --out catalog.json --report report.txt
//
// Source: https://github.com/timepiecepedia/timepiecepedia-data (CC0 1.0). Keep the output
// outside the repo. The dataset is not shipped in this change.
import { MODELS, plain, sameBrand } from "../functions/_shared/scan/models.ts";
import { nameModel } from "../functions/_shared/scan/match.ts";
import type { CanonicalModel } from "../functions/_shared/scan/types.ts";

export interface SourceRow {
  brand: string;
  family: string;
  reference: string;
  name: string;
  material: string;
  diameter_mm: string;
  year_produced: string;
}

export interface CatalogRow {
  brand: string;
  model: string;
  reference: string;
  dial_color: string;
  case_material: string;
  size_mm: number | null;
  years: string;
  model_id: string;
}

export interface Report {
  source_rows: number;
  kept: number;
  brands_kept: number;
  skipped: {
    brand_not_listed: number;
    family_not_listed: number;
    no_reference: number;
    duplicate: number;
  };
  kept_by_model: Record<string, number>;
  unmatched_families: Record<string, number>;
}

/** RFC 4180 subset: quoted fields, doubled quotes, CRLF or LF. */
export function parseCsv(text: string): Record<string, string>[] {
  const rows: string[][] = [];
  let row: string[] = [];
  let field = "";
  let quoted = false;
  const src = text.replace(/^\uFEFF/, "");
  for (let i = 0; i < src.length; i++) {
    const c = src[i];
    if (quoted) {
      if (c === '"' && src[i + 1] === '"') {
        field += '"';
        i++;
      } else if (c === '"') quoted = false;
      else field += c;
    } else if (c === '"') {
      quoted = true;
    } else if (c === ",") {
      row.push(field);
      field = "";
    } else if (c === "\n" || c === "\r") {
      if (c === "\r" && src[i + 1] === "\n") i++;
      row.push(field);
      rows.push(row);
      row = [];
      field = "";
    } else {
      field += c;
    }
  }
  if (field || row.length) {
    row.push(field);
    rows.push(row);
  }
  const [header, ...body] = rows.filter((r) => r.length > 1 || r[0] !== "");
  return body.map((r) =>
    Object.fromEntries(header.map((h, i) => [h.trim(), (r[i] ?? "").trim()]))
  );
}

/** "124060-0001 (aka: M124060-0001)" becomes "124060-0001". Aliases are left out: the matcher already reads the M prefix. */
export function primaryReference(raw: string): string {
  return raw.replace(/\s*\(aka:[^)]*\)\s*$/i, "").trim();
}

const METAL = /\b(steel|gold|platinum|titanium|bronze|ceramic|carbon|resin)\b/i;
const DIALS: Record<string, string> = {
  black: "black",
  white: "white",
  silver: "silver",
  grey: "grey",
  gray: "grey",
  blue: "blue",
  green: "green",
  cream: "cream",
  champagne: "champagne",
  gold: "gold",
  brown: "brown",
  red: "red",
  orange: "orange",
  yellow: "yellow",
  pink: "pink",
  purple: "purple",
  turquoise: "turquoise",
};

/** The first name segment that opens with a dial color and no metal, such as "Black" in "Stainless Steel / Black". */
export function dialFrom(name: string): string {
  for (const segment of name.split(" / ")) {
    if (METAL.test(segment)) continue;
    const word =
      segment.trim().toLowerCase().split(/\s+/)[0]?.replace(/[^a-z]/g, "") ??
        "";
    const dial = DIALS[word];
    if (dial) return dial;
  }
  return "unknown";
}

/** Case metal from the material column. Anything unclear, such as Mother of Pearl or Silver, stays unknown. */
export function caseFrom(material: string): string {
  const m = plain(material);
  if (/two.?tone|steel and gold|steel & gold/.test(m)) return "two_tone";
  if (/white gold/.test(m)) return "white_gold";
  if (/yellow gold/.test(m)) return "yellow_gold";
  if (/rose gold|red gold|pink gold/.test(m)) return "rose_gold";
  if (/stainless|steel/.test(m)) return "steel";
  if (/titanium/.test(m)) return "titanium";
  if (/platinum/.test(m)) return "platinum";
  if (/ceramic/.test(m)) return "ceramic";
  if (/bronze/.test(m)) return "bronze";
  if (/carbon/.test(m)) return "carbon";
  if (/resin/.test(m)) return "resin";
  return "unknown";
}

export function sizeFrom(raw: string): number | null {
  const n = Number.parseFloat(raw);
  return Number.isFinite(n) && n > 0 && n < 1000
    ? Math.round(n * 10) / 10
    : null;
}

/** Same slug as import-catalog.ts, so the two agree on row ids. */
const slug = (s: string) =>
  s.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");

const filledCount = (r: CatalogRow) =>
  [
    r.dial_color !== "unknown",
    r.case_material !== "unknown",
    r.size_mm !== null,
    r.years !== "",
  ].filter(Boolean).length;

export function convertRows(
  sources: readonly SourceRow[],
  models: readonly CanonicalModel[] = MODELS,
): { rows: CatalogRow[]; report: Report } {
  const skipped = {
    brand_not_listed: 0,
    family_not_listed: 0,
    no_reference: 0,
    duplicate: 0,
  };
  const unmatched: Record<string, number> = {};
  const brandOf = new Map<string, string | undefined>();
  const picked = new Map<string, CatalogRow>();

  for (const s of sources) {
    const reference = primaryReference(s.reference);
    if (!reference) {
      skipped.no_reference++;
      continue;
    }

    if (!brandOf.has(s.brand)) {
      brandOf.set(
        s.brand,
        models.find((m) => sameBrand(m.brand, s.brand))?.brand,
      );
    }
    const brand = brandOf.get(s.brand);
    if (!brand) {
      skipped.brand_not_listed++;
      continue;
    }

    // The family names the model. The row name is a fallback, and only names a real model, not a rank-0 generic.
    const fromName = nameModel(brand, s.name, models);
    const model = nameModel(brand, s.family, models) ??
      (fromName && fromName.rank > 0 ? fromName : undefined);
    if (!model) {
      skipped.family_not_listed++;
      const key = `${brand} | ${s.family}`;
      unmatched[key] = (unmatched[key] ?? 0) + 1;
      continue;
    }

    const row: CatalogRow = {
      brand,
      model: model.name,
      reference,
      dial_color: dialFrom(s.name),
      case_material: caseFrom(s.material),
      size_mm: sizeFrom(s.diameter_mm),
      years: s.year_produced,
      model_id: model.id,
    };
    const key = slug(`${brand}-${reference}`);
    const prev = picked.get(key);
    if (prev) {
      skipped.duplicate++;
      if (filledCount(row) > filledCount(prev)) picked.set(key, row);
      continue;
    }
    picked.set(key, row);
  }

  const rows = [...picked.values()].sort((a, b) =>
    a.model_id.localeCompare(b.model_id) ||
    a.reference.localeCompare(b.reference)
  );
  const keptByModel: Record<string, number> = {};
  for (const r of rows) {
    keptByModel[r.model_id] = (keptByModel[r.model_id] ?? 0) + 1;
  }

  return {
    rows,
    report: {
      source_rows: sources.length,
      kept: rows.length,
      brands_kept: new Set(rows.map((r) => r.brand)).size,
      skipped,
      kept_by_model: keptByModel,
      unmatched_families: Object.fromEntries(
        Object.entries(unmatched).sort((a, b) => b[1] - a[1]).slice(0, 200),
      ),
    },
  };
}

export function formatReport(r: Report): string {
  const lines = [
    `source rows: ${r.source_rows}`,
    `kept: ${r.kept} across ${r.brands_kept} brands and ${
      Object.keys(r.kept_by_model).length
    } models`,
    `skipped: brand not listed ${r.skipped.brand_not_listed}, family not listed ${r.skipped.family_not_listed}, no reference ${r.skipped.no_reference}, duplicate ${r.skipped.duplicate}`,
    "",
    "top unmatched families (brand | family: rows):",
    ...Object.entries(r.unmatched_families).slice(0, 40).map(([k, v]) =>
      `  ${k}: ${v}`
    ),
  ];
  return lines.join("\n");
}

async function main() {
  const args = Deno.args;
  const flag = (name: string) => {
    const i = args.indexOf(name);
    return i >= 0 ? args[i + 1] : undefined;
  };
  const csv = flag("--csv");
  const out = flag("--out");
  if (!csv || !out) {
    throw new Error("Pass --csv <references.csv> and --out <catalog.json>.");
  }

  const sources = parseCsv(
    await Deno.readTextFile(csv),
  ) as unknown as SourceRow[];
  const { rows, report } = convertRows(sources);
  await Deno.writeTextFile(out, `${JSON.stringify(rows, null, 2)}\n`);

  const text = formatReport(report);
  const reportPath = flag("--report");
  if (reportPath) await Deno.writeTextFile(reportPath, `${text}\n`);
  console.log(text);
}

if (import.meta.main) await main();
