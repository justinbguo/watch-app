import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import {
  CompProvider,
  EbaySoldCompProvider,
  FetchedComp,
  flagCompQuality,
  isRefreshDue,
  LiquidityTier,
  SeedCompProvider,
  WebGroundedCompProvider,
} from "../_shared/market_pricing.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";

const MAX_BODY_BYTES = 32 * 1024;

interface ReferenceRow {
  id: string;
  parent_reference_id: string | null;
  catalog_id: string | null;
  brand: string;
  model: string;
  reference_number: string;
  liquidity_tier: LiquidityTier;
  last_refreshed_at: string | null;
}

function loadProvider(catalogValueUsd: number): CompProvider {
  const seed = new SeedCompProvider(catalogValueUsd);
  const kind = (Deno.env.get("MARKET_PRICING_PROVIDER") ?? "web_search").trim();
  if (kind === "ebay_sold") {
    return new EbaySoldCompProvider(seed);
  }
  if (kind === "seed") {
    return seed;
  }
  const allowSeed = (Deno.env.get("MARKET_PRICING_ALLOW_SEED_FALLBACK") ?? "true")
    .toLowerCase() === "true";
  const timeoutMs = Number.parseInt(Deno.env.get("MARKET_PRICING_TIMEOUT_MS") ?? "12000", 10);
  return new WebGroundedCompProvider(
    Deno.env.get("OPENROUTER_API_KEY")?.trim() || undefined,
    Number.isFinite(timeoutMs) ? timeoutMs : 12000,
    allowSeed ? seed : seed,
  );
}

function isServiceRole(req: Request): boolean {
  const header = req.headers.get("authorization") ?? "";
  const token = header.toLowerCase().startsWith("bearer ") ? header.slice(7).trim() : "";
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim() ?? "";
  return token.length > 0 && service.length > 0 && token === service;
}

async function catalogValue(
  admin: ReturnType<typeof createAdminClient>,
  reference: ReferenceRow,
): Promise<number> {
  if (reference.catalog_id) {
    const { data } = await admin
      .from("watch_catalog")
      .select("estimated_market_value")
      .eq("id", reference.catalog_id)
      .maybeSingle();
    if (data?.estimated_market_value != null) {
      return Number(data.estimated_market_value);
    }
  }
  return 1000;
}

async function persistComps(
  admin: ReturnType<typeof createAdminClient>,
  referenceId: string,
  comps: FetchedComp[],
): Promise<void> {
  if (comps.length === 0) return;
  const flagged = flagCompQuality(
    comps.map((comp) => ({
      priceUsd: comp.priceUsd,
      observedAt: new Date(comp.observedAt),
      compType: comp.compType,
      source: comp.source,
      condition: comp.condition,
      boxPapers: comp.boxPapers,
      rawMetadata: comp.rawMetadata,
    })),
  );

  const rows = flagged.map((comp, index) => ({
    reference_id: referenceId,
    comp_type: comps[index]?.compType ?? "confirmed_sold",
    source: comps[index]?.source ?? "web_search",
    price_usd: comp.priceUsd,
    observed_at: comps[index]?.observedAt,
    condition: comps[index]?.condition ?? null,
    box_papers: comps[index]?.boxPapers ?? null,
    is_outlier: Boolean(comp.isOutlier),
    is_duplicate: Boolean(comp.isDuplicate),
    is_ghost: Boolean(comp.isGhost),
    raw_metadata: comps[index]?.rawMetadata ?? {},
    normalized_metadata: { currency: "USD", condition_agnostic: true },
  }));

  const { error } = await admin.from("watch_price_comps").insert(rows);
  if (error) {
    throw new Error(error.message);
  }
  await admin.rpc("flag_market_comp_quality", { p_reference_id: referenceId });
  await admin.rpc("recompute_watch_price_daily", { p_reference_id: referenceId });
}

async function latestCurve(
  admin: ReturnType<typeof createAdminClient>,
  referenceId: string,
) {
  const { data } = await admin
    .from("watch_price_daily")
    .select(
      "reference_id, priced_on, median_usd, smoothed_usd, p25_usd, p75_usd, comp_count_30d, window_days, confidence, rolled_up_from",
    )
    .eq("reference_id", referenceId)
    .order("priced_on", { ascending: false })
    .limit(120);
  return data ?? [];
}

async function lookupReference(
  admin: ReturnType<typeof createAdminClient>,
  body: Record<string, unknown>,
): Promise<ReferenceRow | null> {
  const catalogId = typeof body.catalog_id === "string" ? body.catalog_id.trim() : "";
  const referenceNumber = typeof body.reference_number === "string"
    ? body.reference_number.trim()
    : typeof body.reference === "string"
    ? body.reference.trim()
    : "";
  const brand = typeof body.brand === "string" ? body.brand.trim() : "";

  if (catalogId) {
    const { data } = await admin.from("watch_references").select("*").eq("id", catalogId)
      .maybeSingle();
    if (data) return data as ReferenceRow;
    const { data: byCatalog } = await admin.from("watch_references").select("*").eq(
      "catalog_id",
      catalogId,
    ).maybeSingle();
    if (byCatalog) return byCatalog as ReferenceRow;
  }

  if (referenceNumber) {
    let query = admin.from("watch_references").select("*").ilike(
      "reference_number",
      referenceNumber,
    );
    if (brand) query = query.ilike("brand", brand);
    const { data } = await query.limit(1).maybeSingle();
    if (data) return data as ReferenceRow;
  }
  return null;
}

