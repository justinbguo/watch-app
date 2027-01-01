// Turns the Timepiecepedia reference CSV into rows for import-catalog.ts.
// Links to existing models in _shared/scan/models.ts first, and generates new watch_models
// rows for any unlisted brand or family so every unique reference gets full coverage.
// Writes no database.
//
//   deno run --allow-read --allow-write supabase/scripts/timepiecepedia-to-catalog.ts \
//     --csv references.csv --out catalog.json --models models.json --report report.txt
//
// Source: https://github.com/timepiecepedia/timepiecepedia-data (CC0 1.0). Keep the output
// outside the repo. The dataset is not shipped in this change.
import {
  MODELS,
  plain,
  sameBrand,
  wordsOf,
} from "../functions/_shared/scan/models.ts";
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

export interface ModelRow {
  id: string;
  brand: string;
  name: string;
  aliases: string[];
  rank: 0 | 1 | 2;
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
  models_curated: number;
  models_generated: number;
  skipped: {
    no_reference: number;
    no_brand_or_family: number;
    generic_family: number;
    duplicate: number;
  };
  kept_by_model: Record<string, number>;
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
    const word = segment.trim().toLowerCase().split(/\s+/)[0]?.replace(
      /[^a-z]/g,
      "",
    ) ?? "";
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

/**
 * Words that describe a kind of watch, a case shape, a size, or a bucket, not a model.
 * A family made only of these would become a watch_models row that can steal scans.
 */
const GENERIC_FAMILY_WORDS = new Set([
  "all",
  "automatic",
  "bucket",
  "cabriolet",
  "cars",
  "chronograph",
  "chronographs",
  "chronometer",
  "class",
  "classic",
  "classics",
  "clocks",
  "collection",
  "collections",
  "contemporary",
  "dial",
  "dive",
  "diver",
  "divers",
  "diving",
  "dress",
  "editions",
  "edition",
  "field",
  "gents",
  "heritage",
  "horological",
  "instrument",
  "instruments",
  "ladies",
  "lady",
  "legacy",
  "limited",
  "machine",
  "machines",
  "manual",
  "marine",
  "men",
  "mens",
  "midsize",
  "mini",
  "model",
  "models",
  "military",
  "mecha",
  "museum",
  "navy",
  "oval",
  "outdoor",
  "pilot",
  "pilots",
  "pocket",
  "quartz",
  "racing",
  "rectangular",
  "skeleton",
  "single",
  "smartwatch",
  "special",
  "sport",
  "sporting",
  "sports",
  "series",
  "tonneau",
  "three",
  "hand",
  "hands",
  "timepiece",
  "timepieces",
  "vintage",
  "watch",
  "watches",
  "women",
  "womens",
  "wound",
  "aviation",
  "academy",
  "squad",
  "range",
  "line",
  "and",
  "of",
  "the",
  "for",
  "order",
  "connected",
  "miscellaneous",
]);

/** A family that names a kind of watch, a size, or a year, and no model. */
export function isGenericFamily(family: string): boolean {
  const words = wordsOf(family);
  if (words.length === 0) return true;
  return words.every((w) =>
    GENERIC_FAMILY_WORDS.has(w) || /^\d+(\.\d+)?s?$/.test(w) ||
    /^\d+(\.\d+)?mm$/.test(w)
  );
}

/** Same slug as import-catalog.ts, so the two agree on row ids. */
const slug = (s: string) =>
  plain(s).replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");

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
): { models: ModelRow[]; rows: CatalogRow[]; report: Report } {
  const skipped = {
    no_reference: 0,
    no_brand_or_family: 0,
    generic_family: 0,
    duplicate: 0,
  };
  const brandOf = new Map<string, string>();
  const curatedIds = new Set(models.map((m) => m.id));
  const generatedModels = new Map<string, ModelRow>();
  const usedCuratedIds = new Set<string>();
  const picked = new Map<string, CatalogRow>();

  for (const s of sources) {
    const reference = primaryReference(s.reference);
    if (!reference) {
      skipped.no_reference++;
      continue;
    }

    const rawBrand = s.brand.trim();
    const rawFamily = s.family.trim();
    if (!rawBrand || !rawFamily) {
      skipped.no_brand_or_family++;
      continue;
    }

    if (!brandOf.has(rawBrand)) {
      const canonical = models.find((m) => sameBrand(m.brand, rawBrand))?.brand;
      brandOf.set(rawBrand, canonical ?? rawBrand);
    }
    const brand = brandOf.get(rawBrand)!;

    // Curated models win when they match. Otherwise generate a model row for (brand, family).
    const fromName = nameModel(brand, s.name, models);
    const curated = nameModel(brand, rawFamily, models) ??
      (fromName && fromName.rank > 0 ? fromName : undefined);

    let modelId: string;
    let modelName: string;
    if (curated) {
      modelId = curated.id;
      modelName = curated.name;
      usedCuratedIds.add(curated.id);
    } else if (isGenericFamily(rawFamily)) {
      skipped.generic_family++;
      continue;
    } else {
      const baseId = slug(`${brand}-${rawFamily}`);
      modelId = curatedIds.has(baseId) ? `${baseId}-tp` : baseId;
      modelName = rawFamily;
      if (!generatedModels.has(modelId)) {
        generatedModels.set(modelId, {
          id: modelId,
          brand,
          name: modelName,
          aliases: [],
          rank: 1,
        });
      }
    }

    const row: CatalogRow = {
      brand,
      model: modelName,
      reference,
      dial_color: dialFrom(s.name),
      case_material: caseFrom(s.material),
      size_mm: sizeFrom(s.diameter_mm),
      years: s.year_produced,
      model_id: modelId,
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
  const newModels = [...generatedModels.values()].sort((a, b) =>
    a.id.localeCompare(b.id)
  );
  const keptByModel: Record<string, number> = {};
  for (const r of rows) {
    keptByModel[r.model_id] = (keptByModel[r.model_id] ?? 0) + 1;
  }

  return {
    models: newModels,
    rows,
    report: {
      source_rows: sources.length,
      kept: rows.length,
      brands_kept: new Set(rows.map((r) => r.brand)).size,
      models_curated: usedCuratedIds.size,
      models_generated: newModels.length,
      skipped,
      kept_by_model: keptByModel,
    },
  };
}

export function formatReport(r: Report): string {
  const lines = [
    `source rows: ${r.source_rows}`,
    `kept: ${r.kept} across ${r.brands_kept} brands (${r.models_curated} curated models, ${r.models_generated} generated models)`,
    `skipped: no reference ${r.skipped.no_reference}, no brand or family ${r.skipped.no_brand_or_family}, generic family ${r.skipped.generic_family}, duplicate ${r.skipped.duplicate}`,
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
  const { models, rows, report } = convertRows(sources);
  await Deno.writeTextFile(out, `${JSON.stringify(rows, null, 2)}\n`);

  const modelsPath = flag("--models");
  if (modelsPath) {
    await Deno.writeTextFile(
      modelsPath,
      `${JSON.stringify(models, null, 2)}\n`,
    );
  }

  const text = formatReport(report);
  const reportPath = flag("--report");
  if (reportPath) await Deno.writeTextFile(reportPath, `${text}\n`);
  console.log(text);
}

if (import.meta.main) await main();
