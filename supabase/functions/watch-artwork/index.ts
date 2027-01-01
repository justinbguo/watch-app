import { aiFailure, artworkConfig, ArtworkConfig, isAccountFailure, keepFailedScanPhotos } from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { drawWatch, lookKey, lookOf, WatchName } from "../_shared/scan/artwork.ts";
import { keepsFailedPhoto } from "../_shared/scan/outcome.ts";
import { Artwork, ArtworkResponse, Look } from "../_shared/scan/types.ts";
import {
  artworkUrl,
  CLAIM_STALE_MINUTES,
  deleteScanPhotos,
  drawableModelIds,
  loadArtwork,
  loadLookArtwork,
  loadModel,
  loadScanPhoto,
  MAX_ARTWORK_ATTEMPTS,
  privateArtworkKey,
  privateArtworkUrl,
  rememberWatch,
  runInBackground,
  saveArtwork,
  savePrivateArtwork,
  ScanRow,
  sweepOldScanPhotos,
} from "../_shared/scan_store.ts";
import { ScanLog, sweepScanLog } from "../_shared/scan_log.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { err, ok, Result } from "../_shared/types.ts";
import { detectImageMimeFromBytes, isUuid } from "../_shared/validation.ts";

type Admin = ReturnType<typeof createAdminClient>;
const NONE: Artwork = { status: "none" };
const SWEEP_SAMPLE_RATE = 0.05;

interface Claim {
  readonly attempt: number;
  readonly call_id: string;
}

function isServiceRole(req: Request): boolean {
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  return service.length > 0 && req.headers.get("authorization") === `Bearer ${service}`;
}

/** The picture's watch: a listed model, or the name read off an unlisted one. */
async function subjectOf(admin: Admin, scan: ScanRow, modelId: string | null) {
  if (scan.match.kind === "unlisted") {
    return { model: scan.match, look: lookOf("", scan.traits), key: privateArtworkKey(scan.id) };
  }
  const model = modelId && await loadModel(admin, modelId);
  if (!model) return null;
  const look = lookOf(model.id, scan.traits);
  return { model, look, key: lookKey(look) };
}

const urlFor = async (admin: Admin, scan: ScanRow, path: string) =>
  scan.match.kind === "unlisted" ? await privateArtworkUrl(admin, path) : artworkUrl(admin, path);

/** The picture no longer needs the photo. A failed scan's photo may wait for the sweep instead. */
async function dropPhoto(admin: Admin, scan: ScanRow): Promise<void> {
  if (!keepsFailedPhoto(scan.traits, scan.match, keepFailedScanPhotos())) await deleteScanPhotos(admin, [scan]);
}

