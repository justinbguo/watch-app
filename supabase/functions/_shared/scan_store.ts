import { SupabaseClient } from "@supabase/supabase-js";
import { logStructured } from "./http.ts";
import { PriceSubject, priceKey, priceSubject, VersionPrice, VersionPrices, words } from "./scan/price.ts";
import { MODELS, sameBrand } from "./scan/models.ts";
import { canShow, lookKey } from "./scan/artwork.ts";
import type { FollowUpAnswer } from "./scan/follow_up.ts";
import type { PhotoPages } from "./scan/read.ts";
import { refKey } from "./scan/references.ts";
import { Artwork, CanonicalModel, Estimate, FollowUpQuestion, KnownReference, Look, Match, PriceReport, Traits } from "./scan/types.ts";
import { extensionForMime, AllowedImageMime } from "./validation.ts";

export { priceSubject };

const PHOTO_BUCKET = "watch-photos";
const ARTWORK_BUCKET = "watch-artwork";
const PHOTO_MAX_AGE_MS = 24 * 60 * 60 * 1000;
const PRIVATE_URL_SECONDS = 7 * 24 * 60 * 60;
export const PRICE_MAX_AGE_DAYS = 30;

/** High-liquidity watches go stale sooner. Low-liquidity watches keep the old 30-day window. */
export function priceTtlDays(tier: string | null | undefined): number {
  if (tier === "high") return 7;
  if (tier === "low") return 30;
  return 14;
}
export const MAX_ARTWORK_ATTEMPTS = 3;
/** Must stay longer than the slowest draw, or two people pay for one picture. */
export const CLAIM_STALE_MINUTES = 4;

export interface ScanRow {
  readonly id: string;
  readonly traits: Traits;
  readonly match: Match;
  readonly chosen_model_id: string | null;
  readonly photo_path: string | null;
  readonly photo_sha256: string | null;
  readonly keeps_failed_photo: boolean;
}

/** One scan as a follow-up needs it. `questions` holds everything it was asked so far. */
export interface FollowUpScan {
  readonly traits: Traits;
  readonly match: Match;
  readonly model_used: string;
  readonly photo_path: string | null;
  readonly source_sha256: string | null;
  readonly questions: readonly FollowUpQuestion[];
}
export type ScanEvidence =
  | { readonly kind: "question"; readonly detail: FollowUpQuestion }
  | { readonly kind: "answer"; readonly detail: FollowUpAnswer }
  | {
    readonly kind: "match";
    readonly detail: {
      before: Match; read: Match; kept: Match; model_used: string;
      /** Set when an image search ran. */
      lookup?: string; pages?: PhotoPages;
    };
  };

export async function addEvidence(
  admin: SupabaseClient, userId: string, scanId: string, evidence: readonly ScanEvidence[],
): Promise<void> {
  const { error } = await admin.from("watch_scan_evidence")
    .insert(evidence.map((e) => ({ scan_id: scanId, user_id: userId, kind: e.kind, detail: e.detail })));
  if (error) throw new Error(error.message);
}

export async function loadFollowUpScan(admin: SupabaseClient, userId: string, scanId: string): Promise<FollowUpScan | null> {
  const [scan, asked] = await Promise.all([
    admin.from("watch_scans").select("traits, match, model_used, photo_path, source_sha256")
      .eq("id", scanId).eq("user_id", userId).maybeSingle<Omit<FollowUpScan, "questions">>(),
    admin.from("watch_scan_evidence").select("detail").eq("scan_id", scanId).eq("user_id", userId)
      .eq("kind", "question").order("id").returns<{ detail: FollowUpQuestion }[]>(),
  ]);
  if (scan.error || asked.error) throw new Error((scan.error ?? asked.error)?.message);
  return scan.data && { ...scan.data, questions: asked.data.map((row) => row.detail) };
}