async function ensureReference(
  admin: ReturnType<typeof createAdminClient>,
  body: Record<string, unknown>,
): Promise<ReferenceRow> {
  const existing = await lookupReference(admin, body);
  if (existing) return existing;

  const brand = typeof body.brand === "string" ? body.brand.trim() : "";
  const model = typeof body.model === "string" ? body.model.trim() : "";
  const referenceNumber = typeof body.reference_number === "string"
    ? body.reference_number.trim()
    : typeof body.reference === "string"
    ? body.reference.trim()
    : "";
  if (!brand || !model || !referenceNumber) {
    throw new Error("unseeded_reference_requires_brand_model_reference");
  }

  const id = `${brand}-${referenceNumber}`.toLowerCase().replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
  const row = {
    id,
    brand,
    model,
    reference_number: referenceNumber,
    liquidity_tier: "low",
    catalog_id: typeof body.catalog_id === "string" ? body.catalog_id : null,
  };
  const { data, error } = await admin.from("watch_references").upsert(row).select("*")
    .single();
  if (error || !data) {
    throw new Error(error?.message ?? "reference_upsert_failed");
  }
  return data as ReferenceRow;
}

async function refreshOne(
  admin: ReturnType<typeof createAdminClient>,
  reference: ReferenceRow,
): Promise<void> {
  const value = await catalogValue(admin, reference);
  const provider = loadProvider(value);
  const comps = await provider.fetchComps({
    brand: reference.brand,
    model: reference.model,
    referenceNumber: reference.reference_number,
    catalogId: reference.catalog_id ?? undefined,
  });
  await persistComps(admin, reference.id, comps);
}

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handlePreflight(req);
  if (preflight) return preflight;

  const requestId = createRequestId(req);
  if (req.method !== "POST") {
    return errorResponse(
      { code: "method_not_allowed", message: "Use POST.", status: 405 },
      requestId,
    );
  }

  const parsed = await parseJsonBody(req, MAX_BODY_BYTES);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);
  const body = parsed.value;
  const action = typeof body.action === "string" ? body.action : "lookup";

  try {
    const admin = createAdminClient();

    if (action === "refresh") {
      if (!isServiceRole(req)) {
        const auth = await requireUser(req);
        if (!auth.ok) return errorResponse(auth.error, requestId);
        return errorResponse(
          { code: "forbidden", message: "Batch refresh requires the service role.", status: 403 },
          requestId,
        );
      }

      const tier = typeof body.liquidity_tier === "string"
        ? body.liquidity_tier
        : null;
      let query = admin.from("watch_references").select("*");
      if (tier === "high" || tier === "medium" || tier === "low") {
        query = query.eq("liquidity_tier", tier);
      }
      const { data, error } = await query;
      if (error) throw new Error(error.message);

      const refreshed: string[] = [];
      for (const row of (data ?? []) as ReferenceRow[]) {
        if (!isRefreshDue(row.last_refreshed_at, row.liquidity_tier)) continue;
        await refreshOne(admin, row);
        refreshed.push(row.id);
      }

      logStructured("info", "market_pricing_refresh", {
        request_id: requestId,
        refreshed: refreshed.length,
        tier,
      });
      return jsonResponse({ action, refreshed_count: refreshed.length, refreshed }, 200, requestId);
    }

    const auth = await requireUser(req);
    if (!auth.ok) return errorResponse(auth.error, requestId);

    const reference = await ensureReference(admin, body);
    const curve = await latestCurve(admin, reference.id);
    const stale = curve.length === 0 || isRefreshDue(reference.last_refreshed_at, reference.liquidity_tier);
    if (stale) {
      await refreshOne(admin, reference);
    }

    const nextCurve = stale ? await latestCurve(admin, reference.id) : curve;
    const latest = nextCurve[0] ?? null;
    logStructured("info", "market_pricing_lookup", {
      request_id: requestId,
      user_id: auth.value.userId,
      reference_id: reference.id,
      refreshed: stale,
    });

    return jsonResponse(
      {
        action: "lookup",
        reference: {
          id: reference.id,
          brand: reference.brand,
          model: reference.model,
          reference_number: reference.reference_number,
          parent_reference_id: reference.parent_reference_id,
          liquidity_tier: reference.liquidity_tier,
        },
        latest,
        series: [...nextCurve].reverse(),
      },
      200,
      requestId,
    );
  } catch (error) {
    const message = error instanceof Error ? error.message : "market_pricing_failed";
    const status = message === "unseeded_reference_requires_brand_model_reference" ? 400 : 500;
    return errorResponse(
      {
        code: status === 400 ? "bad_request" : "internal_error",
        message,
        status,
      },
      requestId,
    );
  }
});
