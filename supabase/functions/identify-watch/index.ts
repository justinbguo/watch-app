import { aiFailure, priceAiConfig, readTwice, scanAiConfig } from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { lookKey, lookOf } from "../_shared/scan/artwork.ts";
import { settle } from "../_shared/scan/agree.ts";
import { ebayLookalikes } from "../_shared/scan/ebay.ts";
import { sameBrand } from "../_shared/scan/models.ts";
import { withVersions } from "../_shared/scan/references.ts";
import { Artwork, Match, ScanResponse, Traits } from "../_shared/scan/types.ts";
import {
  artworkState,
  artworkUrl,
  drawableModelIds,
  estimateValue,
  loadArtwork,
  loadBrand,
  loadFoundPrice,
  loadModel,
  loadReference,
  priceSubject,
  privateArtworkKey,
  runInBackground,
  saveScanPhoto,
  scanPhotoPath,
  sha256Hex,
  sweepOldScanPhotos,
} from "../_shared/scan_store.ts";
import { AuthenticatedContext, createAdminClient, requireUser } from "../_shared/supabase.ts";
import { ApiError, err, ok, Result } from "../_shared/types.ts";
import {
  AllowedImageMime,
  BUCKET_LIMITS,
  decodeValidatedBase64Image,
  detectImageMimeFromBytes,
  isDrawableMime,
  parseOcrText,
} from "../_shared/validation.ts";

const MAX_REQUEST_BODY_BYTES = 14 * 1024 * 1024; // 10 MiB image in base64 (~13.3 MiB)

type Admin = ReturnType<typeof createAdminClient>;
interface Photo {
  readonly bytes: Uint8Array;
  readonly mime: AllowedImageMime;
}

const fail = (code: ApiError["code"], message: string, status: number): Result<never> =>
  err({ code, message, status });

async function loadPhoto(admin: Admin, userId: string, body: Record<string, unknown>): Promise<Result<Photo>> {
  const maxBytes = BUCKET_LIMITS["watch-photos"];
  if (typeof body.image_base64 === "string" && body.image_base64.length > 0) {
    return decodeValidatedBase64Image(body.image_base64, maxBytes);
  }
  const path = typeof body.storage_path === "string" ? body.storage_path.trim() : "";
  if (!path) return fail("bad_request", "Provide sample_id, image_base64, or storage_path.", 400);
  if (!path.startsWith(`${userId}/`)) {
    return fail("forbidden", "storage_path must belong to the authenticated user.", 403);
  }
  const { data: blob } = await admin.storage.from("watch-photos").download(path);
  if (!blob) return fail("not_found", "Watch photo not found in storage.", 404);
  if (blob.size > maxBytes) return fail("payload_too_large", "Photo exceeds 10 MiB limit.", 413);
  const bytes = new Uint8Array(await blob.arrayBuffer());
  const mime = detectImageMimeFromBytes(bytes);
  if (!mime) return fail("bad_request", "Stored file is not a valid supported image.", 400);
  return ok({ bytes, mime });
}

async function artworkFor(
  admin: Admin, scanId: string, match: Match, traits: Traits, canDraw: boolean,
): Promise<Artwork> {
  if (match.kind === "unlisted" && canDraw) return { status: "pending", key: privateArtworkKey(scanId) };
  if (match.kind !== "sure") return { status: "none" };
  const key = lookKey(lookOf(match.model.id, traits));
  return artworkState(await loadArtwork(admin, key), key, canDraw, (path) => artworkUrl(admin, path));
}

/** Null when the options are different models: the price waits for the person's pick. */
async function estimateFor(admin: Admin, match: Match, traits: Traits) {
  const ids = drawableModelIds(match);
  if (ids.length > 1) return null;
  const model = match.kind === "sure" ? match.model : ids[0] ? await loadModel(admin, ids[0]) : null;
  const subject = priceSubject(match, traits, model, null);
  const found = subject && await loadFoundPrice(admin, subject);
  // Our list holds one or two versions of a model, so with eBay on the app asks watch-price for the wider range.
  if (found || !model || priceAiConfig().ebay) return found;
  return await estimateValue(admin, model.id, { traits });
}