/** Throws when it fails: a question that was not saved could not be answered. */
export async function saveFollowUp(
  admin: SupabaseClient, userId: string, scanId: string,
  now: { traits: Traits; match: Match; model_used: string }, evidence: readonly ScanEvidence[],
): Promise<void> {
  await addEvidence(admin, userId, scanId, evidence);
  const { error } = await admin.from("watch_scans").update(now).eq("id", scanId).eq("user_id", userId);
  if (error) throw new Error(error.message);
}

export type StoredReport = Pick<PriceReport, "searches" | "listings">;

export interface ArtworkRow {
  readonly key: string;
  readonly status: "pending" | "ready" | "failed";
  readonly storage_path: string | null;
  readonly attempts: number;
  readonly started_at: string;
}

const MODEL_COLUMNS = "id, brand, name, aliases, rank";
const REFERENCE_COLUMNS = "id, model_id, reference:reference_number, dial_color, case_material, size_mm, years";

function must<T>(result: { data: T | null; error: { message: string } | null }): T {
  if (result.error || result.data === null) throw new Error(result.error?.message ?? "no_data");
  return result.data;
}

/** PostgREST stops at 1,000 rows without an error, so this asks page by page. */
async function everyRow<T>(admin: SupabaseClient, table: string, columns: string): Promise<T[]> {
  const rows: T[] = [];
  for (;;) {
    const page = must(await admin.from(table).select(columns).order("id").range(rows.length, rows.length + 999).returns<T[]>());
    rows.push(...page);
    if (page.length < 1000) return rows;
  }
}
export const loadModels = (admin: SupabaseClient) => everyRow<CanonicalModel>(admin, "watch_models", MODEL_COLUMNS);

/** Only the models for one canonical brand, hitting `watch_models_brand_idx`. */
export async function loadBrandModels(admin: SupabaseClient, brand: string): Promise<CanonicalModel[]> {
  return must(await admin.from("watch_models").select(MODEL_COLUMNS).eq("brand", brand).returns<CanonicalModel[]>());
}

/** Every model and version we know. Kept for tools that still need the full list. */
export async function loadCatalog(admin: SupabaseClient): Promise<{ models: CanonicalModel[]; references: KnownReference[] }> {
  const [models, references] = await Promise.all([
    loadModels(admin), everyRow<KnownReference>(admin, "watch_references", REFERENCE_COLUMNS),
  ]);
  return { models, references };
}

const tokensOf = (traits: { brand: string; model_family: string; variant: string; visible_dial_text: string[] }) =>
  [...traits.model_family.split(/\s+/), ...traits.variant.split(/\s+/), ...traits.visible_dial_text]
    .map((w) => w.trim()).filter((w) => w.length >= 3).slice(0, 12);

/** Brand models plus a small reference set. One scan must not page the whole catalog. */
export async function loadCandidates(
  admin: SupabaseClient,
  traits: { brand: string; model_family: string; variant: string; visible_dial_text: string[]; optional_candidate_refs: string[] },
): Promise<{ models: CanonicalModel[]; references: KnownReference[] }> {
  if (!traits.brand.trim()) return { models: [], references: [] };
  const brand = /\bgrand seiko\b/i.test(`${traits.brand} ${traits.model_family} ${traits.variant} ${traits.visible_dial_text.join(" ")}`)
    ? "Grand Seiko"
    : MODELS.find((model) => sameBrand(model.brand, traits.brand))?.brand ?? traits.brand;
  const { data, error } = await admin.rpc("match_watch_candidates", {
    p_brand: brand,
    p_tokens: tokensOf(traits),
    p_refs: traits.optional_candidate_refs,
  });
  if (error) throw new Error(error.message);
  const payload = data as { models?: CanonicalModel[]; references?: KnownReference[] } | null;
  return { models: payload?.models ?? [], references: payload?.references ?? [] };
}

