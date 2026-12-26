import {
  AiProviderConfig,
  matchCatalogWatch,
  runWatchIdentification,
} from "../_shared/ai.ts";
import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { CatalogWatchRow, PricePoint, WatchIdentificationResponse } from "../_shared/types.ts";
import {
  BUCKET_LIMITS,
  decodeValidatedBase64Image,
  detectImageMimeFromBytes,
} from "../_shared/validation.ts";

const MAX_REQUEST_BODY_BYTES = 14 * 1024 * 1024; // 10 MiB image in base64 (~13.3 MiB)

function loadAiConfig(): AiProviderConfig {
  const openRouterApiKey = Deno.env.get("OPENROUTER_API_KEY")?.trim() || undefined;
  const openAiApiKey = Deno.env.get("OPENAI_API_KEY")?.trim() || undefined;
  const defaultModel = Deno.env.get("AI_DEFAULT_MODEL")?.trim() || "deepseek/deepseek-vl2";
  const fallbackModel = Deno.env.get("AI_FALLBACK_MODEL")?.trim() || "gpt-4o-mini";
  const timeoutMs = Number.parseInt(Deno.env.get("AI_TIMEOUT_MS") ?? "15000", 10);
  const allowCatalogFallback =
    (Deno.env.get("AI_ALLOW_CATALOG_FALLBACK") ?? "").toLowerCase() === "true";

  return {
    openRouterApiKey,
    openAiApiKey,
    defaultModel,
    fallbackModel,
    timeoutMs: Number.isFinite(timeoutMs) && timeoutMs >= 1000 ? timeoutMs : 15000,
    allowCatalogFallback,
  };
}

