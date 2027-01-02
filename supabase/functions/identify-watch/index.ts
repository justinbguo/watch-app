import {
  aiFailure, keepFailedScanPhotos, lookupConfig, readPhoto, type ScanAiConfig, scanAiConfig, type ScanReading,
  textSearchConfig,
} from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { lookKey, lookOf } from "../_shared/scan/artwork.ts";
import {
  answersFit, BACK_QUESTION, type FollowUpAnswer, type FollowUpTalk, isTyped, needsClues, nextQuestion, parseAnswers,
  shouldAsk, strongerMatch,
} from "../_shared/scan/follow_up.ts";
import {
  brandFromPages, canSearch, confirmedOnPages, foundOnPages, hasLeads, LOOKUP_USD, lookupGate, searchByPhoto, showsWatch,
} from "../_shared/scan/lookup.ts";
import { matchModel, matchCaseback } from "../_shared/scan/match.ts";
import { keepsFailedPhoto, nameFailure } from "../_shared/scan/outcome.ts";
import { runPipeline } from "../_shared/scan/pipeline.ts";
import { matchRationale } from "../_shared/scan/rationale.ts";
import { type WatchFact } from "../_shared/scan/watch_fact.ts";
import type { CasebackPhoto, PhotoPages } from "../_shared/scan/read.ts";
import { cluesFrom, searchByText } from "../_shared/scan/text_search.ts";
import { Artwork, CanonicalModel, FollowUpQuestion, Match, ScanResponse, Traits } from "../_shared/scan/types.ts";
import {
  addEvidence,
  artworkState,
  artworkUrl,
  loadLookArtwork,
  loadCandidates,
  loadFollowUpScan,
  loadMemory,
  loadModelReferenceValues,
  privateArtworkKey,
  privateArtworkUrl,
  runInBackground,
  saveFollowUp,
  saveScanPhoto,
  type ScanEvidence,
  scanPhotoPath,
  sha256Hex,
  sweepOldScanPhotos,
  type WatchMemory,
} from "../_shared/scan_store.ts";
import { resolveScanFact } from "../_shared/watch_facts.ts";
import { ScanLog, sweepScanLog } from "../_shared/scan_log.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { ApiError, err, ok, Result } from "../_shared/types.ts";
import {
  AllowedImageMime,
  decodeScanPhotos,
  BUCKET_LIMITS,
  decodeValidatedBase64Image,
  isDrawableMime,
  isUuid,
  parseOcrText,
} from "../_shared/validation.ts";

const MAX_REQUEST_BODY_BYTES = 28 * 1024 * 1024; // Two individually validated 10 MiB images in base64 plus OCR
const SWEEP_SAMPLE_RATE = 0.05;
/** Below this, a name that came with text search results is treated as a guess. */
const MIN_SEARCHED_NAME = 0.5;

type Admin = ReturnType<typeof createAdminClient>;
interface Photo {
  readonly bytes: Uint8Array;
  readonly mime: AllowedImageMime;
}

const fail = (code: ApiError["code"], message: string, status: number): Result<never> =>
  err({ code, message, status });

async function artworkFor(
  admin: Admin, scanId: string, match: Match, traits: Traits, canDraw: boolean,
  memoryLoad: Promise<WatchMemory | null>,
): Promise<Artwork> {
  if (match.kind === "unlisted") {
    // The collector's own picture of this name is shown again, so a rescan draws nothing new.
    const memory = await memoryLoad;
    if (memory?.picture_path) {
      return { status: "ready", key: privateArtworkKey(scanId), url: await privateArtworkUrl(admin, memory.picture_path) };
    }
    return canDraw ? { status: "pending", key: privateArtworkKey(scanId) } : { status: "none" };
  }
  if (match.kind !== "sure") return { status: "none" };
  const look = lookOf(match.model.id, traits);
  const row = await loadLookArtwork(admin, look);
  return artworkState(row, row?.key ?? lookKey(look), canDraw, (path) => artworkUrl(admin, path));
}

/**
 * skipped: no watch in photo, or search is off.
 * capped: this month's searches or today's budget are used up.
 * confirmed: the pages confirmed the first read, so no second read ran.
 * brand_only: the second read added a brand the first one lacked, but no model.
 */
type LookupResult = "skipped" | "capped" | "failed" | "no_pages" | "confirmed" | "kept" | "brand_only" | "replaced";
type WebLookup =
  | { readonly status: "skipped" | "capped" | "failed" }
  | { readonly status: "ok"; readonly pages: PhotoPages };