export async function loadFunFact(admin: SupabaseClient, modelId: string): Promise<string | null> {
  const { data, error } = await admin.from("watch_models").select("fun_fact").eq("id", modelId)
    .maybeSingle<{ fun_fact: string | null }>();
  if (error) throw new Error(error.message);
  const fact = data?.fun_fact?.trim();
  return fact ? fact : null;
}

export async function loadModel(admin: SupabaseClient, id: string): Promise<CanonicalModel | null> {
  const { data, error } = await admin.from("watch_models").select(MODEL_COLUMNS).eq("id", id)
    .maybeSingle<CanonicalModel>();
  if (error) throw new Error(error.message);
  return data;
}

/** Latest smoothed dollar value of each priced version of one model. */
export async function loadModelReferenceValues(admin: SupabaseClient, modelId: string): Promise<number[]> {
  const { data, error } = await admin.rpc("latest_model_reference_values", { p_model_id: modelId });
  if (error) throw new Error(error.message);
  return ((data ?? []) as { value_usd: number | string }[])
    .map((row) => Number(row.value_usd))
    .filter((n) => Number.isFinite(n) && n > 0);
}

export async function estimateValue(
  admin: SupabaseClient,
  modelId: string,
  narrow: { traits: Traits } | { referenceId: string },
): Promise<Estimate | null> {
  const { data, error } = await admin.rpc("estimate_watch_value", {
    p_model_id: modelId,
    ...("traits" in narrow
      ? { p_dial_color: narrow.traits.dial_color, p_case_material: narrow.traits.case_material }
      : { p_reference_id: narrow.referenceId }),
  });
  if (error) throw new Error(error.message);
  return data as Estimate | null;
}

/** The models a picture may show for this scan. A picture is shared, so nobody may name another model. */
export function drawableModelIds(match: Match): string[] {
  if (match.kind === "sure") return [match.model.id];
  if (match.kind === "choose") return [...new Set(match.options.map((o) => o.model_id))];
  return [];
}

/** Liquidity of one reference, or of the model's first priced version. */
export async function loadLiquidityTier(
  admin: SupabaseClient, modelId: string, reference?: string | null,
): Promise<string | null> {
  let query = admin.from("watch_references").select("liquidity_tier").eq("model_id", modelId);
  if (reference) query = query.eq("reference_number", reference);
  const { data, error } = await query.limit(1).maybeSingle<{ liquidity_tier: string }>();
  if (error) throw new Error(error.message);
  return data?.liquidity_tier ?? null;
}

/** The price group of one known reference, when siblings share a value. */
export async function loadPriceGroupId(
  admin: SupabaseClient, modelId: string, reference: string,
): Promise<string | null> {
  const { data, error } = await admin.from("watch_references").select("price_group_id, reference:reference_number")
    .eq("model_id", modelId).returns<{ price_group_id: string | null; reference: string }[]>();
  if (error) throw new Error(error.message);
  const known = data.find((r) => refKey(r.reference) === refKey(reference));
  const group = known?.price_group_id;
  // No evidence says unpriced siblings are worth the same amount. Keep their cache keys separate.
  return group && !group.endsWith(":unpriced") ? group : null;
}

/** The shared price found online, or null when nobody has found one in time. */
export async function loadFoundPrice(
  admin: SupabaseClient, subject: PriceSubject, maxAgeDays = PRICE_MAX_AGE_DAYS,
): Promise<Estimate | null> {
  const { data, error } = await admin.from("watch_online_prices").select("estimate")
    .eq("key", priceKey(subject)).eq("status", "ready")
    .gte("checked_at", new Date(Date.now() - maxAgeDays * 86_400_000).toISOString())
    .maybeSingle<{ estimate: Estimate }>();
  if (error) throw new Error(error.message);
  return data?.estimate ?? null;
}

