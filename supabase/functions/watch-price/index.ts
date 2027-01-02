import { requirePriceAccess } from "../_shared/price_access.ts";
import { isRare } from "../_shared/scan/features.ts";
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
import {
  findPrice, guessesFor, isSoldAs, Listing, PriceSubject, priceKey, priceSubject, reportListings, storable,
  storableChecked,
} from "../_shared/scan/price.ts";
import { CanonicalModel, Estimate, Price, PriceReport, PriceResponse } from "../_shared/scan/types.ts";
import {
  drawableModelIds,
  estimateReference,
  estimateValue,
  loadBrandModels,
  loadLiquidityTier,
  loadModel,
  loadModels,
  loadPriceGroupId,
  loadReport,
  priceTtlDays,
  rememberWatch,
  runInBackground,
  ScanRow,
  StoredReport,
  takeEbayCall,
  versionPrices,
} from "../_shared/scan_store.ts";
import { ScanLog } from "../_shared/scan_log.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { isUuid } from "../_shared/validation.ts";

type Admin = ReturnType<typeof createAdminClient>;
type PriceScanRow = Pick<ScanRow, "id" | "traits" | "match" | "chosen_model_id">;
const NONE: Price = { status: "none" };
/** A price with the searches behind it. `isSaved` is false only for the scan that searched. */
interface Answer { price: Price; report: StoredReport | null; isSaved: boolean; isOwn: boolean }

