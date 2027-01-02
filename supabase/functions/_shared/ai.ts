import type { TextSearchConfig } from "./scan/text_search.ts";
import { logStructured } from "./http.ts";
import type { EbayConfig } from "./scan/ebay.ts";
import type { LookupConfig } from "./scan/lookup.ts";
import type { FollowUpTalk } from "./scan/follow_up.ts";
import { AiError, type CasebackPhoto, type PhotoPages, type Reading, readTraits, scanVendor } from "./scan/read.ts";

type Env = (name: string) => string | undefined;
const fromDeno: Env = (name) => Deno.env.get(name)?.trim() || undefined;
const number = (value: string | undefined, fallback: number) => {
  const n = Number(value);
  return value && Number.isFinite(n) && n >= 0 ? n : fallback;
};

export interface ScanAiConfig {
  readonly model: string;
  /** Reads the photo when `model` fails. */
  readonly fallbackModel: string;
  readonly openaiKey?: string;
  readonly openrouterKey?: string;
  readonly timeoutMs: number;
  readonly fetchFn: typeof fetch;
}

/** What the AI read from one photo. */
export interface ScanReading extends Reading {
  readonly provider: "openai" | "openrouter";
  /** True when the first model failed and the fallback answered. */
  readonly fallbackUsed: boolean;
}

/**
 * Local tests only: sends AI calls to supabase/scripts/ai-standin.py. A hosted project's
 * SUPABASE_URL is https, so the setting does nothing there even if someone deploys it.
 */
export function aiFetch(env: Env = fromDeno): typeof fetch {
  const standIn = env("LOCAL_AI_STANDIN_URL");
  if (!standIn || !env("SUPABASE_URL")?.startsWith("http://")) return fetch;
  return (input, init) => {
    const url = new URL(input instanceof Request ? input.url : input);
    return fetch(new URL(url.pathname + url.search, standIn), init);
  };
}

/** Other vendor's reader, so one account outage does not stop every scan. */
export function defaultFallbackModel(model: string): string {
  return scanVendor(model) === "openrouter" ? "gpt-6.2-sol" : "google/gemini-4-hydrogen";
}

export function scanAiConfig(env: Env = fromDeno): ScanAiConfig {
  const model = env("AI_SCAN_MODEL") ?? "gpt-6.2-sol";
  return {
    model,
    fallbackModel: env("AI_SCAN_FALLBACK_MODEL") ?? defaultFallbackModel(model),
    openaiKey: env("OPENAI_API_KEY"),
    openrouterKey: env("OPENROUTER_API_KEY"),
    timeoutMs: Math.max(1000, number(env("AI_TIMEOUT_MS"), 15_000)),
    fetchFn: aiFetch(env),
  };
}

/** Undefined with no Google key, so no photo leaves for Google until a project sets one. */
export function lookupConfig(env: Env = fromDeno): LookupConfig | undefined {
  const key = env("GOOGLE_VISION_API_KEY");
  return key ? { key, timeoutMs: 8_000, fetchFn: aiFetch(env) } : undefined;
}

export function textSearchConfig(env: Env = fromDeno): TextSearchConfig | undefined {
  const openaiKey = env("OPENAI_API_KEY");
  return openaiKey ? { openaiKey, model: priceAiConfig(env).model, timeoutMs: 15_000, fetchFn: aiFetch(env) } : undefined;
}

/** Off unless a project asks for it. A kept photo still goes with the daily sweep. */
export const keepFailedScanPhotos = (env: Env = fromDeno): boolean => env("SCAN_KEEP_FAILED_PHOTOS") === "true";

