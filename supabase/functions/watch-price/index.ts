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
import { findPrice, isSoldAs, Listing, PriceSubject, priceKey, reportListings, storable } from "../_shared/scan/price.ts";
import { CanonicalModel, Estimate, Price, PriceReport, PriceResponse } from "../_shared/scan/types.ts";
import {
  drawableModelIds,
  estimateReference,
  estimateValue,
  loadModel,
  loadModels,
  loadReport,
  PRICE_MAX_AGE_DAYS,
  priceSubject,
  rememberWatch,
  runInBackground,
  ScanRow,
  StoredReport,
  takeEbayCall,
  versionPrices,
} from "../_shared/scan_store.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { isUuid } from "../_shared/validation.ts";

type Admin = ReturnType<typeof createAdminClient>;
const NONE: Price = { status: "none" };
/** A price with the searches behind it. `isSaved` is false only for the scan that searched. */
interface Answer { price: Price; report: StoredReport | null; isSaved: boolean; isOwn: boolean }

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
): Promise<{ price: Price; report: StoredReport | null }> {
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
    const models = await loadModels(admin);
    const found = await findPrice(subject, {
      ...config, ebay: config.ebay && { ...config.ebay, takeCall }, versions: versionPrices(admin), models,
    }, maxSearches);
    // "none" is kept for 30 days and "failed" for an hour. A price eBay could not answer for must not wait a month,
    // and must not erase the one we have.
    const { searches } = found, listings = reportListings(found.checked);
    const shared = { report: { searches, listings: reportListings(found.checked.filter((c) => !c.listing.seller)) } };
    const { error } = await finish(!found.estimate && found.isIncomplete ? { status: "failed", cost_usd: found.usd, ...shared } : {
      ...shared,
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
        has_other_colors: String(found.estimate?.has_other_colors ?? false),
      },
    });
    return { price: found.estimate ? { status: "ready", estimate: found.estimate } : NONE, report: { searches, listings } };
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
    return { price: NONE, report: null };
  }
}

/** The shared price for one subject, looked up now when nobody has. `spare` is our own estimate, used when there is no better one. */
async function sharedPrice(
  admin: Admin, userId: string, subject: PriceSubject, model: CanonicalModel | null, spare: Estimate | null,
): Promise<Answer> {
  const config = priceAiConfig();
  const saved = async (price: Price | null): Promise<Answer> => ({
    price: price ?? (spare ? { status: "ready", estimate: spare } : NONE),
    report: await loadReport(admin, subject), isSaved: true, isOwn: !price && spare !== null,
  });
  // A web search costs money, so it only runs when we have no estimate of our own.
  const maxSearches = spare || !config.openaiKey ? 0 : 2;
  if (!config.ebay && !maxSearches) return await saved(null);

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
      const { price, report } = await searching;
      if (price.status === "ready") return { price, report, isSaved: false, isOwn: false };
      return { ...await saved(old), report, isSaved: false };
    }
    case "ready":
      return await saved({ status: "ready", estimate: claim.estimate });
    case "pending":
      return await saved(old ?? { status: "pending" });
    default:
      return await saved(old);
  }
}

/** The price of the picked version. Without one, or when it has no price, the typical range for the model. */
async function priceForScan(
  admin: Admin, userId: string, scan: ScanRow, modelId: string | null, reference: string | null,
): Promise<PriceResponse> {
  const model = scan.match.kind === "sure" ? scan.match.model : modelId ? await loadModel(admin, modelId) : null;
  const subject = priceSubject(scan.match, scan.traits, model, null);
  if (!subject) return { price: NONE, report: null };
  const answer = (a: Answer, asked: PriceSubject, before: Answer | null = null): PriceResponse => {
    const report: PriceReport = {
      read: {
        brand: asked.brand, name: asked.name, reference: asked.reference ?? null,
        dial_color: scan.traits.dial_color, case_material: scan.traits.case_material, is_listed: model !== null,
      },
      searches: [...before?.report?.searches ?? [], ...a.report?.searches ?? []],
      listings: a.report?.listings ?? [],
      is_saved: a.isSaved, is_own_price: a.isOwn,
    };
    return { price: a.price, report: a.price.status === "pending" ? null : report };
  };
  let exact: Answer | null = null;
  if (model && reference) {
    const { error } = await admin.from("watch_scans")
      .update({ chosen_model_id: model.id, chosen_reference: reference }).eq("id", scan.id);
    if (error) throw new Error(error.message);
    const picked = priceSubject(scan.match, scan.traits, model, reference)!;
    const known = await estimateReference(admin, model, reference);
    if (known) return answer({ price: { status: "ready", estimate: known }, report: null, isSaved: true, isOwn: true }, picked);
    exact = await sharedPrice(admin, userId, picked, model, null);
    if (exact.price.status !== "none") return answer(exact, picked);
  }
  const spare = model ? await estimateValue(admin, model.id, { traits: scan.traits }) : null;
  const response = answer(await sharedPrice(admin, userId, subject, model, spare), subject, exact);
  const price = response.price;
  if (!model && scan.match.kind === "unlisted" && scan.match.name && price.status === "ready") {
    // Kept for this collector's next scan of the name, so it skips the search when the dial still matches.
    await rememberWatch(admin, userId, { brand: scan.match.brand, name: scan.match.name }, {
      dial_color: scan.traits.dial_color ?? null, estimate: price.estimate,
    });
  }
  return response;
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
    const response = await priceForScan(admin, userId, scan, modelId, reference);
    return jsonResponse(response, 200, requestId);
  } catch (e) {
    logStructured("error", "watch_price_crashed", {
      request_id: requestId,
      error: e instanceof Error ? e.message : String(e),
    });
    return errorResponse({ code: "internal_error", message: "Could not find a price.", status: 500 }, requestId);
  }
});
