// One local database for watches, their reference spellings, pictures and scans.
// `resolve` decides whether a watch is known; `saveWatch` is the only way to add one.
import { DatabaseSync } from "node:sqlite";
import { brandKey, slug } from "../../supabase/functions/_shared/scan/models.ts";
import { type Alternates, buildAlternates, compareRefs, refKey, standardizeRef } from "./ref.ts";
import type { Price } from "./price.ts";
import type { TppSource } from "./tpp.ts";
import type { Variant } from "./seed.ts";

/** listed: from a dataset. provisional: added from one scan. confirmed: seen again or seeded by us. */
export type Status = "listed" | "provisional" | "confirmed";
/** Only pictures we may use can ever leave the lab, so every picture records why we have it. */
export type Rights = "app-render" | "owner-permission" | "licensed" | "unverified";

export interface Watch {
  id: string;
  brand: string;
  model: string;
  reference: string;
  dial: string;
  bezel: string;
  bracelet: string;
  name: string;
  material: string;
  size: string;
  year: string;
  status: Status;
  source: string;
  hasImage: boolean;
}
export interface Details {
  brand: string;
  model: string;
  reference: string;
  dial: string;
  bezel?: string;
  bracelet?: string;
}
export interface Picture {
  id: number;
  watchId: string;
  path: string;
  hash: string;
  rights: Rights;
  source: string;
}

export interface Priced {
  brand: string;
  modelKey: string;
  metal: string;
  /** "" until the person picks a version. */
  reference: string;
}
export interface Review {
  brand: string;
  name: string;
  /** found: real pages name it. unchecked: the search failed. */
  status: "found" | "not_found" | "unchecked";
  sources: string[];
  note: string;
  seen: number;
  /** What the web checks cost in total. */
  usd: number;
  at: string;
}

export type Resolution =
  | { kind: "known"; watch: Watch }
  | { kind: "choose"; options: Watch[] } // the short reference covers several versions
  | { kind: "conflict"; options: Watch[] } // same reference on file with another dial
  | { kind: "new" };

const COLS = `w.id, w.brand, w.model, w.reference, w.dial, w.bezel, w.bracelet, w.name, w.material,
  w.size, w.year, w.status, w.source,
  exists(select 1 from pictures p where p.watch_id = w.id and p.for_matching = 1) as hasImage`;

export class Database {
  private db: DatabaseSync;
  alternates: Alternates = new Map();

  constructor(path: string, readOnly = false) {
    this.db = new DatabaseSync(path, { readOnly });
    if (readOnly) return;
    this.db.exec(`
      pragma journal_mode = wal;
      pragma foreign_keys = on;
      create table if not exists watches (
        id text primary key, brand_key text not null, variant_key text not null, base_key text not null,
        brand text not null, model text not null, reference text not null, dial text not null,
        bezel text not null default '', bracelet text not null default '', name text not null default '',
        material text not null default '', size text not null default '', year text not null default '',
        status text not null check (status in ('listed','provisional','confirmed')),
        source text not null, search text not null,
        created_at text not null default current_timestamp
      );
      create unique index if not exists watches_identity
        on watches (brand_key, variant_key, dial) where variant_key <> '';
      create index if not exists watches_base on watches (brand_key, base_key);
      create table if not exists watch_keys (
        key text not null, watch_id text not null references watches (id) on delete cascade,
        primary key (key, watch_id)
      ) without rowid;
      create table if not exists alternates (id text primary key, variant_key text not null) without rowid;
      create table if not exists pictures (
        id integer primary key, watch_id text not null references watches (id) on delete cascade,
        path text not null, hash text not null unique,
        rights text not null check (rights in ('app-render','owner-permission','licensed','unverified')),
        source text not null default '', for_matching integer not null default 0,
        created_at text not null default current_timestamp
      );
      create index if not exists pictures_watch on pictures (watch_id);
      create table if not exists vectors (
        picture_id integer not null references pictures (id) on delete cascade,
        model text not null, vector blob not null, primary key (picture_id, model)
      ) without rowid;
      create table if not exists prices (
        brand_key text not null, variant_key text not null, body text not null,
        primary key (brand_key, variant_key)
      ) without rowid;
      create table if not exists drawings (
        key text primary key, usd real not null, at text not null
      ) without rowid;
      create table if not exists model_reviews (
        brand_key text not null, name_key text not null, brand text not null, name text not null,
        status text not null check (status in ('found','not_found','unchecked')),
        sources text not null, note text not null, seen integer not null default 1, usd real not null default 0,
        at text not null, primary key (brand_key, name_key)
      ) without rowid;
      create table if not exists scans (
        id text primary key, at text not null, watch_id text references watches (id) on delete set null,
        body text not null
      );`);
    this.loadAlternates();
  }

