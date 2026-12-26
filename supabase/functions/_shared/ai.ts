import { CatalogWatchRow, err, ok, Result } from "./types.ts";

export interface RawAiCandidate {
  readonly brand: string;
  readonly model: string;
  readonly reference_number: string;
  readonly confidence: number;
  readonly estimated_market_value_cents: number;
}

export interface AiIdentificationOutcome {
  readonly candidate: RawAiCandidate;
  readonly provider: "openrouter" | "openai" | "catalog";
  readonly model: string;
  readonly fallbackUsed: boolean;
  readonly inputTokens: number;
  readonly outputTokens: number;
  readonly costCents: number;
  readonly latencyMs: number;
}

export interface AiProviderConfig {
  readonly openRouterApiKey?: string;
  readonly openAiApiKey?: string;
  readonly defaultModel: string;
  readonly fallbackModel: string;
  readonly timeoutMs: number;
  readonly allowCatalogFallback: boolean;
}

const SYSTEM_PROMPT = `You are a horology identification engine.
Identify the wristwatch in the image and respond with ONLY a JSON object with keys:
- "brand": string
- "model": string
- "reference_number": string (best matching reference or "")
- "confidence": number between 0 and 1
- "estimated_market_value_cents": integer USD cents >= 0
Return valid JSON only with no markdown fences.`;