/** Saves the scan, and a copy of the photo only when a picture may still be drawn from it. */
async function saveScan(
  admin: Admin,
  userId: string,
  scan: { id: string; traits: Traits; match: Match; modelUsed: string; photo: Photo | null },
): Promise<void> {
  const { id } = scan;
  const photo = scan.photo;
  // The row names the file before the file exists, so a crash never leaves an untracked photo.
  const { error } = await admin.from("watch_scans").insert({
    id,
    user_id: userId,
    traits: scan.traits,
    match: scan.match,
    model_used: scan.modelUsed,
    photo_path: photo ? scanPhotoPath(userId, id, photo.mime) : null,
    photo_sha256: photo ? await sha256Hex(photo.bytes) : null,
  });
  if (error) throw new Error(error.message);
  if (photo) {
    try {
      await saveScanPhoto(admin, scanPhotoPath(userId, id, photo.mime), photo.bytes, photo.mime);
    } catch (e) {
      // The answer matters more than the picture, which then never starts.
      logStructured("error", "scan_photo_save_failed", { scan_id: id, error: String(e) });
    }
  }
}

function identifiedEvent(userId: string, match: Match, source: string) {
  const named = match.kind === "sure"
    ? { brand: match.model.brand, model: match.model.name }
    : match.kind === "unlisted"
    ? { brand: match.brand, model: match.name }
    : {};
  return {
    user_id: userId,
    name: "watch_identified",
    properties: { match: match.kind, source, ...named },
  };
}

/** The app's demo watches. No AI call and no quota. */
async function scanSample(admin: Admin, user: AuthenticatedContext, sampleId: string): Promise<Result<ScanResponse>> {
  const reference = await loadReference(admin, sampleId);
  const model = reference && await loadModel(admin, reference.model_id);
  if (!reference || !model) return fail("not_found", "Unknown sample_id.", 404);

  const traits: Traits = {
    brand: model.brand,
    model_family: model.name,
    variant: "",
    dial_color: reference.dial_color,
    bezel_type: "unknown",
    bezel_color: "unknown",
    complications: [],
    case_shape: "unknown",
    case_material: reference.case_material,
    strap_type: "unknown",
    visible_dial_text: [],
    optional_candidate_refs: [reference.reference],
  };
  const match: Match = { kind: "sure", model, refine: [] };
  const modelUsed = "catalog-sample";
  const { data: summary } = await user.userClient.rpc("get_my_entitlement_summary");
  await admin.from("events").insert(identifiedEvent(user.userId, match, "sample"));
  const scanId = crypto.randomUUID();
  await saveScan(admin, user.userId, { id: scanId, traits, match, modelUsed, photo: null });
  return ok({
    scan_id: scanId,
    match,
    traits,
    estimate: await estimateValue(admin, model.id, { referenceId: reference.id }),
    artwork: await artworkFor(admin, scanId, match, traits, false),
    model_used: modelUsed,
    quota_remaining_24h: Number(summary?.ai_scans_remaining_24h ?? 0),
  });
}