  close() {
    this.db.close();
  }

  transaction<T>(fn: () => T): T {
    this.db.exec("begin");
    try {
      const out = fn();
      this.db.exec("commit");
      return out;
    } catch (e) {
      this.db.exec("rollback");
      throw e;
    }
  }

  // deno-lint-ignore no-explicit-any
  private all(sql: string, ...args: any[]): any[] {
    return this.db.prepare(sql).all(...args);
  }
  private watches(where: string, ...args: (string | number)[]): Watch[] {
    return this.all(`select ${COLS} from watches w ${where}`, ...args)
      .map((r) => ({ ...r, hasImage: !!r.hasImage }));
  }

  /** Everything on file, to match scans against. */
  everyWatch(): Watch[] {
    return this.watches("order by w.id");
  }
  count(): number {
    return this.all("select count(*) n from watches")[0].n;
  }
  get(id: string): Watch | undefined {
    return this.watches("where w.id = ?", id)[0];
  }
  private insert(
    d: Details & Partial<Watch> & { raw?: string },
    status: Status,
    source: string,
  ): string {
    const k = standardizeRef(d.brand, d.raw ?? d.reference);
    const id = d.id ??
      [brandKey(d.brand), k.variantKey || crypto.randomUUID(), d.dial].join("-");
    this.db.prepare(`insert into watches (id, brand_key, variant_key, base_key, brand, model, reference,
      dial, bezel, bracelet, name, material, size, year, status, source, search)
      values (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`).run(
      id, brandKey(d.brand), k.variantKey, k.baseKey, d.brand, d.model, k.display, d.dial,
      d.bezel ?? "", d.bracelet ?? "", d.name ?? "", d.material ?? "", d.size ?? "", d.year ?? "",
      status, source,
      `${d.brand} ${d.model} ${d.raw ?? d.reference} ${d.name ?? ""} ${d.dial}`.toLowerCase(),
    );
    const key = this.db.prepare("insert or ignore into watch_keys (key, watch_id) values (?, ?)");
    for (const a of k.aliases) key.run(a, id);
    return id;
  }

  /** Brand and base keys come from the rules in ref.ts, so stored ones go stale when a rule changes. */
  rekey(): number {
    return this.transaction(() => {
      const set = this.db.prepare("update watches set brand_key = ?, base_key = ? where id = ?");
      const key = this.db.prepare("insert or ignore into watch_keys (key, watch_id) values (?, ?)");
      let changed = 0;
      for (const w of this.all("select id, brand, reference, brand_key as oldBrand, base_key as oldBase from watches")) {
        const { baseKey } = standardizeRef(w.brand, w.reference);
        const brand = brandKey(w.brand);
        if (baseKey === w.oldBase && brand === w.oldBrand) continue;
        set.run(brand, baseKey, w.id);
        if (baseKey) key.run(baseKey, w.id);
        changed++;
      }
      return changed;
    });
  }

  /** Decides whether we already have this watch. Never guesses between versions. */
  resolve(d: Details): Resolution {
    const k = standardizeRef(d.brand, d.reference);
    const b = brandKey(d.brand);
    if (!k.variantKey) {
      const m = d.model.trim().toLowerCase();
      if (!m) return { kind: "new" };
      const hits = this.watches(
        "where w.brand_key = ? and w.variant_key = '' and lower(w.model) = ?", b, m,
      );
      if (hits.length === 1) return { kind: "known", watch: hits[0] };
      if (hits.length > 1) return { kind: "choose", options: hits.slice(0, 12) };
      return { kind: "new" };
    }
    const main = this.alternates.get(`${b}|${k.variantKey}`) ?? k.variantKey;
    let hits = this.watches("where w.brand_key = ? and w.variant_key = ?", b, main);
    const exact = hits.length > 0 && k.variantKey !== k.baseKey;
    if (!exact) {
      // A short reference can cover longer ones on file, so an exact hit is not enough here.
      const seen = new Set(hits.map((w) => w.id));
      hits = hits.concat(
        this.watches("where w.brand_key = ? and w.base_key = ?", b, k.baseKey)
          .filter((w) => !seen.has(w.id) && compareRefs(d.brand, w.reference, d.reference) === "same"),
      );
    }
    if (!hits.length) return { kind: "new" };
    if (d.dial === "unknown") {
      // Without a color, only a single version or an entry with no color of its own is certain.
      const plain = hits.filter((w) => w.dial === "unknown" && refKey(w.reference) === refKey(d.reference));
      const only = hits.length === 1 ? hits : plain;
      return only.length === 1
        ? { kind: "known", watch: only[0] }
        : { kind: "choose", options: hits.slice(0, 12) };
    }
    const sameDial = hits.filter((w) => w.dial === d.dial);
    const open = sameDial.length ? sameDial : hits.filter((w) => w.dial === "unknown");
    if (open.length === 1) return { kind: "known", watch: open[0] };
    if (open.length) return { kind: "choose", options: open.slice(0, 12) };
    return { kind: "conflict", options: hits.slice(0, 12) };
  }