export function parseAiCandidateJson(rawText: string): Result<RawAiCandidate> {
  const cleaned = rawText
    .trim()
    .replace(/^```(?:json)?\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();

  let parsed: unknown;
  try {
    parsed = JSON.parse(cleaned);
  } catch {
    return err({
      code: "upstream_error",
      message: "AI provider returned non-JSON output.",
      status: 502,
    });
  }

  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
    return err({
      code: "upstream_error",
      message: "AI provider output must be a JSON object.",
      status: 502,
    });
  }

  const obj = parsed as Record<string, unknown>;
  const brand = typeof obj.brand === "string" ? obj.brand.trim() : "";
  const model = typeof obj.model === "string" ? obj.model.trim() : "";
  const reference = typeof obj.reference_number === "string"
    ? obj.reference_number.trim()
    : typeof obj.reference === "string"
    ? obj.reference.trim()
    : "";

  const confidenceRaw = typeof obj.confidence === "number" ? obj.confidence : NaN;
  const valueCentsRaw = typeof obj.estimated_market_value_cents === "number"
    ? obj.estimated_market_value_cents
    : 0;

  if (!brand || !model) {
    return err({
      code: "upstream_error",
      message: "AI output missing required brand or model.",
      status: 502,
    });
  }

  if (!Number.isFinite(confidenceRaw) || confidenceRaw < 0 || confidenceRaw > 1) {
    return err({
      code: "upstream_error",
      message: "AI output confidence must be between 0 and 1.",
      status: 502,
    });
  }

  const safeValueCents = Number.isFinite(valueCentsRaw) && valueCentsRaw >= 0
    ? Math.round(valueCentsRaw)
    : 0;

  return ok({
    brand,
    model,
    reference_number: reference,
    confidence: Math.round(confidenceRaw * 1000) / 1000,
    estimated_market_value_cents: safeValueCents,
  });
}

export function estimateCostCents(
  provider: "openrouter" | "openai",
  inputTokens: number,
  outputTokens: number,
): number {
  // Conservative integer-cent ceiling per call (minimum 1 cent for billable calls).
  const inRatePerMillionCents = provider === "openrouter" ? 30 : 15;
  const outRatePerMillionCents = provider === "openrouter" ? 120 : 60;
  const exact =
    (Math.max(0, inputTokens) * inRatePerMillionCents +
      Math.max(0, outputTokens) * outRatePerMillionCents) /
    1_000_000;
  return exact <= 0 ? 0 : Math.max(1, Math.ceil(exact));
}

export function matchCatalogWatch(
  candidate: RawAiCandidate,
  catalog: readonly CatalogWatchRow[],
): CatalogWatchRow | null {
  const refNorm = candidate.reference_number.toLowerCase().replace(/[^a-z0-9]/g, "");
  if (refNorm.length >= 4) {
    const exactRef = catalog.find(
      (row) => row.reference.toLowerCase().replace(/[^a-z0-9]/g, "") === refNorm,
    );
    if (exactRef) return exactRef;
  }

  const brandNorm = candidate.brand.toLowerCase().trim();
  const modelNorm = candidate.model.toLowerCase().trim();
  return (
    catalog.find(
      (row) =>
        row.brand.toLowerCase() === brandNorm &&
        (row.model.toLowerCase() === modelNorm ||
          modelNorm.includes(row.line_name.toLowerCase())),
    ) ?? null
  );
}

async function callChatCompletion(params: {
  url: string;
  apiKey: string;
  model: string;
  dataUrl: string;
  timeoutMs: number;
  extraHeaders?: Record<string, string>;
  fetchFn: typeof fetch;
}): Promise<Result<{ content: string; inputTokens: number; outputTokens: number }>> {
  const { url, apiKey, model, dataUrl, timeoutMs, extraHeaders, fetchFn } = params;
  try {
    const response = await fetchFn(url, {
      method: "POST",
      headers: {
        authorization: `Bearer ${apiKey}`,
        "content-type": "application/json",
        ...extraHeaders,
      },
      body: JSON.stringify({
        model,
        temperature: 0.1,
        max_tokens: 300,
        response_format: { type: "json_object" },
        messages: [
          { role: "system", content: SYSTEM_PROMPT },
          {
            role: "user",
            content: [
              { type: "text", text: "Identify this wristwatch." },
              { type: "image_url", image_url: { url: dataUrl } },
            ],
          },
        ],
      }),
      signal: AbortSignal.timeout(timeoutMs),
    });

    if (!response.ok) {
      return err({
        code: "upstream_error",
        message: `AI upstream returned HTTP ${response.status}.`,
        status: 502,
      });
    }

    const payload = (await response.json()) as Record<string, unknown>;
    const choices = Array.isArray(payload.choices) ? payload.choices : [];
    const first = choices[0] as Record<string, unknown> | undefined;
    const message = first?.message as Record<string, unknown> | undefined;
    const content = typeof message?.content === "string" ? message.content : "";

    const usage = payload.usage as Record<string, unknown> | undefined;
    const inputTokens = typeof usage?.prompt_tokens === "number" ? usage.prompt_tokens : 0;
    const outputTokens = typeof usage?.completion_tokens === "number" ? usage.completion_tokens : 0;

    if (!content) {
      return err({
        code: "upstream_error",
        message: "AI upstream returned empty content.",
        status: 502,
      });
    }

    return ok({ content, inputTokens, outputTokens });
  } catch (e) {
    const isTimeout = e instanceof DOMException && e.name === "TimeoutError";
    return err({
      code: "upstream_error",
      message: isTimeout ? "AI identification timed out." : "AI upstream request failed.",
      status: isTimeout ? 504 : 502,
    });
  }
}

export async function runWatchIdentification(params: {
  imageBytes: Uint8Array;
  mime: string;
  config: AiProviderConfig;
  catalog: readonly CatalogWatchRow[];
  fetchFn?: typeof fetch;
}): Promise<Result<AiIdentificationOutcome>> {
  const { imageBytes, mime, config, catalog } = params;
  const fetchFn = params.fetchFn ?? fetch;
  const started = performance.now();

  let binary = "";
  for (let i = 0; i < imageBytes.length; i++) {
    binary += String.fromCharCode(imageBytes[i] ?? 0);
  }
  const dataUrl = `data:${mime};base64,${btoa(binary)}`;

  // 1. Primary: OpenRouter (DeepSeek by default per AGENTS.md).
  if (config.openRouterApiKey) {
    const primary = await callChatCompletion({
      url: "https://openrouter.ai/api/v1/chat/completions",
      apiKey: config.openRouterApiKey,
      model: config.defaultModel,
      dataUrl,
      timeoutMs: config.timeoutMs,
      extraHeaders: {
        "http-referer": "https://timebox.app",
        "x-title": "TimeBox",
      },
      fetchFn,
    });

    if (primary.ok) {
      const parsed = parseAiCandidateJson(primary.value.content);
      if (parsed.ok) {
        return ok({
          candidate: parsed.value,
          provider: "openrouter",
          model: config.defaultModel,
          fallbackUsed: false,
          inputTokens: primary.value.inputTokens,
          outputTokens: primary.value.outputTokens,
          costCents: estimateCostCents(
            "openrouter",
            primary.value.inputTokens,
            primary.value.outputTokens,
          ),
          latencyMs: Math.round(performance.now() - started),
        });
      }
    }
  }

  // 2. Fallback: OpenAI.
  if (config.openAiApiKey) {
    const fallback = await callChatCompletion({
      url: "https://api.openai.com/v1/chat/completions",
      apiKey: config.openAiApiKey,
      model: config.fallbackModel,
      dataUrl,
      timeoutMs: config.timeoutMs,
      fetchFn,
    });

    if (fallback.ok) {
      const parsed = parseAiCandidateJson(fallback.value.content);
      if (parsed.ok) {
        return ok({
          candidate: parsed.value,
          provider: "openai",
          model: config.fallbackModel,
          fallbackUsed: Boolean(config.openRouterApiKey),
          inputTokens: fallback.value.inputTokens,
          outputTokens: fallback.value.outputTokens,
          costCents: estimateCostCents(
            "openai",
            fallback.value.inputTokens,
            fallback.value.outputTokens,
          ),
          latencyMs: Math.round(performance.now() - started),
        });
      }
    }
  }

  // 3. Explicit local/dev deterministic catalog fallback (off in prod unless enabled).
  if (config.allowCatalogFallback && catalog.length > 0) {
    const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", imageBytes.buffer as ArrayBuffer));
    const idx = (digest[0] ?? 0) % catalog.length;
    const picked = catalog[idx]!;
    return ok({
      candidate: {
        brand: picked.brand,
        model: picked.model,
        reference_number: picked.reference,
        confidence: 0.84,
        estimated_market_value_cents: Math.round(Number(picked.estimated_market_value) * 100),
      },
      provider: "catalog",
      model: "deterministic-dev-fallback",
      fallbackUsed: true,
      inputTokens: 0,
      outputTokens: 0,
      costCents: 0,
      latencyMs: Math.round(performance.now() - started),
    });
  }

  return err({
    code: "upstream_error",
    message: "Watch identification providers are unavailable or unconfigured.",
    status: 503,
  });
}