export async function readPhoto(
  photo: { readonly mime: string; readonly bytes: Uint8Array },
  ocr: readonly string[],
  config: ScanAiConfig,
  pages?: PhotoPages,
  talk?: FollowUpTalk,
  caseback?: CasebackPhoto,
): Promise<ScanReading> {
  const read = async (model: string, fallbackUsed: boolean): Promise<ScanReading> => ({
    ...await readTraits(photo, ocr, { ...config, model }, pages, talk, caseback),
    provider: model.includes("/") ? "openrouter" : "openai",
    fallbackUsed,
  });
  try {
    return await read(config.model, false);
  } catch (primaryErr) {
    // Same vendor: another model meets the same refused key or empty balance.
    // The other vendor can still answer, so a cross-vendor fallback still runs.
    const sameVendor = scanVendor(config.model) === scanVendor(config.fallbackModel);
    if (
      sameVendor && primaryErr instanceof AiError &&
      ["no_key", "bad_key", "no_credits"].includes(primaryErr.code)
    ) {
      throw primaryErr;
    }
    if (config.fallbackModel === config.model) throw primaryErr;
    const primaryCost = aiFailure(primaryErr).costUsd;
    try {
      const spare = await read(config.fallbackModel, true);
      logStructured("warn", "ai_scan_fallback", {
        answered: spare.model,
        reason: primaryErr instanceof AiError ? primaryErr.code : "failed",
      });
      // Include exact billed cost from the first call, or a conservative estimate when it timed out.
      const extraUsd = primaryCost === null ? spare.usd : primaryCost;
      return extraUsd > 0 ? { ...spare, usd: spare.usd + extraUsd } : spare;
    } catch (fallbackErr) {
      const fallbackFail = aiFailure(fallbackErr);
      // Never drop primary spend when the fallback fails with $0 (for example, rate limited).
      if (primaryCost === null || (primaryCost > 0 && fallbackFail.costUsd !== null)) {
        const totalCost = primaryCost === null || fallbackFail.costUsd === null
          ? null
          : primaryCost + fallbackFail.costUsd;
        const code = fallbackErr instanceof AiError ? fallbackErr.code : "failed";
        const status = fallbackErr instanceof AiError ? fallbackErr.status : undefined;
        throw new AiError(code, fallbackFail.detail, status, totalCost);
      }
      throw fallbackErr;
    }
  }
}

export interface AiFailure {
  readonly reason: string;
  readonly timedOut: boolean;
  /** 0 when nothing was billed, null when the provider may have billed us without saying how much. */
  readonly costUsd: number | null;
  /** For logs. It names our provider account, so it is not shown to a person. */
  readonly detail: string;
}

export function aiFailure(e: unknown): AiFailure {
  const reason = e instanceof AiError ? e.code : "failed";
  const costUsd = e instanceof AiError && e.costUsd !== undefined
    ? e.costUsd
    : reason === "timeout" || reason === "bad_reply" ? null : 0;
  return {
    reason,
    timedOut: reason === "timeout",
    costUsd,
    detail: e instanceof Error ? e.message : String(e),
  };
}

/** True when the provider refused our account, so the same request can work later. */
export function isAccountFailure(e: unknown): boolean {
  return e instanceof AiError &&
    ["no_key", "bad_key", "no_credits", "rate_limited", "model_unavailable", "no_price"].includes(e.code);
}

export interface ArtworkConfig {
  readonly openaiKey: string;
  readonly model: string;
  readonly quality: string;
  readonly dailyLimit: number;
  readonly fetchFn: typeof fetch;
}

export function artworkConfig(env: Env = fromDeno): ArtworkConfig {
  return {
    openaiKey: env("OPENAI_API_KEY") ?? "",
    model: env("AI_ARTWORK_MODEL") ?? "gpt-image-2.5-sunburst",
    quality: env("AI_ARTWORK_QUALITY") ?? "low",
    dailyLimit: number(env("AI_ARTWORK_DAILY_LIMIT"), 5),
    fetchFn: aiFetch(env),
  };
}

export interface PriceAiConfig {
  readonly openaiKey: string;
  readonly ebay?: EbayConfig;
  readonly model: string;
  readonly dailyLimit: number;
  readonly fetchFn: typeof fetch;
}

export function priceAiConfig(env: Env = fromDeno): PriceAiConfig {
  const clientId = env("EBAY_CLIENT_ID"), clientSecret = env("EBAY_CLIENT_SECRET");
  return {
    ebay: clientId && clientSecret ? { clientId, clientSecret, fetchFn: aiFetch(env) } : undefined,
    openaiKey: env("OPENAI_API_KEY") ?? "",
    model: env("AI_PRICE_MODEL") ?? "gpt-6-luna",
    dailyLimit: number(env("AI_PRICE_DAILY_LIMIT"), 10),
    fetchFn: aiFetch(env),
  };
}