  /** Confirms a known watch, or adds a new one. Fills blanks but never overwrites a fact. */
  saveWatch(d: Details, watchId?: string): { watch: Watch; added: boolean } {
    if (!watchId) {
      const id = this.insert(d, "provisional", "scan");
      return { watch: this.get(id)!, added: true };
    }
    this.db.prepare(`update watches set
      dial = case when dial = 'unknown' then ? else dial end,
      bezel = case when bezel = '' then ? else bezel end,
      bracelet = case when bracelet = '' then ? else bracelet end
      where id = ?`).run(d.dial, d.bezel ?? "", d.bracelet ?? "", watchId);
    return { watch: this.get(watchId)!, added: false };
  }

  /** A second, different photo of the same watch is what confirms it. */
  linkScan(scanId: string, watchId: string, hash: string) {
    this.db.prepare("update scans set watch_id = ? where id = ?").run(watchId, scanId);
    const others = this.all(
      "select 1 from scans where watch_id = ? and json_extract(body, '$.hash') <> ? limit 1",
      watchId, hash,
    );
    if (others.length) {
      this.db.prepare("update watches set status = 'confirmed' where id = ?").run(watchId);
    }
  }

  unlinkScan(scanId: string) {
    this.db.prepare("update scans set watch_id = null where id = ?").run(scanId);
  }

  search(q: string, limit = 12): Watch[] {
    const terms = q.trim().toLowerCase().split(/\s+/).filter(Boolean);
    const out = new Map<string, Watch>();
    // A reference can span words ("01 733 7670 4351-07 5 21"), so try every run, longest first.
    for (let len = Math.min(terms.length, 10); len > 0 && out.size < limit; len--) {
      for (let i = 0; i + len <= terms.length; i++) {
        const key = refKey(terms.slice(i, i + len).join(""));
        if (!key) continue;
        const rest = [...terms.slice(0, i), ...terms.slice(i + len)];
        const like = rest.map(() => " and instr(w.search, ?) > 0").join("");
        const hits = this.watches(
          `join watch_keys k on k.watch_id = w.id where k.key = ?${like} limit ${limit}`, key, ...rest,
        );
        for (const w of hits) out.set(w.id, w);
      }
    }
    if (!out.size && terms.length) {
      const like = terms.map(() => "instr(w.search, ?) > 0").join(" and ");
      for (const w of this.watches(`where ${like} limit ${limit}`, ...terms)) out.set(w.id, w);
    }
    return [...out.values()].slice(0, limit);
  }

