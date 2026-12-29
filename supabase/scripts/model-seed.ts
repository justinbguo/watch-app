// Writes the watch_models rows from _shared/scan/models.ts, so the list has one source.
//
//   deno run --allow-read --allow-write supabase/scripts/model-seed.ts --write <migration.sql>
//   deno run --allow-read supabase/scripts/model-seed.ts --check <migration.sql>
//
// Once a migration is applied anywhere, do not rewrite it. Put the two marker lines in a
// new migration and point --write at that file.
import { MODELS } from "../functions/_shared/scan/models.ts";

const BEGIN = "-- BEGIN GENERATED watch_models";
const END = "-- END GENERATED watch_models";

const quote = (s: string) => `'${s.replaceAll("'", "''")}'`;
const rows = MODELS.map((m) => {
  const aliases = m.aliases.length ? `array[${m.aliases.map(quote).join(", ")}]` : "'{}'";
  return `  (${quote(m.id)}, ${quote(m.brand)}, ${quote(m.name)}, ${aliases}, ${m.rank})`;
});
const block = `${BEGIN}
-- From supabase/functions/_shared/scan/models.ts by supabase/scripts/model-seed.ts.
insert into public.watch_models (id, brand, name, aliases, rank)
values
${rows.join(",\n")}
on conflict (id) do update
  set brand = excluded.brand,
      name = excluded.name,
      aliases = excluded.aliases,
      rank = excluded.rank;
${END}`;

const [mode, file] = Deno.args;
if ((mode !== "--write" && mode !== "--check") || !file) {
  console.error("usage: model-seed.ts --write|--check <migration.sql>");
  Deno.exit(2);
}
const sql = Deno.readTextFileSync(file);
const start = sql.indexOf(BEGIN);
const end = sql.indexOf(END);
if (start < 0 || end < start) {
  console.error(`${file} has no "${BEGIN}" and "${END}" lines.`);
  Deno.exit(2);
}
const next = sql.slice(0, start) + block + sql.slice(end + END.length);
if (mode === "--write") {
  Deno.writeTextFileSync(file, next);
  console.log(`${file}: ${MODELS.length} models`);
} else if (next !== sql) {
  console.error(`${file} does not match models.ts. Add a migration with the new list.`);
  Deno.exit(1);
}
