import { aiFailure, priceAiConfig, PriceAiConfig } from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { cleanReference } from "../_shared/scan/references.ts";
import { findPrice, isSoldAs, Listing, PriceSubject, priceKey, storable } from "../_shared/scan/price.ts";
import { CanonicalModel, Estimate, Price, PriceResponse } from "../_shared/scan/types.ts";
import {
  drawableModelIds,
  estimateReference,
  estimateValue,
  loadModel,
  loadModels,
  PRICE_MAX_AGE_DAYS,
  priceSubject,
  runInBackground,
  ScanRow,
  takeEbayCall,
  versionPrices,
} from "../_shared/scan_store.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { isUuid } from "../_shared/validation.ts";

type Admin = ReturnType<typeof createAdminClient>;
const NONE: Price = { status: "none" };

/** Puts an unlisted watch on the shared list once sellers confirm its name. Other names wait for a person. */
async function addToList(admin: Admin, userId: string, subject: PriceSubject, listings: Listing[]): Promise<void> {
  try {
    if (!isSoldAs(subject, listings, await loadModels(admin))) return;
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

/** Puts a picked reference on the shared list once several sellers print it on this model. */
async function addReference(admin: Admin, userId: string, modelId: string, reference: string): Promise<void> {
  const { data: isNew, error } = await admin.rpc("add_known_reference", { p_model_id: modelId, p_reference: reference });
  if (error) return logStructured("error", "watch_reference_add_failed", { error: error.message });
  if (!isNew) return;
  await admin.from("events").insert({
    user_id: userId, name: "watch_reference_added", properties: { model_id: modelId, reference },
  });
}

/** Searches, stores and records one claimed price. Never throws. */
async function search(
  admin: Admin,
  userId: string,
  subject: PriceSubject,
  claim: { readonly started_at: string; readonly call_id: string; readonly old_estimate: Estimate | null },
  config: PriceAiConfig,
  model: CanonicalModel | null,
  maxSearches: number,
): Promise<Price> {
  const started = performance.now();
  // Matching the start time keeps a slow worker from overwriting the one that replaced it.
  const finish = (fields: Record<string, unknown>) =>
    admin.from("watch_online_prices").update(fields)
      .eq("key", priceKey(subject)).eq("started_at", claim.started_at).eq("status", "pending");
  const closeCall = (fields: Record<string, unknown>) =>
    admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields })
      .eq("id", claim.call_id);
  let ebayCalls = 0;
  const takeCall = async () => {
    const isTaken = await takeEbayCall(admin, claim.old_estimate !== null);
    if (isTaken) ebayCalls++;
    return isTaken;
  };
  try {
    const found = await findPrice(subject, {
      ...config, ebay: config.ebay && { ...config.ebay, takeCall }, versions: versionPrices(admin),
    }, maxSearches);
    // "none" is kept for 30 days and "failed" for an hour. A price eBay could not answer for must not wait a month,
    // and must not erase the one we have.
    const { error } = await finish(!found.estimate && found.isIncomplete ? { status: "failed", cost_usd: found.usd } : {
      status: found.estimate ? "ready" : "none",
      estimate: found.estimate,
      listings: storable(found.listings),
      cost_usd: found.usd,
      // A shared version price can be days old already.
      checked_at: found.estimate?.priced_on ?? new Date().toISOString(),
    });
    await closeCall({ status: "ok", cost_usd: found.usd });
    if (error) throw new Error(error.message);
    if (!model) await addToList(admin, userId, subject, found.listings);
    const { reference } = subject;
    if (model && reference && found.isVersionSold) {
      await addReference(admin, userId, model.id, reference);
    }
    await admin.from("events").insert({
      user_id: userId,
      name: "watch_price_searched",
      properties: {
        brand: subject.brand,
        model: subject.name,
        reference: subject.reference ?? "",
        found: String(Boolean(found.estimate)),
        listings: String(found.listings.length),
        ebay_listings: String(found.listings.length - storable(found.listings).length),
        ebay_calls: String(ebayCalls),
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

/** The shared price for one subject, looked up now when nobody has. `spare` is our own estimate, used when there is no better one. */
async function sharedPrice(
  admin: Admin, userId: string, subject: PriceSubject, model: CanonicalModel | null, spare: Estimate | null,
): Promise<Price> {
  const config = priceAiConfig();
  const fallback: Price = spare ? { status: "ready", estimate: spare } : NONE;
  // A web search costs money, so it only runs when we have no estimate of our own.
  const maxSearches = spare || !config.openaiKey ? 0 : 2;
  if (!config.ebay && !maxSearches) return fallback;

  const { data: claim, error } = await admin.rpc("claim_watch_price", {
    p_user_id: userId,
    p_key: priceKey(subject),
    p_subject: subject,
    p_ai_model: config.model,
    p_daily_limit: config.dailyLimit,
    p_max_age: `${PRICE_MAX_AGE_DAYS} days`,
  });
  if (error) throw new Error(error.message);
  const old: Price | null = claim.old_estimate && { status: "ready", estimate: claim.old_estimate };
  switch (claim.status) {
    case "claimed": {
      const searching = search(admin, userId, subject, claim, config, model, maxSearches);
      // The app may close before the search is done. It is already paid for, so finish it.
      runInBackground(searching);
      const price = await searching;
      return price.status === "ready" ? price : old ?? fallback;
    }
    case "ready":
      return { status: "ready", estimate: claim.estimate };
    case "pending":
      return old ?? { status: "pending" };
    default:
      return old ?? fallback;
  }
}

/** The price of the picked version. Without one, or when it has no price, the typical range for the model. */
async function priceForScan(
  admin: Admin, userId: string, scan: ScanRow, modelId: string | null, reference: string | null,
): Promise<Price> {
  const model = scan.match.kind === "sure" ? scan.match.model : modelId ? await loadModel(admin, modelId) : null;
  if (model && reference) {
    const { error } = await admin.from("watch_scans")
      .update({ chosen_model_id: model.id, chosen_reference: reference }).eq("id", scan.id);
    if (error) throw new Error(error.message);
    const known = await estimateReference(admin, model, reference);
    if (known) return { status: "ready", estimate: known };
    const exact = await sharedPrice(admin, userId, priceSubject(scan.match, scan.traits, model, reference)!, model, null);
    if (exact.status !== "none") return exact;
  }
  const subject = priceSubject(scan.match, scan.traits, model, null);
  if (!subject) return NONE;
  const spare = model ? await estimateValue(admin, model.id, { traits: scan.traits }) : null;
  return await sharedPrice(admin, userId, subject, model, spare);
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
    // Text the person picked or typed. When it cannot be a reference, the answer is the typical range.
    const reference = cleanReference(body.reference);
    const response: PriceResponse = { price: await priceForScan(admin, userId, scan, modelId, reference) };
    return jsonResponse(response, 200, requestId);
  } catch (e) {
    logStructured("error", "watch_price_crashed", {
      request_id: requestId,
      error: e instanceof Error ? e.message : String(e),
    });
    return errorResponse({ code: "internal_error", message: "Could not find a price.", status: 500 }, requestId);
  }
});