async function scanPhoto(
  admin: Admin,
  userId: string,
  photo: Photo,
  ocr: readonly string[],
  requestId: string,
): Promise<Result<ScanResponse>> {
  const config = scanAiConfig();
  // Atomically reserve a 24h AI scan slot under a per-user advisory lock.
  const { data: slot, error: slotError } = await admin.rpc("reserve_ai_scan_slot", {
    p_user_id: userId,
    p_provider: "pending",
    p_model: config.strongModel,
  });
  if (slotError || !slot) return fail("internal_error", "Could not reserve AI scan quota.", 500);
  if (slot.reason === "budget") {
    logStructured("error", "ai_budget_spent", { request_id: requestId });
    return fail("scans_paused", "Watch scanning is paused for today. Try again tomorrow.", 503);
  }
  if (!slot.allowed) {
    return err({
      code: "rate_limited",
      message: `Daily AI identification limit (${slot.limit_24h}) reached.`,
      status: 429,
      details: { limit_24h: slot.limit_24h, remaining_24h: 0 },
    });
  }

  const started = performance.now();
  // Only 'ok' and fresh 'pending' rows count, so a failure here gives the scan back.
  const closeCall = async (fields: Record<string, unknown>) => {
    const { error } = await admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields })
      .eq("id", slot.call_id);
    if (error) logStructured("error", "ai_call_update_failed", { request_id: requestId, error: error.message });
  };

  let read;
  // Runs beside the reading, so it adds no wait in the usual case.
  const searching = ebayLookalikes(photo.bytes, priceAiConfig().ebay);
  try {
    read = await readTwice(photo, ocr, config);
  } catch (e) {
    const failure = aiFailure(e);
    await closeCall({
      status: failure.timedOut ? "timeout" : "error",
      error_code: failure.reason,
      cost_usd: failure.costUsd,
    });
    logStructured("error", "identify_watch_failed", {
      request_id: requestId,
      user_id: userId,
      reason: failure.reason,
      detail: failure.detail,
    });
    return failure.timedOut
      ? fail("upstream_error", "Reading the watch took too long. Try again.", 504)
      : fail("upstream_error", "Watch scanning is unavailable right now. Try again later.", 503);
  }

  const cost = {
    provider: read.provider,
    model: read.model,
    fallback_used: read.fallbackUsed,
    input_tokens: read.input_tokens,
    output_tokens: read.output_tokens,
    cost_usd: read.usd,
  };
  try {
    const seenBrand = read.strong.brand || (read.second?.brand ?? "");
    const { models, references } = await loadBrand(admin, (brand) => sameBrand(brand, seenBrand));
    const { match: settled, traits } = settle(read.strong, read.second, models, references);
    const lookalikes = await searching;
    const match = withVersions(settled, traits, models, references, lookalikes);
    if (match.kind === "unlisted" && match.name) {
      const { error } = await admin.rpc("queue_unlisted_model", { p_brand: match.brand, p_name: match.name });
      if (error) logStructured("error", "review_queue_failed", { request_id: requestId, error: error.message });
    }

    const canDraw = Boolean(config.openaiKey) && isDrawableMime(photo.mime);
    const scanId = crypto.randomUUID();
    const artwork = await artworkFor(admin, scanId, match, traits, canDraw);
    const keepPhoto = canDraw && (match.kind === "choose" || artwork.status === "pending");
    await saveScan(admin, userId, {
      id: scanId, traits, match, modelUsed: read.model, photo: keepPhoto ? photo : null,
    });
    const response: ScanResponse = {
      scan_id: scanId,
      match,
      traits,
      estimate: await estimateFor(admin, match, traits),
      artwork,
      model_used: read.model,
      quota_remaining_24h: Number(slot.remaining_24h ?? 0),
    };

    await closeCall({ ...cost, status: "ok" });
    await admin.from("events").insert([
      {
        user_id: userId,
        name: "ai_call",
        properties: {
          provider: read.provider,
          model: read.model,
          fallback_used: String(read.fallbackUsed),
          latency_ms: String(Math.round(performance.now() - started)),
          cost_usd: read.usd.toFixed(6),
        },
      },
      identifiedEvent(userId, match, "photo"),
      {
        user_id: userId,
        name: "watch_versions_suggested",
        properties: {
          versions: String("refine" in match ? match.refine?.length ?? 0 : 0),
          lookalikes: String(lookalikes.length),
        },
      },
    ]);
    return ok(response);
  } catch (e) {
    await closeCall({ ...cost, status: "error", error_code: "save_failed" });
    throw e;
  }
}

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handlePreflight(req);
  if (preflight) return preflight;

  const requestId = createRequestId(req);
  if (req.method !== "POST") {
    return errorResponse({ code: "method_not_allowed", message: "Use POST.", status: 405 }, requestId);
  }

  const auth = await requireUser(req);
  if (!auth.ok) return errorResponse(auth.error, requestId);
  const parsed = await parseJsonBody(req, MAX_REQUEST_BODY_BYTES);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);

  const body = parsed.value;
  const { userId } = auth.value;
  const admin = createAdminClient();
  runInBackground(sweepOldScanPhotos(admin, 20));

  try {
    const sampleId = typeof body.sample_id === "string" ? body.sample_id.trim() : "";
    let result: Result<ScanResponse>;
    if (sampleId) {
      result = await scanSample(admin, auth.value, sampleId);
    } else {
      // Image checks come before the quota, so a bad file never costs a scan.
      const photo = await loadPhoto(admin, userId, body);
      result = photo.ok
        ? await scanPhoto(admin, userId, photo.value, parseOcrText(body.ocr_text), requestId)
        : photo;
    }
    return result.ok ? jsonResponse(result.value, 200, requestId) : errorResponse(result.error, requestId);
  } catch (e) {
    logStructured("error", "identify_watch_crashed", {
      request_id: requestId,
      user_id: userId,
      error: e instanceof Error ? e.message : String(e),
    });
    return errorResponse({ code: "internal_error", message: "Could not save the scan.", status: 500 }, requestId);
  }
});