/** eBay's answers for single versions, shared by everyone. */
export function versionPrices(admin: SupabaseClient): VersionPrices {
  type Row = { key?: string; name: string; estimate: Estimate | null; is_sold: boolean; dial_color: VersionPrice["dial_color"] };
  const failed = (step: string, error: { message: string } | null) => {
    if (error) logStructured("warn", "version_price_failed", { step, error: error.message });
  };
  const cutoff = () => new Date(Date.now() - PRICE_MAX_AGE_DAYS * 86_400_000).toISOString();
  const toPrice = (row: Row, subjectName: string): VersionPrice => ({
    estimate: row.estimate,
    is_sold: row.is_sold && row.name === subjectName,
    dial_color: row.dial_color,
    model_name: row.name,
  });
  return {
    async load(subject) {
      const { data, error } = await admin.from("ebay_version_prices").select("name, estimate, is_sold, dial_color")
        .eq("key", priceKey(subject))
        .gte("checked_at", cutoff())
        .maybeSingle<Row>();
      failed("load", error);
      return data && toPrice(data, subject.name);
    },
    async loadMany(subjects) {
      const keys = [...new Set(subjects.map(priceKey))];
      const out = new Map<string, VersionPrice>();
      if (!keys.length) return out;
      const { data, error } = await admin.from("ebay_version_prices").select("key, name, estimate, is_sold, dial_color")
        .in("key", keys)
        .gte("checked_at", cutoff())
        .returns<Row[]>();
      failed("loadMany", error);
      const nameByKey = new Map(subjects.map((s) => [priceKey(s), s.name]));
      for (const row of data ?? []) {
        if (row.key) out.set(row.key, toPrice(row, nameByKey.get(row.key) ?? ""));
      }
      return out;
    },
    async save(subject, price) {
      const key = priceKey(subject), name = price.model_name ?? subject.name;
      // Never overwrite a confirmed is_sold=true row for another model name with an unconfirmed is_sold=false row.
      if (!price.is_sold) {
        const { data: existing, error: readErr } = await admin.from("ebay_version_prices")
          .select("name, is_sold").eq("key", key).maybeSingle<{ name: string; is_sold: boolean }>();
        failed("save_check", readErr);
        if (existing?.is_sold && existing.name !== name) return;
      }
      const { error } = await admin.from("ebay_version_prices").upsert({
        key,
        name,
        estimate: price.estimate,
        is_sold: price.is_sold,
        dial_color: price.dial_color,
        checked_at: new Date().toISOString(),
      });
      failed("save", error);
    },
  };
}

/** Counts one eBay search against today's budget. When the count fails, no call is sent. */
export async function takeEbayCall(admin: SupabaseClient, isRefresh: boolean): Promise<boolean> {
  const { data, error } = await admin.rpc("take_ebay_call", { p_is_refresh: isRefresh });
  if (error) throw new Error(error.message);
  return data === true;
}

/** How the shared price was found. eBay's own listings were never kept. */
export async function loadReport(admin: SupabaseClient, subject: PriceSubject): Promise<StoredReport | null> {
  const { data, error } = await admin.from("watch_online_prices").select("report").eq("key", priceKey(subject))
    .maybeSingle<{ report: StoredReport | null }>();
  if (error) throw new Error(error.message);
  return data?.report ?? null;
}

/** Our own price for one version, when it is on file for this model. */
export async function estimateReference(admin: SupabaseClient, model: CanonicalModel, reference: string): Promise<Estimate | null> {
  const { data, error } = await admin.from("watch_references").select("id, reference:reference_number")
    .eq("model_id", model.id).returns<{ id: string; reference: string }[]>();
  if (error) throw new Error(error.message);
  const known = data.find((r) => refKey(r.reference) === refKey(reference));
  return known ? await estimateValue(admin, model.id, { referenceId: known.id }) : null;
}

export async function loadArtwork(admin: SupabaseClient, key: string): Promise<ArtworkRow | null> {
  const { data, error } = await admin.from("watch_artworks")
    .select("key, status, storage_path, attempts, started_at").eq("key", key).maybeSingle<ArtworkRow>();
  if (error) throw new Error(error.message);
  return data;
}