/** Draws, stores and records one claimed picture. Never throws. */
async function draw(
  admin: Admin,
  job: {
    readonly userId: string;
    readonly scan: ScanRow;
    readonly key: string;
    readonly model: WatchName;
    readonly look: Look;
    readonly photo: { readonly mime: string; readonly bytes: Uint8Array };
    readonly claim: Claim;
    readonly config: ArtworkConfig;
    readonly log: ScanLog;
  },
): Promise<Artwork> {
  const { userId, scan, key, model, look, photo, claim, config, log } = job;
  const isPrivate = scan.match.kind === "unlisted";
  const started = performance.now();
  // Matching the attempt keeps a slow worker from overwriting the one that replaced it.
  const finish = (fields: Record<string, unknown>) =>
    admin.from("watch_artworks").update(fields)
      .eq("key", key).eq("attempts", claim.attempt).eq("status", "pending");
  const closeCall = (fields: Record<string, unknown>) =>
    admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields })
      .eq("id", claim.call_id)
      .eq("status", "pending");

  let usd: number | null = null;
  let readyPath: string | null = null;
  try {
    const drawn = await drawWatch({ model, look, photo }, config);
    usd = drawn.usd;
    const path = isPrivate ? `${userId}/artwork/${scan.id}-${claim.attempt}.webp` : `${key}-${claim.attempt}.webp`;
    await (isPrivate ? savePrivateArtwork : saveArtwork)(admin, path, drawn.webp);
    const { error } = await finish({ status: "ready", storage_path: path, cost_usd: usd });
    if (error) throw new Error(error.message);
    readyPath = path;
    log.add("picture", "ok", { attempt: claim.attempt, cost_usd: usd, path }, started);
    if (scan.match.kind === "unlisted" && scan.match.name) {
      // Kept for this collector's later scans of the same name, even after the watch is deleted.
      await rememberWatch(admin, userId, { brand: scan.match.brand, name: scan.match.name }, { picture_path: path });
    }
    await closeCall({ status: "ok", cost_usd: usd });
    await admin.from("events").insert({
      user_id: userId,
      name: "watch_artwork_drawn",
      properties: { model_id: look.model_id || "unlisted", cost_usd: drawn.usd.toFixed(6) },
    });
    await dropPhoto(admin, scan);
    return { status: "ready", key, url: await urlFor(admin, scan, path) };
  } catch (e) {
    const failure = aiFailure(e);
    log.add(readyPath ? "picture_bookkeeping" : "picture", "failed", {
      attempt: claim.attempt, reason: failure.reason, error: failure.detail,
    }, started);
    if (readyPath) {
      // The picture is stored and marked ready; let the next poll sign/serve its URL instead of reporting none.
      await closeCall({ status: "ok", cost_usd: usd });
      logStructured("error", "watch_artwork_post_ready_failed", {
        key,
        attempt: claim.attempt,
        reason: failure.reason,
        detail: failure.detail,
      });
      return { status: "pending", key };
    }
    // No key, no credits or a busy provider says nothing about this look, so it keeps its tries.
    const refund = isAccountFailure(e);
    const attempts = refund ? claim.attempt - 1 : claim.attempt;
    await finish({ status: "failed", error_code: failure.reason, attempts });
    await closeCall({
      status: failure.timedOut ? "timeout" : "error",
      error_code: failure.reason,
      cost_usd: usd ?? failure.costUsd,
    });
    logStructured("error", "watch_artwork_failed", {
      key,
      attempt: claim.attempt,
      reason: failure.reason,
      detail: failure.detail,
    });
    if (refund) return NONE;
    if (claim.attempt < MAX_ARTWORK_ATTEMPTS) return { status: "pending", key };
    await dropPhoto(admin, scan);
    return NONE;
  }
}