  addPicture(p: Omit<Picture, "id">, forMatching: boolean) {
    this.db.prepare(`insert into pictures (watch_id, path, hash, rights, source, for_matching)
      values (?,?,?,?,?,?) on conflict (hash) do update set
      watch_id = excluded.watch_id, for_matching = max(for_matching, excluded.for_matching)`)
      .run(p.watchId, p.path, p.hash, p.rights, p.source, forMatching ? 1 : 0);
  }
  removePicture(path: string) {
    this.db.prepare("delete from pictures where path = ?").run(path);
  }
  /** Drops watches a scan added by mistake, once nothing points at them. */
  prune() {
    this.db.exec(`delete from watches where source = 'scan'
      and id not in (select watch_id from scans where watch_id is not null)
      and id not in (select watch_id from pictures)`);
  }
  pictures(forWatch?: string): Picture[] {
    const sql = `select id, watch_id as watchId, path, hash, rights, source from pictures
      where for_matching = 1`;
    return forWatch ? this.all(`${sql} and watch_id = ? order by id`, forWatch) : this.all(sql);
  }
  /** A price belongs to a model in one metal, or to one reference once the person has picked it. */
  priceKey(w: Priced): string {
    return standardizeRef(w.brand, w.reference).variantKey || `model:${w.modelKey}|${w.metal}`;
  }
  price(w: Priced): Price | undefined {
    const r = this.all("select body from prices where brand_key = ? and variant_key = ?",
      brandKey(w.brand), this.priceKey(w))[0];
    return r && JSON.parse(r.body);
  }
  putPrice(w: Priced, p: Price) {
    this.db.prepare("insert or replace into prices values (?, ?, ?)")
      .run(brandKey(w.brand), this.priceKey(w), JSON.stringify(p));
  }

  hasDrawing(key: string): boolean {
    return this.all("select 1 from drawings where key = ?", key).length > 0;
  }
  putDrawing(key: string, usd: number) {
    this.db.prepare("insert or replace into drawings (key, usd, at) values (?, ?, ?)")
      .run(key, usd, new Date().toISOString());
  }

  /** Models a scan named that are not in our list. A person decides whether to add them. */
  reviews(): Review[] {
    return this.all("select brand, name, status, sources, note, seen, usd, at from model_reviews order by at desc")
      .map((r) => ({ ...r, sources: JSON.parse(r.sources) }));
  }
  review(brand: string, name: string): Review | undefined {
    return this.reviews().find((r) => brandKey(r.brand) === brandKey(brand) && slug(r.name) === slug(name));
  }
  putReview(r: Omit<Review, "seen">) {
    this.db.prepare(`insert into model_reviews (brand_key, name_key, brand, name, status, sources, note, usd, at)
      values (?,?,?,?,?,?,?,?,?) on conflict (brand_key, name_key) do update set
      status = excluded.status, sources = excluded.sources, note = excluded.note, seen = seen + 1,
      usd = usd + excluded.usd, at = excluded.at`)
      .run(brandKey(r.brand), slug(r.name), r.brand, r.name, r.status, JSON.stringify(r.sources), r.note, r.usd, r.at);
  }

  // deno-lint-ignore no-explicit-any
  scans(): any[] {
    return this.all("select body, watch_id from scans order by at")
      .map((r) => ({ ...JSON.parse(r.body), watchId: r.watch_id }));
  }
  putScan(s: { id: string; at: string; [field: string]: unknown }) {
    this.db.prepare(`insert into scans (id, at, body) values (?, ?, ?)
      on conflict (id) do update set body = excluded.body`).run(s.id, s.at, JSON.stringify(s));
  }
  deleteScan(id: string) {
    this.db.prepare("delete from scans where id = ?").run(id);
  }

  private loadAlternates() {
    this.alternates = new Map(
      this.all("select id, variant_key from alternates").map((r) => [r.id, r.variant_key]),
    );
  }

  /** Safe to run again: known watches are left alone, so a new dataset only adds. */
  importRows(rows: TppSource[], source: string): number {
    const added = this.transaction(() => {
      const have = this.db.prepare(
        "select dial from watches where brand_key = ? and variant_key = ?",
      );
      let n = 0;
      for (const r of rows) {
        const k = standardizeRef(r.brand, r.raw);
        // Without a reference a row names no single watch.
        if (!k.variantKey) continue;
        const dials = have.all(brandKey(r.brand), k.variantKey).map((x) => x.dial);
        if (dials.includes(r.dial) || (r.dial === "unknown" && dials.length)) continue;
        this.insert(r, "listed", source);
        n++;
      }
      const put = this.db.prepare("insert or ignore into alternates values (?, ?)");
      for (const [id, key] of buildAlternates(rows)) put.run(id, key);
      return n;
    });
    this.loadAlternates();
    return added;
  }

  importSeed(seed: (Variant & { hash: string })[]) {
    this.transaction(() => {
      for (const v of seed) {
        if (this.get(v.id)) continue;
        this.insert(v, "confirmed", "seed");
        this.addPicture(
          { watchId: v.id, path: v.image, hash: v.hash, rights: "app-render", source: "iOS app" }, true,
        );
      }
    });
  }
}