/**
 * The picture row for a listed model's look. The oldest finished picture that fits wins over a newer exact one,
 * so every scan of one watch shows the same picture and none is drawn twice.
 */
export async function loadLookArtwork(admin: SupabaseClient, look: Look): Promise<ArtworkRow | null> {
  const { data, error } = await admin.from("watch_artworks")
    .select("key, status, storage_path, attempts, started_at")
    .eq("model_id", look.model_id).eq("dial_color", look.dial_color).eq("status", "ready")
    .order("created_at").order("key").returns<ArtworkRow[]>();
  if (error) throw new Error(error.message);
  return data.find((row) => canShow(row.key, look)) ?? await loadArtwork(admin, lookKey(look));
}

export function artworkUrl(admin: SupabaseClient, path: string): string {
  return admin.storage.from(ARTWORK_BUCKET).getPublicUrl(path).data.publicUrl;
}

/** `canDraw` is false when this scan could not start the picture itself. */
export function artworkState(
  row: ArtworkRow | null,
  key: string,
  canDraw: boolean,
  urlOf: (path: string) => string,
  now = Date.now(),
): Artwork {
  if (row?.status === "ready" && row.storage_path) {
    return { status: "ready", key, url: urlOf(row.storage_path) };
  }
  const beingDrawn = row?.status === "pending" &&
    now - Date.parse(row.started_at) < CLAIM_STALE_MINUTES * 60_000;
  const triesLeft = (row?.attempts ?? 0) < MAX_ARTWORK_ATTEMPTS;
  return beingDrawn || (canDraw && triesLeft) ? { status: "pending", key } : { status: "none" };
}

export async function saveArtwork(admin: SupabaseClient, path: string, webp: Uint8Array): Promise<void> {
  const { error } = await admin.storage.from(ARTWORK_BUCKET)
    .upload(path, webp, { contentType: "image/webp", cacheControl: "31536000", upsert: true });
  if (error) throw new Error(error.message);
}

/** A picture of a watch we do not list. It sits beside the owner's photos, so account deletion removes it. */
export async function savePrivateArtwork(admin: SupabaseClient, path: string, webp: Uint8Array): Promise<void> {
  const { error } = await admin.storage.from(PHOTO_BUCKET)
    .upload(path, webp, { contentType: "image/webp", upsert: true });
  if (error) throw new Error(error.message);
}

export async function privateArtworkUrl(admin: SupabaseClient, path: string): Promise<string> {
  return must(await admin.storage.from(PHOTO_BUCKET).createSignedUrl(path, PRIVATE_URL_SECONDS)).signedUrl;
}

export const privateArtworkKey = (scanId: string) => `scan.${scanId}`;

/** `brand.name` in lowercase words, e.g. `timex.t80`, or null when either side has no ASCII word chars. Matches the check in the migration. */
export function memoryKey(brand: string, name: string): string | null {
  const b = words(brand).join("-"), n = words(name).join("-");
  return b && n ? `${b}.${n}` : null;
}

export interface WatchMemory {
  readonly picture_path: string | null;
  readonly dial_color: string | null;
  readonly estimate: Estimate | null;
}

/** What this collector's own scans have kept for one unlisted name. Null when they never scanned it. */
export async function loadMemory(admin: SupabaseClient, userId: string, name: { brand: string; name: string }): Promise<WatchMemory | null> {
  const key = memoryKey(name.brand, name.name);
  if (!key) return null;
  const { data, error } = await admin.from("scan_watch_memory")
    .select("picture_path, dial_color, estimate")
    .eq("user_id", userId).eq("name_key", key)
    .maybeSingle<WatchMemory>();
  if (error) throw new Error(error.message);
  return data;
}