interface Named {
  readonly read: ScanReading;
  readonly match: Match;
  readonly lookup: LookupResult;
  readonly pages?: PhotoPages;
  /** What the second read said, kept or not. */
  readonly secondMatch?: Match;
}

const readDetail = (r: ScanReading) => ({
  traits: r.traits, evidence: r.evidence, missing: r.missing, name_confidence: r.name_confidence, score_missing: r.is_score_missing,
  model: r.model, fallback_used: r.fallbackUsed, cost_usd: r.usd,
});

/** Starts reverse image search in parallel with the first read. Never throws. */
async function startWebLookup(
  admin: Admin, userId: string, photo: Photo, requestId: string, log: ScanLog,
): Promise<WebLookup> {
  const config = lookupConfig();
  if (!config || !canSearch(photo)) {
    log.add("image_search", "skipped", { reason: config ? "cannot_search" : "no_google_key" });
    return { status: "skipped" };
  }
  const { data: callId, error } = await admin.rpc("reserve_web_lookup", { p_user_id: userId });
  if (error) {
    logStructured("error", "web_lookup_reserve_failed", { request_id: requestId, error: error.message });
    log.add("image_search", "failed", { reason: "reserve_failed", error: error.message });
    return { status: "failed" };
  }
  if (!callId) {
    log.add("image_search", "skipped", { reason: "capped" });
    return { status: "capped" };
  }

  const started = performance.now();
  const closeLookup = async (fields: Record<string, unknown>) => {
    const { error } = await admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields }).eq("id", callId);
    if (error) logStructured("error", "ai_call_update_failed", { request_id: requestId, error: error.message });
  };
  try {
    const pages = await searchByPhoto(photo, config);
    runInBackground(closeLookup({ status: "ok", cost_usd: LOOKUP_USD }));
    log.add("image_search", "ok", { same: pages.same, similar: pages.similar }, started);
    return { status: "ok", pages };
  } catch (e) {
    const failure = aiFailure(e);
    runInBackground(closeLookup({
      status: failure.timedOut ? "timeout" : "error",
      error_code: failure.reason,
      cost_usd: failure.costUsd,
    }));
    log.add("image_search", "failed", { reason: failure.reason, error: failure.detail }, started);
    logStructured("error", "web_lookup_failed", {
      request_id: requestId, reason: failure.reason, detail: failure.detail,
    });
    return { status: "failed" };
  }
}

type SecondLookSlot =
  | { readonly status: "ok"; readonly callId: string }
  | { readonly status: "capped" | "failed" };

/**
 * Uses the web lookup to confirm the first read or run a second read with the page titles.
 * The second read reserves its own spend-cap row. Never throws: without a better name on the
 * pages, the first reading stands.
 */