/** Puts an unlisted watch on the shared list once sellers confirm its name. Other names wait for a person. */
async function addToList(
  admin: Admin, userId: string, subject: PriceSubject, listings: Listing[], models: readonly CanonicalModel[],
): Promise<void> {
  try {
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
  log: ScanLog,
): Promise<{ price: Price; report: StoredReport | null; isIncomplete: boolean }> {
  const started = performance.now();
  // Matching the start time keeps a slow worker from overwriting the one that replaced it.
  const finish = (fields: Record<string, unknown>) =>
    admin.from("watch_online_prices").update(fields)
      .eq("key", priceKey(subject)).eq("started_at", claim.started_at).eq("status", "pending");
  const closeCall = (fields: Record<string, unknown>) =>
    admin.from("ai_calls")
      .update({ latency_ms: Math.round(performance.now() - started), ...fields })
      .eq("id", claim.call_id).eq("status", "pending");
  let ebayCalls = 0;
  const takeCall = async () => {
    const isTaken = await takeEbayCall(admin, claim.old_estimate !== null);
    if (isTaken) ebayCalls++;
    return isTaken;
  };
  try {
    const needsModels = !model || Boolean(subject.reference) ||
      (Boolean(config.ebay) && Boolean(subject.isBroad) && guessesFor(subject).length > 0);
    const models = !needsModels ? [] : model ? await loadBrandModels(admin, model.brand) : await loadModels(admin);
    const found = await findPrice(subject, {
      ...config, ebay: config.ebay && { ...config.ebay, takeCall }, versions: versionPrices(admin), models,
    }, maxSearches);
    log.add("price_search", "ok", {
      found: Boolean(found.estimate), incomplete: found.isIncomplete, searches: found.searches,
      ebay_calls: ebayCalls, cost_usd: found.usd,
    }, started);
    // "none" is kept for 30 days and "failed" for an hour. A price eBay could not answer for must not wait a month,
    // and must not erase the one we have.
    const { searches } = found, listings = reportListings(found.checked);
    const shared = { report: { searches, listings: reportListings(storableChecked(found.checked)) } };
    const { error } = await finish(!found.estimate && found.isIncomplete ? { status: "failed", cost_usd: found.usd, ...shared } : {
      ...shared,
      status: found.estimate ? "ready" : "none",
      estimate: found.estimate,
      listings: storable(found.listings),
      cost_usd: found.usd,
      // A shared version price can be days old already.
      checked_at: found.estimate?.priced_on ?? new Date().toISOString(),
    });
    if (error) throw new Error(error.message);

    // Bookkeeping does not need to block the collector's price response.
    const { reference } = subject;
    runInBackground(Promise.all([
      closeCall({ status: "ok", cost_usd: found.usd }),
      ...(!model ? [addToList(admin, userId, subject, found.listings, models)] : []),
      ...(model && reference && found.isVersionSold ? [addReference(admin, userId, model.id, reference)] : []),
      admin.from("events").insert({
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
      }),
    ]));
    return {
      price: found.estimate ? { status: "ready", estimate: found.estimate } : NONE,
      report: { searches, listings },
      isIncomplete: found.isIncomplete,
    };
  } catch (e) {
    const failure = aiFailure(e);
    log.add("price_search", "failed", { reason: failure.reason, error: failure.detail }, started);
    await Promise.all([
      finish({ status: "failed" }),
      closeCall({
        status: failure.timedOut ? "timeout" : "error",
        error_code: failure.reason,
        cost_usd: failure.costUsd,
      }),
    ]);
    logStructured("error", "watch_price_failed", { reason: failure.reason, detail: failure.detail });
    return { price: NONE, report: null, isIncomplete: true };
  }
}

/** The shared price for one subject, looked up now when nobody has. `loadSpare` gives our own estimate when there is no better one. */
async function sharedPrice(
  admin: Admin, userId: string, subject: PriceSubject, model: CanonicalModel | null, loadSpare: () => Promise<Estimate | null>,
  log: ScanLog,
): Promise<Answer> {
  const config = priceAiConfig();
  let spareLoaded = false, cachedSpare: Estimate | null = null;
  const getSpare = async () => {
    if (!spareLoaded) { cachedSpare = await loadSpare(); spareLoaded = true; }
    return cachedSpare;
  };
  const saved = async (price: Price | null, withReport = true): Promise<Answer> => {
    const [spare, report] = await Promise.all([
      price ? Promise.resolve(null) : getSpare(),
      withReport ? loadReport(admin, subject) : Promise.resolve(null),
    ]);
    return {
      price: price ?? (spare ? { status: "ready", estimate: spare } : NONE),
      report, isSaved: true, isOwn: !price && spare !== null,
    };
  };

  if (!config.ebay) {
    const spare = await getSpare();
    if (spare || !config.openaiKey) {
      return { price: spare ? { status: "ready", estimate: spare } : NONE, report: null, isSaved: true, isOwn: spare !== null };
    }
  }

  const ttl = model ? priceTtlDays(await loadLiquidityTier(admin, model.id, subject.reference)) : 14;
  const { data: claim, error } = await admin.rpc("claim_watch_price", {
    p_user_id: userId,
    p_key: priceKey(subject),
    p_subject: subject,
    p_ai_model: config.model,
    p_daily_limit: config.dailyLimit,
    p_max_age: `${ttl} days`,
  });
  if (error) throw new Error(error.message);
  if (claim.status !== "pending") {
    log.add("price_claim", claim.status === "capped" ? "skipped" : "ok", { reason: claim.status, key: priceKey(subject) });
  }
  const old: Price | null = claim.old_estimate && { status: "ready", estimate: claim.old_estimate };
  switch (claim.status) {
    case "claimed": {
      const spare = await getSpare();
      // A web search costs money, so it only runs when we have no estimate of our own.
      const maxSearches = spare || !config.openaiKey ? 0 : 2;
      const searching = search(admin, userId, subject, claim, config, model, maxSearches, log);
      // The app may close before the search is done. It is already paid for, so finish it.
      runInBackground(searching);
      const { price, report, isIncomplete } = await searching;
      if (price.status === "ready") return { price, report, isSaved: false, isOwn: false };
      // Only serve the stale price when the refresh failed; a clean "none" intentionally cleared it.
      const fallback = isIncomplete ? old : null;
      return {
        price: fallback ?? (spare ? { status: "ready", estimate: spare } : NONE),
        report, isSaved: false, isOwn: !fallback && spare !== null,
      };
    }
    case "ready":
      return await saved({ status: "ready", estimate: claim.estimate });
    case "pending":
      return old ? await saved(old) : { price: { status: "pending" }, report: null, isSaved: true, isOwn: false };
    default:
      return await saved(old);
  }
}

/** The price of the picked version. Without one, or when it has no price, the typical range for the model. */
async function priceForScan(
  admin: Admin, userId: string, scan: PriceScanRow, modelId: string | null, reference: string | null, log: ScanLog,
): Promise<PriceResponse> {
  const model = scan.match.kind === "sure" ? scan.match.model : modelId ? await loadModel(admin, modelId) : null;
  const withGroup = async (subject: PriceSubject | null): Promise<PriceSubject | null> => {
    if (!subject || !model || !subject.reference) return subject;
    const group = await loadPriceGroupId(admin, model.id, subject.reference);
    return group ? { ...subject, price_group_id: group } : subject;
  };
  const subject = await withGroup(priceSubject(scan.match, scan.traits, model, null));
  if (!subject) {
    log.add("price", "skipped", { reason: scan.match.kind === "choose" ? "no_model_picked" : "no_model_name" });
    return { price: NONE, report: null };
  }
  const answer = (a: Answer, asked: PriceSubject, before: Answer | null = null): PriceResponse => {
    // The app asks again while a price is pending, and those polls say nothing new.
    if (a.price.status !== "pending") {
      const estimate = a.price.status === "ready" ? a.price.estimate : null;
      log.add("price", estimate ? "ok" : "failed", {
        ...(!estimate && { reason: "no_price_found" }), brand: asked.brand, name: asked.name, reference: asked.reference ?? null,
        value_cents: estimate?.value_cents ?? null, basis: estimate?.basis ?? null, is_saved: a.isSaved, is_own_price: a.isOwn,
      });
    }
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
    const picked = (await withGroup(priceSubject(scan.match, scan.traits, model, reference)))!;
    const [{ error }, known] = await Promise.all([
      admin.from("watch_scans").update({ chosen_model_id: model.id, chosen_reference: reference }).eq("id", scan.id),
      estimateReference(admin, model, reference),
    ]);
    if (error) throw new Error(error.message);
    if (known) return answer({ price: { status: "ready", estimate: known }, report: null, isSaved: true, isOwn: true }, picked);
    exact = await sharedPrice(admin, userId, picked, model, () => Promise.resolve(null), log);
    if (exact.price.status !== "none") return answer(exact, picked);
  }
  const loadSpare = () => model && !isRare(subject.features) ? estimateValue(admin, model.id, { traits: scan.traits }) : Promise.resolve(null);
  // Daily cache first. Listings only fill in when that cache has no value.
  if (model) {
    const daily = await loadSpare();
    if (daily) return answer({ price: { status: "ready", estimate: daily }, report: null, isSaved: true, isOwn: true }, subject!);
  }
  const response = answer(await sharedPrice(admin, userId, subject!, model, loadSpare, log), subject!, exact);
  const price = response.price;
  if (!model && scan.match.kind === "unlisted" && scan.match.name && price.status === "ready") {
    // Kept for this collector's next scan of the name, so it skips the search when the dial still matches.
    runInBackground(rememberWatch(admin, userId, { brand: scan.match.brand, name: scan.match.name }, {
      dial_color: scan.traits.dial_color ?? null, estimate: price.estimate,
    }));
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

  const access = await requirePriceAccess(auth.value.userClient);
  if (!access.ok) return errorResponse(access.error, requestId);
  const admin = createAdminClient();
  const log = new ScanLog(admin, { functionName: "watch-price", requestId, userId });
  log.scanId = body.scan_id;
  const answer = async (): Promise<Response> => {
    try {
      const { data: scan, error: scanError } = await admin.from("watch_scans")
        .select("id, traits, match, chosen_model_id")
        .eq("id", body.scan_id).eq("user_id", userId).maybeSingle<PriceScanRow>();
      if (scanError) throw new Error(scanError.message);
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
      const response = await priceForScan(admin, userId, scan, modelId, reference, log);
      return jsonResponse(response, 200, requestId);
    } catch (e) {
      log.add("crash", "failed", { error: e instanceof Error ? e.message : String(e) });
      logStructured("error", "watch_price_crashed", {
        request_id: requestId,
        error: e instanceof Error ? e.message : String(e),
      });
      return errorResponse({ code: "internal_error", message: "Could not find a price.", status: 500 }, requestId);
    }
  };
  const response = await answer();
  if (!response.ok) log.add("response", "failed", { http_status: response.status });
  runInBackground(log.flush());
  return response;
});
