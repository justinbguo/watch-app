import { aiFailure, priceAiConfig, PriceAiConfig } from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { sameBrand } from "../_shared/scan/models.ts";
import { findPrice, isSoldAs, Listing, PriceSubject, priceKey, storable } from "../_shared/scan/price.ts";
import { Price, PriceResponse } from "../_shared/scan/types.ts";
import {
  drawableModelIds,
  estimateValue,
  loadBrand,
  PRICE_MAX_AGE_DAYS,
  priceSubject,
  runInBackground,
  ScanRow,
} from "../_shared/scan_store.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { isUuid } from "../_shared/validation.ts";

type Admin = ReturnType<typeof createAdminClient>;
const NONE: Price = { status: "none" };

/** Puts an unlisted watch on the shared list once sellers confirm its name. Other names wait for a person. */
async function addToList(admin: Admin, userId: string, subject: PriceSubject, listings: Listing[]): Promise<void> {
  try {
    const { models } = await loadBrand(admin, (brand) => sameBrand(brand, subject.brand));
    if (!isSoldAs(subject, listings, models)) return;
    const { data: modelId, error } = await admin.rpc("review_scanned_model", {
      p_brand: subject.brand,
      p_name: subject.name,
      p_approve: true,
    });
    // P0002: someone already added or rejected it. 23505: another spelling was added first.
    if (error && !["P0002", "23505"].includes(error.code)) throw new Error(error.message);
    if (error) return;
    await admin.from("events").insert({
      user_id: userId,
      name: "watch_model_added",
      properties: { model_id: modelId, listings: String(listings.length) },
    });
  } catch (e) {
    logStructured("error", "watch_model_add_failed", { error: e instanceof Error ? e.message : String(e) });
  }
}

/** Searches, stores and records one claimed price. Never throws. */
async function search(
  admin: Admin,
  userId: string,
  subject: PriceSubject,
  claim: { readonly started_at: string; readonly call_id: string },
  config: PriceAiConfig,
  isUnlisted: boolean,
): Promise<Price> {
  const started = performance.now();
  // Matching the start time keeps a slow worker from overwriting the one that replaced it.
  const finish = (fields: Record<string, unknown>) =>
    admin.from("watch_online_prices").update({ checked_at: new Date().toISOString(), ...fields })
      .eq("key", priceKey(subject)).eq("started_at", claim.started_at).eq("status", "pending");
  const closeCall = (fields: Record<string, unknown>) =>
    admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields })
      .eq("id", claim.call_id);
  try {
    const found = await findPrice(subject, config);
    const { error } = await finish({
      status: found.estimate ? "ready" : "none",
      estimate: found.estimate,
      listings: storable(found.listings),
      cost_usd: found.usd,
    });
    await closeCall({ status: "ok", cost_usd: found.usd });
    if (error) throw new Error(error.message);
    if (isUnlisted) await addToList(admin, userId, subject, found.listings);
    await admin.from("events").insert({
      user_id: userId,
      name: "watch_price_searched",
      properties: {
        brand: subject.brand,
        model: subject.name,
        found: String(Boolean(found.estimate)),
        listings: String(found.listings.length),
        ebay_listings: String(found.listings.length - storable(found.listings).length),
        cost_usd: found.usd.toFixed(6),
      },
    });
    return found.estimate ? { status: "ready", estimate: found.estimate } : NONE;
  } catch (e) {
    const failure = aiFailure(e);
    await finish({ status: "failed" });
    await admin.from("ai_calls").update({
      status: failure.timedOut ? "timeout" : "error",
      error_code: failure.reason,
      cost_usd: failure.costUsd,
      latency_ms: Math.round(performance.now() - started),
    }).eq("id", claim.call_id).eq("status", "pending");
    logStructured("error", "watch_price_failed", { reason: failure.reason, detail: failure.detail });
    return NONE;
  }
}

async function priceForScan(
  admin: Admin,
  userId: string,
  scan: ScanRow,
  modelId: string | null,
  referenceId: string | null,
): Promise<Price> {
  const known = modelId ? await estimateValue(admin, modelId, { traits: scan.traits }) : null;
  if (known) return { status: "ready", estimate: known };
  const subject = await priceSubject(admin, scan.match, scan.traits, modelId, referenceId);
  const config = priceAiConfig();
  if (!subject || !config.openaiKey) return NONE;

  const { data: claim, error } = await admin.rpc("claim_watch_price", {
    p_user_id: userId,
    p_key: priceKey(subject),
    p_subject: subject,
    p_ai_model: config.model,
    p_daily_limit: config.dailyLimit,
    p_max_age: `${PRICE_MAX_AGE_DAYS} days`,
  });
  if (error) throw new Error(error.message);
  switch (claim.status) {
    case "claimed": {
      const searching = search(admin, userId, subject, claim, config, scan.match.kind === "unlisted");
      // The app may close before the search is done. It is already paid for, so finish it.
      runInBackground(searching);
      return await searching;
    }
    case "ready":
      return { status: "ready", estimate: claim.estimate };
    case "pending":
      return { status: "pending" };
    default:
      return NONE;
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
  const parsed = await parseJsonBody(req, 4096);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);
  const body = parsed.value;
  const { userId } = auth.value;
  if (!isUuid(body.scan_id)) {
    return errorResponse({ code: "bad_request", message: "scan_id must be a UUID.", status: 400 }, requestId);
  }

  try {
    const admin = createAdminClient();
    const { data: scan } = await admin.from("watch_scans")
      .select("id, traits, match, chosen_model_id, photo_path, photo_sha256")
      .eq("id", body.scan_id).eq("user_id", userId).maybeSingle<ScanRow>();
    if (!scan) return errorResponse({ code: "not_found", message: "Scan not found.", status: 404 }, requestId);

    const allowed = drawableModelIds(scan.match);
    const picked = typeof body.model_id === "string" ? body.model_id : scan.chosen_model_id;
    if (typeof body.model_id === "string" && !allowed.includes(body.model_id)) {
      return errorResponse(
        { code: "bad_request", message: "model_id is not one of this scan's options.", status: 400 },
        requestId,
      );
    }
    const modelId = picked && allowed.includes(picked) ? picked : allowed.length === 1 ? allowed[0]! : null;
    // The person's pick of one exact version. Checked against the model in priceSubject.
    const referenceId = typeof body.reference_id === "string" && body.reference_id.length <= 120 ? body.reference_id : null;
    const response: PriceResponse = { price: await priceForScan(admin, userId, scan, modelId, referenceId) };
    return jsonResponse(response, 200, requestId);
  } catch (e) {
    logStructured("error", "watch_price_crashed", {
      request_id: requestId,
      error: e instanceof Error ? e.message : String(e),
    });
    return errorResponse({ code: "internal_error", message: "Could not find a price.", status: 500 }, requestId);
  }
});
