// Adds a folder of pictures: deno task import-pictures <folder> <rights> "<source>"
// The folder needs a pictures.csv with the columns file,brand,model,reference,dial.
import type { Rights } from "./db.ts";
import { DATA, hashOf, openDatabase } from "./setup.ts";
import { parseCsvLine } from "./tpp.ts";
import { DIALS } from "./seed.ts";

const [folder, rights, source] = Deno.args;
const allowed = ["owner-permission", "licensed", "unverified"];
if (!folder || !allowed.includes(rights) || !source) {
  console.error(`Usage: deno task import-pictures <folder> <${allowed.join("|")}> "<source>"`);
  Deno.exit(1);
}
const db = await openDatabase();
const lines = (await Deno.readTextFile(`${folder}/pictures.csv`)).split(/\r?\n/).slice(1).filter(Boolean);
const tally = { stored: 0, newWatches: 0, skipped: 0 };
for (const line of lines) {
  const [name, brand, model, reference, dial] = parseCsvLine(line).map((s) => s.trim());
  try {
    const ext = name.toLowerCase().match(/\.(jpe?g|png)$/)?.[1];
    if (!ext) throw new Error("only JPEG and PNG work");
    if (!brand || !model || !/\d/.test(reference ?? "")) throw new Error("brand, model and reference are required");
    if (!(DIALS as readonly string[]).includes(dial) || dial === "unknown") throw new Error(`unknown dial color "${dial}"`);
    const d = { brand, model, reference, dial };
    const r = db.resolve(d);
    if (r.kind === "choose") throw new Error(`fits ${r.options.length} versions; use the full reference`);
    if (r.kind === "conflict") throw new Error(`on file with a ${r.options[0].dial} dial`);
    const bytes = await Deno.readFile(`${folder}/${name}`);
    const hash = await hashOf(bytes);
    const path = `${DATA}photos/${hash}.${ext === "png" ? "png" : "jpg"}`;
    await Deno.writeFile(path, bytes);
    db.transaction(() => {
      const { watch, added } = db.saveWatch(d, r.kind === "known" ? r.watch.id : undefined);
      db.addPicture({ watchId: watch.id, path, hash, rights: rights as Rights, source }, true);
      if (added) tally.newWatches++;
    });
    tally.stored++;
  } catch (e) {
    tally.skipped++;
    console.error(`Skipped ${name}: ${e instanceof Error ? e.message : e}`);
  }
}
console.log(`Stored ${tally.stored} pictures, added ${tally.newWatches} new watches, skipped ${tally.skipped}.`);
db.close();