async function nameFromWeb(
  admin: Admin, lookupLoad: Promise<WebLookup>, photo: Photo, ocr: readonly string[], ai: ScanAiConfig, first: ScanReading,
  match: Match, models: readonly CanonicalModel[], requestId: string,
  reserveLook: () => Promise<SecondLookSlot>,
  closeLook: (callId: string, fields: Record<string, unknown>) => Promise<void>, log: ScanLog,
  caseback?: CasebackPhoto,
): Promise<Named> {
  if (!showsWatch(first.traits)) return { read: first, match, lookup: "skipped" };
  const found = await lookupLoad;
  if (found.status !== "ok") return { read: first, match, lookup: found.status };
  const { pages } = found;
  if (!hasLeads(first.traits.brand, pages)) {
    log.add("second_read", "skipped", { reason: "no_leads" });
    return { read: first, match, lookup: "no_pages", pages };
  }
  if (confirmedOnPages(first.traits, match, pages, models)) {
    return { read: first, match, lookup: "confirmed", pages };
  }

  const slot = await reserveLook();
  if (slot.status !== "ok") {
    log.add("second_read", slot.status === "capped" ? "skipped" : "failed", { reason: slot.status });
    return { read: first, match, lookup: slot.status, pages };
  }

  const started = performance.now();
  try {
    const second = await readPhoto(photo, ocr, { ...ai, model: first.model }, pages, undefined, caseback);
    await closeLook(slot.callId, {
      status: "ok",
      provider: second.provider,
      model: second.model,
      fallback_used: second.fallbackUsed,
      input_tokens: second.input_tokens,
      output_tokens: second.output_tokens,
      cost_usd: second.usd,
      latency_ms: Math.round(performance.now() - started),
    });
    // Both looks belong to one scan, so the answer holds the cost of both.
    const spent = {
      usd: first.usd + second.usd,
      input_tokens: first.input_tokens + second.input_tokens,
      output_tokens: first.output_tokens + second.output_tokens,
      fallbackUsed: first.fallbackUsed || second.fallbackUsed,
    };
    const candidates = await loadCandidates(admin, referenceCandidates(second));
    const secondMatch = matchCaseback(second.traits, candidates.models, candidates.references,
      second.caseback_reference ?? "", caseback?.ocr ?? [], caseback ? second.photos_consistent : true).match;
    log.add("second_read", "ok", { ...readDetail(second), match: secondMatch }, started);
    if (caseback && second.photos_consistent === false) {
      return { read: { ...second, ...spent }, match: secondMatch, lookup: "replaced", pages, secondMatch };
    }
    if (foundOnPages(second.traits, pages, secondMatch, candidates.models)) {
      return { read: { ...first, ...second, ...spent }, match: secondMatch, lookup: "replaced", pages, secondMatch };
    }
    const branded = brandFromPages(first.traits, second.traits, pages, models);
    if (branded) {
      const brandedRead = { ...first, ...second, ...spent, traits: branded };
      const next = await loadCandidates(admin, referenceCandidates(brandedRead));
      return { read: brandedRead, match: matchCaseback(branded, next.models, next.references,
        second.caseback_reference ?? "", caseback?.ocr ?? [], caseback ? second.photos_consistent : true).match,
        lookup: "brand_only", pages, secondMatch };
    }
    return { read: { ...first, ...spent }, match, lookup: "kept", pages, secondMatch };
  } catch (e) {
    const failure = aiFailure(e);
    await closeLook(slot.callId, {
      status: failure.timedOut ? "timeout" : "error",
      error_code: failure.reason,
      cost_usd: failure.costUsd,
      latency_ms: Math.round(performance.now() - started),
    });
    log.add("second_read", "failed", { reason: failure.reason, error: failure.detail }, started);
    logStructured("error", "second_look_failed", { request_id: requestId, reason: failure.reason, detail: failure.detail });
    // A call that may have been billed counts as much as the first one did.
    return { read: { ...first, usd: first.usd + (failure.costUsd ?? first.usd) }, match, lookup: "failed", pages };
  }
}

/** Closes one `look` row of ai_calls. */
const closeLookRow = async (admin: Admin, callId: string, fields: Record<string, unknown>, requestId: string) => {
  const { error } = await admin.from("ai_calls").update(fields).eq("id", callId);
  if (error) logStructured("error", "ai_call_update_failed", { request_id: requestId, error: error.message });
};

/** Titles of pages that hold the words on the watch. Undefined when none could help. Never throws. */
async function searchWords(
  admin: Admin, userId: string, traits: Traits, typed: readonly FollowUpAnswer[], requestId: string, log: ScanLog,
): Promise<PhotoPages | undefined> {
  const config = textSearchConfig(), clues = cluesFrom(traits, typed);
  if (!config || !clues) {
    log.add("text_search", "skipped", { reason: config ? "no_words" : "no_openai_key" });
    return undefined;
  }
  const { data: callId, error } = await admin.rpc("reserve_ai_second_look", { p_user_id: userId });
  if (error || !callId) {
    log.add("text_search", error ? "failed" : "skipped", { reason: error ? "reserve_failed" : "capped" });
    return undefined;
  }
  const started = performance.now();
  const close = (fields: Record<string, unknown>) =>
    closeLookRow(admin, callId, { provider: "openai", model: config.model, latency_ms: Math.round(performance.now() - started), ...fields }, requestId);
  try {
    const { titles, usd } = await searchByText(clues, config);
    runInBackground(close({ status: "ok", cost_usd: usd }));
    const pages: PhotoPages = { same: [], similar: [], text: titles };
    const isUseful = hasLeads(traits.brand, pages);
    log.add("text_search", "ok", { clues, titles, is_useful: isUseful, cost_usd: usd }, started);
    return isUseful ? pages : undefined;
  } catch (e) {
    const failure = aiFailure(e);
    runInBackground(close({
      status: failure.timedOut ? "timeout" : "error", error_code: failure.reason, cost_usd: failure.costUsd,
    }));
    log.add("text_search", "failed", { clues, reason: failure.reason, error: failure.detail }, started);
    return undefined;
  }
}

