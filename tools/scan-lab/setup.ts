// Opens the database and fills it the first time.
import { Database } from "./db.ts";
import { SEED } from "./seed.ts";
import { parseTpp } from "./tpp.ts";

export const DATA = Deno.env.get("SCAN_LAB_DATA") ||
  `${new URL(".", import.meta.url).pathname}data/`;

export async function hashOf(bytes: Uint8Array): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new Uint8Array(bytes)));
  return Array.from(d, (x) => x.toString(16).padStart(2, "0")).join("");
}

async function readText(path: string): Promise<string | undefined> {
  try {
    return await Deno.readTextFile(path);
  } catch (e) {
    if (e instanceof Deno.errors.NotFound) return undefined;
    throw e;
  }
}

export async function openDatabase(): Promise<Database> {
  await Deno.mkdir(`${DATA}photos`, { recursive: true });
  const db = new Database(`${DATA}scan-lab.db`);
  if (!db.count()) {
    db.importSeed(await Promise.all(
      SEED.map(async (v) => ({ ...v, hash: await hashOf(await Deno.readFile(v.image)) })),
    ));
    const csv = await readText(`${DATA}timepiecepedia.csv`);
    if (csv) console.log(`Added ${db.importRows(parseTpp(csv), "timepiecepedia")} watches`);
  }
  db.rekey();
  // Scans from before the database existed. Their color guesses are dropped.
  const old = await readText(`${DATA}store.json`);
  if (old) {
    for (const s of JSON.parse(old).scans) {
      const { fingerprint: _, shortlistBy: __, answers, ...rest } = s;
      delete answers.color;
      db.putScan({ ...rest, answers, shortlist: [] });
    }
    await Deno.rename(`${DATA}store.json`, `${DATA}store.json.migrated`);
  }
  return db;
}