async function artworkForScan(
  admin: Admin,
  userId: string,
  scan: ScanRow,
  pickedModelId: string | null,
  log: ScanLog,
): Promise<Result<Artwork>> {
  const none = (reason: string) => {
    log.add("picture", "skipped", { reason });
    return ok(NONE);
  };
  const allowed = drawableModelIds(scan.match);
  if (pickedModelId && !allowed.includes(pickedModelId)) {
    return err({ code: "bad_request", message: "model_id is not one of this scan's options.", status: 400 });
  }
  const chosen = scan.chosen_model_id && allowed.includes(scan.chosen_model_id) ? scan.chosen_model_id : null;
  const modelId = pickedModelId ?? chosen ?? (allowed.length === 1 ? allowed[0]! : null);
  const subject = await subjectOf(admin, scan, modelId);
  if (!subject) return none("no_model");

  const { model, look, key } = subject;
  const row = scan.match.kind === "unlisted" ? await loadArtwork(admin, key) : await loadLookArtwork(admin, look);
  if (row?.status === "ready" && row.storage_path) {
    await dropPhoto(admin, scan);
    return ok({ status: "ready", key: row.key, url: await urlFor(admin, scan, row.storage_path) });
  }
  if (row?.status === "pending" && Date.now() - Date.parse(row.started_at) < CLAIM_STALE_MINUTES * 60_000) {
    return ok({ status: "pending", key });
  }
  if (row && row.attempts >= MAX_ARTWORK_ATTEMPTS) {
    await dropPhoto(admin, scan);
    return none("tries_used_up");
  }

  const config = artworkConfig();
  const bytes = config.openaiKey ? await loadScanPhoto(admin, scan) : null;
  const mime = bytes && detectImageMimeFromBytes(bytes);
  if (!bytes || !mime) return none(config.openaiKey ? "no_saved_photo" : "no_openai_key");

  const { data: claim, error } = await admin.rpc("claim_watch_artwork", {
    p_user_id: userId,
    p_key: key,
    p_look: scan.match.kind === "unlisted" ? { ...look, model_id: null, scan_id: scan.id } : look,
    p_ai_model: config.model,
    p_daily_limit: config.dailyLimit,
    p_stale_after: `${CLAIM_STALE_MINUTES} minutes`,
  });
  if (error) throw new Error(error.message);

  switch (claim.status) {
    case "claimed": {
      const drawing = draw(admin, { userId, scan, key, model, look, photo: { mime, bytes }, claim, config, log });
      // The app may close before the picture is done. It is already paid for, so finish it.
      runInBackground(drawing);
      return ok(await drawing);
    }
    case "ready":
      await dropPhoto(admin, scan);
      return ok({ status: "ready", key, url: await urlFor(admin, scan, claim.storage_path) });
    case "failed":
      await dropPhoto(admin, scan);
      return none("tries_used_up");
    case "pending":
      return ok({ status: "pending", key });
    default:
      logStructured("info", "watch_artwork_capped", { user_id: userId, key });
      return none("capped");
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handlePreflight(req);
  if (preflight) return preflight;

  const requestId = createRequestId(req);
  if (req.method !== "POST") {
    return errorResponse({ code: "method_not_allowed", message: "Use POST.", status: 405 }, requestId);
  }
  const parsed = await parseJsonBody(req, 4096);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);
  const body = parsed.value;
  const admin = createAdminClient();
  let log: ScanLog | undefined;

  try {
    if (isServiceRole(req)) {
      if (body.action !== "sweep") {
        return errorResponse({ code: "bad_request", message: "Unknown action.", status: 400 }, requestId);
      }
      await sweepScanLog(admin);
      return jsonResponse({ deleted_photos: await sweepOldScanPhotos(admin, 1000) }, 200, requestId);
    }

    const auth = await requireUser(req);
    if (!auth.ok) return errorResponse(auth.error, requestId);
    const { userId } = auth.value;
    if (!isUuid(body.scan_id)) {
      return errorResponse({ code: "bad_request", message: "scan_id must be a UUID.", status: 400 }, requestId);
    }
    log = new ScanLog(admin, { functionName: "watch-artwork", requestId, userId });
    log.scanId = body.scan_id;
    const { data: scan, error: scanError } = await admin.from("watch_scans")
      .select("id, traits, match, chosen_model_id, photo_path, photo_sha256")
      .eq("id", body.scan_id).eq("user_id", userId).maybeSingle<ScanRow>();
    if (scanError) throw new Error(scanError.message);
    if (!scan) {
      return errorResponse({ code: "not_found", message: "Scan not found.", status: 404 }, requestId);
    }
    if (Math.random() < SWEEP_SAMPLE_RATE) runInBackground(Promise.all([sweepOldScanPhotos(admin, 20), sweepScanLog(admin)]));

    const pickedModelId = typeof body.model_id === "string" ? body.model_id : null;
    const result = await artworkForScan(admin, userId, scan, pickedModelId, log);
    if (!result.ok) return errorResponse(result.error, requestId);
    const response: ArtworkResponse = { artwork: result.value };
    return jsonResponse(response, 200, requestId);
  } catch (e) {
    log?.add("crash", "failed", { error: e instanceof Error ? e.message : String(e) });
    logStructured("error", "watch_artwork_crashed", {
      request_id: requestId,
      error: e instanceof Error ? e.message : String(e),
    });
    return errorResponse({ code: "internal_error", message: "Could not make the picture.", status: 500 }, requestId);
  } finally {
    if (log) runInBackground(log.flush());
  }
});