/** Saves the scan, and a copy of the photo when a picture may be drawn from it or a failure is worth a look. True when the photo was stored. */
async function saveScan(
  admin: Admin,
  userId: string,
  scan: { id: string; traits: Traits; match: Match; modelUsed: string; photo: Photo | null; sourceHash: string },
): Promise<boolean> {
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
    photo_sha256: photo ? scan.sourceHash : null,
    keeps_failed_photo: keepFailedScanPhotos(),
    source_sha256: scan.sourceHash,
  });
  if (error) throw new Error(error.message);
  if (photo) {
    try {
      await saveScanPhoto(admin, scanPhotoPath(userId, id, photo.mime), photo.bytes, photo.mime);
      return true;
    } catch (e) {
      // The answer matters more than the picture, which then never starts.
      logStructured("error", "scan_photo_save_failed", { scan_id: id, error: String(e) });
    }
  }
  return false;
}

function identifiedEvent(userId: string, match: Match) {
  const named = match.kind === "sure"
    ? { brand: match.model.brand, model: match.model.name }
    : match.kind === "unlisted"
    ? { brand: match.brand, model: match.name }
    : {};
  return {
    user_id: userId,
    name: "watch_identified",
    properties: { match: match.kind, source: "photo", ...named },
  };
}

/** Include the observed number in the database lookup without turning it into a guess. */
function referenceCandidates(read: ScanReading): Traits {
  return { ...read.traits, optional_candidate_refs: [...new Set([
    read.caseback_reference ?? "", ...read.traits.optional_candidate_refs,
  ].filter(Boolean))] };
}