async function fetchCatalogPriceSeries(
  admin: ReturnType<typeof createAdminClient>,
  catalogId: string,
): Promise<PricePoint[]> {
  const { data } = await admin
    .from("catalog_price_history")
    .select("valued_at, estimated_value")
    .eq("catalog_id", catalogId)
    .order("valued_at", { ascending: true });

  if (!Array.isArray(data)) return [];
  return data.map((row) => ({
    date: `${row.valued_at}T00:00:00Z`,
    value_cents: Math.round(Number(row.estimated_value) * 100),
  }));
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

  const auth = await requireUser(req);
  if (!auth.ok) return errorResponse(auth.error, requestId);

  const parsed = await parseJsonBody(req, MAX_REQUEST_BODY_BYTES);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);

  const body = parsed.value;
  const sampleId = typeof body.sample_id === "string" ? body.sample_id.trim() : "";
  const imageBase64 = typeof body.image_base64 === "string" ? body.image_base64 : "";
  const storagePath = typeof body.storage_path === "string" ? body.storage_path.trim() : "";

  const admin = createAdminClient();

  // Sample catalog lookups do not consume AI quota.
  if (sampleId.length > 0) {
    const { data: sampleRow } = await admin
      .from("watch_catalog")
      .select("id, brand, model, line_name, reference, artwork_style, estimated_market_value, currency")
      .eq("id", sampleId)
      .maybeSingle<CatalogWatchRow>();

    if (!sampleRow) {
      return errorResponse(
        { code: "not_found", message: "Unknown sample_id.", status: 404 },
        requestId,
      );
    }

    const series = await fetchCatalogPriceSeries(admin, sampleRow.id);
    const { data: summary } = await auth.value.userClient.rpc("get_my_entitlement_summary");
    const quotaRemaining = typeof summary?.ai_scans_remaining_24h === "number"
      ? summary.ai_scans_remaining_24h
      : 5;

    await admin.from("events").insert({
      user_id: auth.value.userId,
      name: "watch_identified",
      properties: {
        brand: sampleRow.brand,
        reference: sampleRow.reference,
        confidence: "0.95",
        source: "sample",
      },
    });

    const response: WatchIdentificationResponse = {
      brand: sampleRow.brand,
      model: sampleRow.model,
      reference_number: sampleRow.reference,
      estimated_market_value_cents: Math.round(Number(sampleRow.estimated_market_value) * 100),
      currency_code: sampleRow.currency || "USD",
      confidence: 0.95,
      artwork_style: sampleRow.artwork_style,
      catalog_id: sampleRow.id,
      historical_series: series,
      provider: "catalog",
      model_used: "catalog-sample",
      quota_remaining_24h: quotaRemaining,
    };
    return jsonResponse(response, 200, requestId);
  }

  // Resolve and validate image bytes (magic bytes + 10 MiB cap) before reserving quota.
  let imageBytes: Uint8Array;
  let imageMime: string;

  if (imageBase64.length > 0) {
    const decoded = decodeValidatedBase64Image(imageBase64, BUCKET_LIMITS["watch-photos"]);
    if (!decoded.ok) return errorResponse(decoded.error, requestId);
    imageBytes = decoded.value.bytes;
    imageMime = decoded.value.mime;
  } else if (storagePath.length > 0) {
    if (!storagePath.startsWith(`${auth.value.userId}/`)) {
      return errorResponse(
        { code: "forbidden", message: "storage_path must belong to the authenticated user.", status: 403 },
        requestId,
      );
    }
    const { data: blob, error: downloadError } = await admin.storage
      .from("watch-photos")
      .download(storagePath);
    if (downloadError || !blob) {
      return errorResponse(
        { code: "not_found", message: "Watch photo not found in storage.", status: 404 },
        requestId,
      );
    }
    const downloaded = new Uint8Array(await blob.arrayBuffer());
    if (downloaded.byteLength > BUCKET_LIMITS["watch-photos"]) {
      return errorResponse(
        { code: "payload_too_large", message: "Photo exceeds 10 MiB limit.", status: 413 },
        requestId,
      );
    }
    const detected = detectImageMimeFromBytes(downloaded);
    if (!detected) {
      return errorResponse(
        { code: "bad_request", message: "Stored file is not a valid supported image.", status: 400 },
        requestId,
      );
    }
    imageBytes = downloaded;
    imageMime = detected;
  } else {
    return errorResponse(
      { code: "bad_request", message: "Provide sample_id, image_base64, or storage_path.", status: 400 },
      requestId,
    );
  }

  const config = loadAiConfig();
  const initialProvider = config.openRouterApiKey
    ? "openrouter"
    : config.openAiApiKey
    ? "openai"
    : config.allowCatalogFallback
    ? "catalog"
    : "none";

  // Atomically reserve a 24h AI scan slot under a per-user advisory lock.
  const { data: slot, error: slotError } = await admin.rpc("reserve_ai_scan_slot", {
    p_user_id: auth.value.userId,
    p_provider: initialProvider,
    p_model: config.defaultModel,
  });
  if (slotError || !slot) {
    return errorResponse(
      { code: "internal_error", message: "Could not reserve AI scan quota.", status: 500 },
      requestId,
    );
  }
  if (!slot.allowed) {
    const dailyLimit = Number(slot.limit_24h ?? 5);
    return errorResponse(
      {
        code: "rate_limited",
        message: `Daily AI identification limit (${dailyLimit}) reached.`,
        status: 429,
        details: { limit_24h: dailyLimit, remaining_24h: 0 },
      },
      requestId,
    );
  }

  const callId = String(slot.call_id);
  const remainingAfterSlot = Number(slot.remaining_24h ?? 0);

  const { data: catalogRows } = await admin
    .from("watch_catalog")
    .select("id, brand, model, line_name, reference, artwork_style, estimated_market_value, currency");
  const catalog: CatalogWatchRow[] = Array.isArray(catalogRows)
    ? (catalogRows as CatalogWatchRow[])
    : [];

  const started = performance.now();
  const outcome = await runWatchIdentification({
    imageBytes,
    mime: imageMime,
    config,
    catalog,
  });

  if (!outcome.ok) {
    const latencyMs = Math.round(performance.now() - started);
    await admin
      .from("ai_calls")
      .update({
        fallback_used: Boolean(config.openRouterApiKey && config.openAiApiKey),
        status: outcome.error.status === 504 ? "timeout" : "error",
        latency_ms: latencyMs,
        error_code: outcome.error.code,
      })
      .eq("id", callId);
    logStructured("error", "identify_watch_failed", {
      request_id: requestId,
      user_id: auth.value.userId,
      status: outcome.error.status,
      code: outcome.error.code,
    });
    return errorResponse(outcome.error, requestId);
  }

  const result = outcome.value;
  const matched = matchCatalogWatch(result.candidate, catalog);
  const series = matched ? await fetchCatalogPriceSeries(admin, matched.id) : [];

  const finalValueCents = matched
    ? Math.round(Number(matched.estimated_market_value) * 100)
    : result.candidate.estimated_market_value_cents;

  await admin
    .from("ai_calls")
    .update({
      provider: result.provider,
      model: result.model,
      fallback_used: result.fallbackUsed,
      status: "ok",
      latency_ms: result.latencyMs,
      input_tokens: result.inputTokens,
      output_tokens: result.outputTokens,
      cost_cents: result.costCents,
      catalog_match_id: matched?.id ?? null,
      confidence: result.candidate.confidence,
    })
    .eq("id", callId);

  await admin.from("events").insert([
    {
      user_id: auth.value.userId,
      name: "ai_call",
      properties: {
        provider: result.provider,
        model: result.model,
        fallback_used: String(result.fallbackUsed),
        latency_ms: String(result.latencyMs),
        cost_cents: String(result.costCents),
      },
    },
    {
      user_id: auth.value.userId,
      name: "watch_identified",
      properties: {
        brand: matched?.brand ?? result.candidate.brand,
        reference: matched?.reference ?? result.candidate.reference_number,
        confidence: result.candidate.confidence.toFixed(2),
        source: "photo",
      },
    },
  ]);

  const response: WatchIdentificationResponse = {
    brand: matched?.brand ?? result.candidate.brand,
    model: matched?.model ?? result.candidate.model,
    reference_number: matched?.reference ?? result.candidate.reference_number,
    estimated_market_value_cents: finalValueCents,
    currency_code: matched?.currency ?? "USD",
    confidence: result.candidate.confidence,
    artwork_style: matched?.artwork_style ?? "generic",
    catalog_id: matched?.id ?? null,
    historical_series: series,
    provider: result.provider,
    model_used: result.model,
    quota_remaining_24h: remainingAfterSlot,
  };

  return jsonResponse(response, 200, requestId);
});