/** Keeps a picture or a price for later scans. A failed write only costs the next scan a redraw or a search. */
export async function rememberWatch(
  admin: SupabaseClient,
  userId: string,
  name: { brand: string; name: string },
  fields: { picture_path?: string; dial_color?: string | null; estimate?: Estimate },
): Promise<void> {
  const key = memoryKey(name.brand, name.name);
  if (!key) return;
  const { error } = await admin.from("scan_watch_memory").upsert({
    user_id: userId,
    name_key: key,
    brand: name.brand,
    name: name.name,
    ...fields,
    updated_at: new Date().toISOString(),
  }, { onConflict: "user_id,name_key" });
  if (error) logStructured("error", "scan_memory_save_failed", { error: error.message });
}

export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", new Uint8Array(bytes)));
  return Array.from(digest, (b) => b.toString(16).padStart(2, "0")).join("");
}

/** Under the owner's folder, so account deletion already removes it. */
export function scanPhotoPath(userId: string, scanId: string, mime: AllowedImageMime): string {
  return `${userId}/scans/${scanId}.${extensionForMime(mime)}`;
}

export async function saveScanPhoto(
  admin: SupabaseClient,
  path: string,
  bytes: Uint8Array,
  mime: AllowedImageMime,
): Promise<void> {
  const { error } = await admin.storage.from(PHOTO_BUCKET).upload(path, bytes, { contentType: mime });
  if (error) throw new Error(error.message);
}

function isStorageNotFound(error: { message?: string; statusCode?: string | number; status?: number }): boolean {
  const code = Number(error.statusCode ?? error.status);
  return code === 404 || /not[_\s-]?found|no\s*such\s*key/i.test(error.message ?? "");
}

export async function loadScanPhoto(admin: SupabaseClient, scan: ScanRow): Promise<Uint8Array | null> {
  if (!scan.photo_path) return null;
  const { data, error } = await admin.storage.from(PHOTO_BUCKET).download(scan.photo_path);
  if (error) {
    if (isStorageNotFound(error as { message?: string; statusCode?: string | number; status?: number })) return null;
    throw new Error(error.message);
  }
  if (!data) return null;
  const bytes = new Uint8Array(await data.arrayBuffer());
  return await sha256Hex(bytes) === scan.photo_sha256 ? bytes : null;
}

/** The row keeps its path until the file is gone, so a failed delete is retried by the sweep. */
export async function deleteScanPhotos(
  admin: SupabaseClient,
  scans: readonly { id: string; photo_path: string | null }[],
): Promise<number> {
  const paths = scans.flatMap((s) => s.photo_path ? [s.photo_path] : []);
  if (paths.length === 0) return 0;
  const { error } = await admin.storage.from(PHOTO_BUCKET).remove(paths);
  if (error) {
    logStructured("warn", "scan_photo_delete_failed", { count: paths.length, error: error.message });
    return 0;
  }
  await admin.from("watch_scans").update({ photo_path: null, photo_sha256: null })
    .in("id", scans.map((s) => s.id));
  return paths.length;
}

export async function sweepOldScanPhotos(admin: SupabaseClient, limit: number): Promise<number> {
  const { data } = await admin.from("watch_scans").select("id, photo_path")
    .not("photo_path", "is", null)
    .lt("created_at", new Date(Date.now() - PHOTO_MAX_AGE_MS).toISOString())
    .order("created_at").limit(limit);
  return await deleteScanPhotos(admin, data ?? []);
}

/** Keeps the worker alive for work the caller does not wait for, or may stop waiting for. */
export function runInBackground(work: Promise<unknown>): void {
  const runtime = (globalThis as { EdgeRuntime?: { waitUntil(p: Promise<unknown>): void } }).EdgeRuntime;
  const safe = work.catch((e) => {
    logStructured("error", "background_work_failed", { error: e instanceof Error ? e.message : String(e) });
  });
  runtime?.waitUntil(safe);
}