async function scanPhoto(
  admin: Admin,
  userId: string,
  photo: Photo,
  ocr: readonly string[],
  requestId: string,
  log: ScanLog,
  caseback?: CasebackPhoto,
): Promise<Result<ScanResponse>> {
  const scanId = crypto.randomUUID();
  log.scanId = scanId;
  const config = scanAiConfig();
  // Atomically reserve a 24h AI scan slot under a per-user advisory lock.
  const { data: slot, error: slotError } = await admin.rpc("reserve_ai_scan_slot", {
    p_user_id: userId,
    p_provider: "pending",
    p_model: config.model,
  });
  log.add("quota", slotError || !slot?.allowed ? "failed" : "ok", slotError ? { error: slotError.message } : {
    reason: slot?.reason, remaining_24h: slot?.remaining_24h, limit_24h: slot?.limit_24h,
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

  let read: ScanReading;
  try {
    read = await readPhoto(photo, ocr, config, undefined, undefined, caseback);
    log.add("first_read", "ok", readDetail(read), started);
  } catch (e) {
    const failure = aiFailure(e);
    log.add("first_read", "failed", { reason: failure.reason, error: failure.detail }, started);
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

  const costOf = (r: ScanReading) => ({
    provider: r.provider,
    model: r.model,
    fallback_used: r.fallbackUsed,
    input_tokens: r.input_tokens,
    output_tokens: r.output_tokens,
    cost_usd: r.usd,
  });
  const firstConfidence = read.name_confidence;
  const firstRead = read;
  try {
    const allOcr = caseback ? [...ocr, ...caseback.ocr] : ocr;
    const { models, references } = await loadCandidates(admin, referenceCandidates(read));
    const firstMatch = matchCaseback(read.traits, models, references,
      read.caseback_reference ?? "", caseback?.ocr ?? [], caseback ? read.photos_consistent : true).match;
    const siblingValues = firstMatch.kind === "sure"
      ? await loadModelReferenceValues(admin, firstMatch.model.id)
      : [];
    const gate = lookupGate(photo, read.traits, firstMatch, siblingValues);
    log.add("first_match", "ok", { match: firstMatch, models_checked: models.length, references_checked: references.length });
    log.add("search_gate", gate.run ? "ok" : "skipped", { reason: gate.reason });
    const reserveLook = async (): Promise<SecondLookSlot> => {
      const { data: callId, error } = await admin.rpc("reserve_ai_second_look", { p_user_id: userId });
      if (error) {
        logStructured("error", "second_look_reserve_failed", { request_id: requestId, error: error.message });
        return { status: "failed" };
      }
      return callId ? { status: "ok", callId } : { status: "capped" };
    };
    const closeLook = async (callId: string, fields: Record<string, unknown>) => {
      const { error } = await admin.from("ai_calls").update(fields).eq("id", callId);
      if (error) logStructured("error", "ai_call_update_failed", { request_id: requestId, error: error.message });
    };
    let named: Named;
    if (!gate.run || (caseback && read.photos_consistent === false)) {
      named = { read, match: firstMatch, lookup: "skipped" };
    } else {
      const lookupLoad = startWebLookup(admin, userId, photo, requestId, log);
      runInBackground(lookupLoad);
      named = await nameFromWeb(
        admin, lookupLoad, photo, ocr, config, read, firstMatch, models, requestId, reserveLook, closeLook, log, caseback,
      );
    }
    read = named.read;
    const { traits } = read;
    const finalCandidates = (named.lookup === "replaced" || named.lookup === "brand_only")
      ? await loadCandidates(admin, referenceCandidates(read)) : { models, references };
    const resolved = matchCaseback(traits, finalCandidates.models, finalCandidates.references,
      read.caseback_reference ?? "", caseback?.ocr ?? [], caseback ? read.photos_consistent : true);
    const { match, reference: observedReference } = resolved;
    const finalValues = match.kind === "sure" && (firstMatch.kind !== "sure" || firstMatch.model.id !== match.model.id)
      ? await loadModelReferenceValues(admin, match.model.id) : siblingValues;
    const finished = runPipeline(traits, finalCandidates.models, finalCandidates.references, finalValues, allOcr);
    if (match.kind === "unlisted" && match.name) {
      runInBackground((async () => {
        const { error } = await admin.rpc("queue_unlisted_model", { p_brand: match.brand, p_name: match.name });
        if (error) logStructured("error", "review_queue_failed", { request_id: requestId, error: error.message });
      })());
    }

    const canDraw = Boolean(config.openaiKey) && isDrawableMime(photo.mime);
    const memoryLoad = match.kind === "unlisted" && match.name
      ? loadMemory(admin, userId, match)
      : Promise.resolve(null);
    memoryLoad.catch(() => {});
    let isPhotoKept = false;
    const save = async () => {
      const artwork = await artworkFor(admin, scanId, match, traits, canDraw, memoryLoad);
      const keepPhoto = (canDraw && (match.kind === "choose" || artwork.status === "pending")) ||
        keepsFailedPhoto(traits, match, keepFailedScanPhotos());
      isPhotoKept = await saveScan(admin, userId, {
        id: scanId, traits, match, modelUsed: read.model, photo: keepPhoto ? photo : null,
        sourceHash: await sha256Hex(photo.bytes),
      });
      return artwork;
    };
    const [artwork, funFact] = await Promise.all([
      save(),
      resolveScanFact(admin, userId, match, read.watch_fact, { ...config, model: read.model }),
    ]);
    const response: ScanResponse = {
      scan_id: scanId, match, traits, estimate: null, artwork,
      model_used: read.model,
      quota_remaining_24h: Number(slot.remaining_24h ?? 0),
      needs_caseback: !observedReference && finished.needsCaseback,
      observed_reference: observedReference ?? undefined,
      can_follow_up: shouldAsk(match, read.name_confidence, 0, showsWatch(read.traits)),
      modified: finished.evidence.modified,
      aftermarket: finished.evidence.aftermarket,
      homage: finished.evidence.homage,
      rationale: match.kind === "sure" ? matchRationale(traits) : undefined,
      fun_fact: funFact,
    };

    const failure = nameFailure(traits, match);
    const { pages, lookup, secondMatch } = named;
    log.add("result", failure ? "failed" : "ok", {
      ...(failure && { reason: failure }), match, lookup, picture: artwork.status, photo_saved: isPhotoKept,
      keep_failed_photos: keepFailedScanPhotos(),
      value_cents: null, can_follow_up: response.can_follow_up,
    });
    if (pages) {
      const detail = { before: firstMatch, read: secondMatch ?? firstMatch, kept: match, model_used: read.model, lookup, pages };
      runInBackground(addEvidence(admin, userId, scanId, [{ kind: "match", detail }]).catch((e) =>
        logStructured("error", "scan_evidence_failed", { request_id: requestId, scan_id: scanId, error: String(e) })
      ));
    }
    // The person does not wait for our own records.
    runInBackground(Promise.all([
      // The first row holds the first read. A second look has its own `look` row.
      closeCall({ ...costOf(firstRead), status: "ok" }),
      admin.from("events").insert([
        {
          user_id: userId,
          name: "ai_call",
          properties: {
            provider: read.provider,
            model: read.model,
            fallback_used: String(read.fallbackUsed),
            latency_ms: String(Math.round(performance.now() - started)),
            cost_usd: read.usd.toFixed(6),
            name_confidence: firstConfidence.toFixed(2),
            final_confidence: read.name_confidence.toFixed(2),
            lookup,
            score_missing: String(read.is_score_missing),
            ...(failure && { failure }),
            has_caseback: String(Boolean(caseback)),
          },
        },
        identifiedEvent(userId, match),
      ]),
    ]));
    return ok(response);
  } catch (e) {
    await closeCall({ ...costOf(firstRead), status: "error", error_code: "save_failed" });
    throw e;
  }
}

/** One more read once the back has given something to search for. Undefined when it could not run. Never throws. */
async function readAgain(
  admin: Admin, userId: string, photo: Photo, ocr: readonly string[], config: ScanAiConfig, pages: PhotoPages,
  talk: FollowUpTalk, requestId: string, log: ScanLog,
): Promise<ScanReading | undefined> {
  const { data: callId, error } = await admin.rpc("reserve_ai_second_look", { p_user_id: userId });
  if (error || !callId) {
    log.add("second_read", error ? "failed" : "skipped", { reason: error ? "reserve_failed" : "capped" });
    return undefined;
  }
  const started = performance.now();
  const close = (fields: Record<string, unknown>) =>
    closeLookRow(admin, callId, { latency_ms: Math.round(performance.now() - started), ...fields }, requestId);
  try {
    const read = await readPhoto(photo, ocr, config, pages, talk);
    runInBackground(close({
      status: "ok", provider: read.provider, model: read.model, fallback_used: read.fallbackUsed,
      input_tokens: read.input_tokens, output_tokens: read.output_tokens, cost_usd: read.usd,
    }));
    log.add("second_read", "ok", readDetail(read), started);
    return read;
  } catch (e) {
    const failure = aiFailure(e);
    runInBackground(close({
      status: failure.timedOut ? "timeout" : "error", error_code: failure.reason, cost_usd: failure.costUsd,
    }));
    log.add("second_read", "failed", { reason: failure.reason, error: failure.detail }, started);
    return undefined;
  }
}

async function followUpResponse(
  admin: Admin, userId: string, scanId: string, now: { match: Match; traits: Traits; model_used: string },
  ocr: readonly string[], canDraw: boolean, question: FollowUpQuestion | undefined, watchFact?: WatchFact,
): Promise<ScanResponse> {
  const { match, traits } = now;
  const memoryLoad = match.kind === "unlisted" && match.name ? loadMemory(admin, userId, match) : Promise.resolve(null);
  memoryLoad.catch(() => {});
  const [{ models, references }, siblingValues] = await Promise.all([
    loadCandidates(admin, traits), match.kind === "sure" ? loadModelReferenceValues(admin, match.model.id) : [],
  ]);
  const finished = runPipeline(traits, models, references, siblingValues, ocr);
  const [artwork, funFact] = await Promise.all([
    artworkFor(admin, scanId, match, traits, canDraw, memoryLoad),
    resolveScanFact(admin, userId, match, watchFact, { ...scanAiConfig(), model: now.model_used }),
  ]);
  return {
    scan_id: scanId, match, traits, estimate: null, artwork,
    model_used: now.model_used,
    // A follow-up uses no scans, and the app already knows how many are left.
    quota_remaining_24h: 0,
    needs_caseback: finished.needsCaseback,
    can_follow_up: question !== undefined,
    question,
    modified: finished.evidence.modified,
    aftermarket: finished.evidence.aftermarket,
    homage: finished.evidence.homage,
    rationale: match.kind === "sure" ? matchRationale(traits) : undefined,
    fun_fact: funFact,
  };
}

/**
 * Reads the same photo again with the person's answers, then asks the next question or none.
 * The app keeps the answer it has when this fails, so a failure never costs the scan.
 */
async function followUp(
  admin: Admin, userId: string, scanId: string, answers: readonly FollowUpAnswer[], photo: Photo,
  ocr: readonly string[], requestId: string, log: ScanLog, canType: boolean, back: Photo | undefined,
): Promise<Result<ScanResponse>> {
  log.scanId = scanId;
  const scan = await loadFollowUpScan(admin, userId, scanId);
  if (!scan) return fail("not_found", "Scan not found.", 404);
  if (await sha256Hex(photo.bytes) !== scan.source_sha256) return fail("bad_request", "Send the scanned photo.", 400);
  if (!answersFit(answers, scan.questions, canType)) return fail("bad_request", "Answer the questions this scan asked.", 400);

  const config = scanAiConfig();
  // Only the copy saved with the scan can be drawn from.
  const canDraw = Boolean(config.openaiKey) && scan.photo_path !== null;
  // The scan just read this photo. Another look adds nothing until the back is known, so this asks at once and for free.
  if (canType && !answers.length && needsClues(scan.match, 0) && shouldAsk(scan.match, 0, 0, showsWatch(scan.traits))) {
    if (!scan.questions.some((q) => q.text === BACK_QUESTION.text)) {
      await addEvidence(admin, userId, scanId, [{ kind: "question", detail: BACK_QUESTION }]);
    }
    log.add("question", "ok", { question: BACK_QUESTION, reason: "no_sure_model" });
    return ok(await followUpResponse(admin, userId, scanId, scan, ocr, canDraw, BACK_QUESTION));
  }

  const { data: slot, error: slotError } = await admin.rpc("reserve_scan_follow_up", {
    p_user_id: userId, p_scan_id: scanId,
  });
  log.add("quota", slotError || slot?.status !== "ok" ? "failed" : "ok", { reason: slot?.status, ...(slotError && { error: slotError.message }) });
  if (slotError || !slot) return fail("internal_error", "Could not reserve a follow-up.", 500);
  if (slot.status === "not_found") return fail("not_found", "Scan not found.", 404);
  if (slot.status === "used_up") return fail("rate_limited", "This scan has no questions left.", 429);
  if (slot.status !== "ok") return fail("scans_paused", "Watch scanning is paused for today.", 503);

  const started = performance.now();
  const closeCall = async (fields: Record<string, unknown>) => {
    const { error } = await admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields }).eq("id", slot.call_id);
    if (error) logStructured("error", "ai_call_update_failed", { request_id: requestId, error: error.message });
  };
  const last = answers.at(-1);
  const isNewBack = back !== undefined && last?.question === BACK_QUESTION.text && last.answer !== "";
  const typed = answers.filter((a) => isTyped(a, scan.questions) && !(back && a.question === BACK_QUESTION.text));
  const candidates = scan.match.kind === "choose" ? scan.match.options.map((o) => o.model) : [];
  const talk = { answers, candidates, back };
  // Searches once for the words in the photo, and again for each new word the owner gives. A new photo of the back is read first.
  const isFirstRead = answers.length === (canType ? 1 : 0);
  const hasNewWords = isFirstRead || (last !== undefined && typed.includes(last));
  let pages = needsClues(scan.match, 0) && hasNewWords && !isNewBack
    ? await searchWords(admin, userId, scan.traits, typed, requestId, log) : undefined;
  const readAt = performance.now();
  let read: ScanReading;
  try {
    read = await readPhoto(photo, ocr, config, pages, talk);
    log.add("follow_up_read", "ok", readDetail(read), readAt);
  } catch (e) {
    const failure = aiFailure(e);
    log.add("follow_up_read", "failed", { reason: failure.reason, error: failure.detail }, started);
    await closeCall({
      status: failure.timedOut ? "timeout" : "error", error_code: failure.reason, cost_usd: failure.costUsd,
    });
    logStructured("error", "follow_up_failed", { request_id: requestId, reason: failure.reason, detail: failure.detail });
    return fail("upstream_error", "Reading the watch failed. Try again.", failure.timedOut ? 504 : 503);
  }
  await closeCall({
    status: "ok", provider: read.provider, model: read.model, fallback_used: read.fallbackUsed,
    input_tokens: read.input_tokens, output_tokens: read.output_tokens, cost_usd: read.usd,
  });

  let { models, references } = await loadCandidates(admin, read.traits);
  let found = matchModel(read.traits, models, references);
  if (isNewBack && needsClues(found, read.name_confidence)) {
    pages = await searchWords(admin, userId, read.traits, typed, requestId, log);
    const second = pages && await readAgain(admin, userId, photo, ocr, { ...config, model: read.model }, pages, talk, requestId, log);
    if (second) {
      read = second;
      ({ models, references } = await loadCandidates(admin, read.traits));
      found = matchModel(read.traits, models, references);
    }
  }
  // Search results list models that exist. A name taken from them needs the photo behind it too.
  if (pages && found.kind === "unlisted" && found.name && read.name_confidence < MIN_SEARCHED_NAME) {
    log.add("name_dropped", "ok", { name: found.name, name_confidence: read.name_confidence });
    read = { ...read, traits: { ...read.traits, model_family: "", variant: "" } };
    found = { ...found, name: "" };
  }
  const match = strongerMatch(scan.match, found);
  const traits = match === found ? read.traits : scan.traits;
  const question = shouldAsk(match, read.name_confidence, answers.length, showsWatch(traits))
    ? nextQuestion(match, read.name_confidence, answers, read.question, canType) : undefined;

  const failure = nameFailure(traits, match);
  log.add("result", failure ? "failed" : "ok", {
    ...(failure && { reason: failure }), before: scan.match, read: found, match, answers, question: question ?? null,
  });
  const evidence: ScanEvidence[] = [
    ...(last ? [{ kind: "answer", detail: last } as const] : []),
    { kind: "match", detail: { before: scan.match, read: found, kept: match, model_used: read.model } },
    ...(question ? [{ kind: "question", detail: question } as const] : []),
  ];
  await saveFollowUp(admin, userId, scanId, { traits, match, model_used: read.model }, evidence);

  runInBackground((async () => {
    await admin.from("events").insert({
      user_id: userId,
      name: "scan_follow_up_read",
      properties: {
        before: scan.match.kind, after: match.kind, answers: String(answers.length),
        asked: String(question !== undefined), cost_usd: read.usd.toFixed(6),
      },
    });
  })());
  return ok(await followUpResponse(admin, userId, scanId, { match, traits, model_used: read.model }, ocr, canDraw, question, read.watch_fact));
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
  if (Math.random() < SWEEP_SAMPLE_RATE) runInBackground(Promise.all([sweepOldScanPhotos(admin, 20), sweepScanLog(admin)]));

  const log = new ScanLog(admin, { functionName: "identify-watch", requestId, userId });
  const answer = async (): Promise<Response> => {
    try {
      const photos = decodeScanPhotos(body);
      if (!photos.ok) return errorResponse(photos.error, requestId);
      const photo = { value: photos.value.front };
      const ocr = parseOcrText(body.ocr_text);
      log.add("request", "ok", {
        kind: body.follow_up === undefined ? "scan" : "follow_up",
        has_caseback: Boolean(photos.value.caseback), mime: photo.value.mime, bytes: photo.value.bytes.length, phone_text: ocr,
      });
      let result: Result<ScanResponse>;
      if (body.follow_up === undefined) {
        result = await scanPhoto(admin, userId, photo.value, ocr, requestId, log, photos.value.caseback);
      } else {
        const { scan_id, answers: raw, can_type, back_image_base64: rawBack } = (body.follow_up ?? {}) as Record<string, unknown>;
        const answers = parseAnswers(raw);
        if (typeof scan_id !== "string" || !isUuid(scan_id) || !answers) {
          return errorResponse({ code: "bad_request", message: "Provide scan_id and answers.", status: 400 }, requestId);
        }
        // Read and never stored. It is sent again with each later answer.
        const back = typeof rawBack === "string" && rawBack
          ? decodeValidatedBase64Image(rawBack, BUCKET_LIMITS["watch-photos"]) : undefined;
        if (back && !back.ok) return errorResponse(back.error, requestId);
        if (back?.value.mime === "image/heic") {
          return errorResponse({ code: "bad_request", message: "Send the back as JPEG, PNG, or WebP.", status: 400 }, requestId);
        }
        if (back) log.add("back_photo", "ok", { mime: back.value.mime, bytes: back.value.bytes.length });
        result = await followUp(
          admin, userId, scan_id, answers, photo.value, ocr, requestId, log, can_type === true, back?.value,
        );
      }
      return result.ok ? jsonResponse(result.value, 200, requestId) : errorResponse(result.error, requestId);
    } catch (e) {
      log.add("crash", "failed", { error: e instanceof Error ? e.message : String(e) });
      logStructured("error", "identify_watch_crashed", {
        request_id: requestId,
        user_id: userId,
        error: e instanceof Error ? e.message : String(e),
      });
      return errorResponse({ code: "internal_error", message: "Could not save the scan.", status: 500 }, requestId);
    }
  };
  const started = performance.now();
  const response = await answer();
  log.add("response", response.ok ? "ok" : "failed", { http_status: response.status }, started);
  runInBackground(log.flush());
  return response;
});
