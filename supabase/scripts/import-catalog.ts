// Idempotent catalog importer keyed by brand + reference.
// Reads a local JSON array. Never stores image URLs. Never talks to a hosted database
// unless SUPABASE_URL is a local http URL.
//
//   deno run --allow-read --allow-env --allow-net=127.0.0.1,localhost \
//     supabase/scripts/import-catalog.ts --file path.json --dry-run
//
// Each row: { "brand", "model", "reference", "dial_color?", "case_material?", "size_mm?", "years?" }

interface Row {
  brand: string;
  model: string;
  reference: string;
  dial_color?: string;
  case_material?: string;
  size_mm?: number | null;
  years?: string;
  /** Set by timepiecepedia-to-catalog.ts. Only sent when present, so a plain import never clears a link. */
  model_id?: string;
}

interface ModelRow {
  id: string;
  brand: string;
  name: string;
  aliases?: string[];
  rank?: number;
}

const args = Deno.args;
const flag = (name: string) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};
const file = flag("--file");
const modelsFile = flag("--models");
const dry = args.includes("--dry-run") || !args.includes("--write");
if (!file || file.startsWith("--")) {
  throw new Error("Pass --file <local json>. Default is --dry-run. Pass --write to apply on local Supabase.");
}

const url = dry ? "" : (Deno.env.get("SUPABASE_URL") ?? "");
if (!dry && !url.startsWith("http://")) {
  throw new Error("Refusing to write: SUPABASE_URL must be a local http URL.");
}

const rows = JSON.parse(await Deno.readTextFile(file)) as Row[];
const key = (brand: string, reference: string) =>
  `${brand.trim().toLowerCase()}|${reference.trim().toLowerCase()}`;

const seen = new Set<string>();
const clean: Row[] = [];
for (const row of rows) {
  if (!row.brand?.trim() || !row.reference?.trim() || !row.model?.trim()) continue;
  if ("image" in row || "image_url" in row || "photo" in row) {
    throw new Error("Importer refuses image fields. Catalog rows are names and references only.");
  }
  const k = key(row.brand, row.reference);
  if (seen.has(k)) continue;
  seen.add(k);
  clean.push(row);
}

console.log(`${clean.length} unique brand+reference rows from ${rows.length} input rows`);
if (dry) {
  console.log("dry-run: no database write");
  Deno.exit(0);
}

const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
if (!service) throw new Error("SUPABASE_SERVICE_ROLE_KEY is required for --write");

if (modelsFile) {
  const models = JSON.parse(await Deno.readTextFile(modelsFile)) as ModelRow[];
  let modelsWritten = 0;
  for (const m of models) {
    const res = await fetch(`${url}/rest/v1/watch_models?on_conflict=id`, {
      method: "POST",
      headers: {
        apikey: service,
        authorization: `Bearer ${service}`,
        "content-type": "application/json",
        prefer: "resolution=merge-duplicates,return=minimal",
      },
      body: JSON.stringify({
        id: m.id,
        brand: m.brand.trim(),
        name: m.name.trim(),
        aliases: m.aliases ?? [],
        rank: m.rank ?? 1,
      }),
    });
    if (!res.ok) throw new Error(`model upsert failed for ${m.id}: ${res.status} ${await res.text()}`);
    modelsWritten++;
  }
  console.log(`wrote ${modelsWritten} models`);
}

let written = 0;
for (const row of clean) {
  const id = `${row.brand}-${row.reference}`.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  const body = {
    id,
    brand: row.brand.trim(),
    model: row.model.trim(),
    reference_number: row.reference.trim(),
    dial_color: row.dial_color ?? "unknown",
    case_material: row.case_material ?? "unknown",
    size_mm: row.size_mm ?? null,
    years: row.years ?? "",
    ...(row.model_id ? { model_id: row.model_id } : {}),
  };
  const res = await fetch(`${url}/rest/v1/watch_references?on_conflict=id`, {
    method: "POST",
    headers: {
      apikey: service,
      authorization: `Bearer ${service}`,
      "content-type": "application/json",
      prefer: "resolution=merge-duplicates,return=minimal",
    },
    body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error(`upsert failed for ${id}: ${res.status} ${await res.text()}`);
  written++;
}
console.log(`wrote ${written} rows`);
