import type { EbayConfig } from "./scan/ebay.ts";
import { AiError, readTraits } from "./scan/read.ts";
import { Traits } from "./scan/types.ts";

type Env = (name: string) => string | undefined;
const fromDeno: Env = (name) => Deno.env.get(name)?.trim() || undefined;
const number = (value: string | undefined, fallback: number) => {
  const n = Number(value);
  return value && Number.isFinite(n) && n >= 0 ? n : fallback;
};

export interface ScanAiConfig {
  readonly strongModel: string;
  readonly secondModel: string;
  readonly openaiKey?: string;
  readonly timeoutMs: number;
  readonly fetchFn: typeof fetch;
}

/** Two readings of one photo. `second` is null when only one model answered. */
export interface ScanReading {
  readonly strong: Traits;
  readonly second: Traits | null;
  readonly provider: "openai";
  /** Every model that answered, joined with "+". */
  readonly model: string;
  readonly usd: number;
  readonly input_tokens: number;
  readonly output_tokens: number;
  /** True when one of the two failed. */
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

export function scanAiConfig(env: Env = fromDeno): ScanAiConfig {
  return {
    strongModel: env("AI_SCAN_MODEL") ?? "gpt-6.1-terra",
    secondModel: env("AI_SCAN_SECOND_MODEL") ?? "gpt-6-luna",
    openaiKey: env("OPENAI_API_KEY"),
    timeoutMs: Math.max(1000, number(env("AI_TIMEOUT_MS"), 15_000)),
    fetchFn: aiFetch(env),
  };
}

/** Asks both models at once, so the second opinion adds cost but little waiting. */
export async function readTwice(
  photo: { readonly mime: string; readonly bytes: Uint8Array },
  ocr: readonly string[],
  config: ScanAiConfig,
): Promise<ScanReading> {
  // A model that agrees with itself proves nothing, so the same name twice counts as one reader.
  const models = [...new Set([config.strongModel, config.secondModel])];
  const tries = await Promise.allSettled(models.map((model) => readTraits(photo, ocr, { ...config, model })));
  const answers = tries.flatMap((r) => r.status === "fulfilled" ? [r.value] : []);
  const failure = tries.find((r) => r.status === "rejected");
  const [first, other] = answers;
  if (!first) throw failure!.reason;
  if (failure) {
    const reason = failure.reason instanceof AiError ? failure.reason.code : "failed";
    console.warn(JSON.stringify({ level: "warn", event: "ai_scan_one_reader", answered: first.model, reason }));
  }
  return {
    strong: first.traits,
    second: other?.traits ?? null,
    provider: "openai",
    model: answers.map((r) => r.model).join("+"),
    usd: answers.reduce((t, r) => t + r.usd, 0),
    input_tokens: answers.reduce((t, r) => t + r.input_tokens, 0),
    output_tokens: answers.reduce((t, r) => t + r.output_tokens, 0),
    fallbackUsed: Boolean(failure),
  };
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
  return {
    reason,
    timedOut: reason === "timeout",
    costUsd: reason === "timeout" || reason === "bad_reply" ? null : 0,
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
    ebay: clientId && clientSecret ? { clientId, clientSecret, fetchFn: aiFetch(env), searchesByImage: env("EBAY_IMAGE_SEARCH") === "on" } : undefined,
    openaiKey: env("OPENAI_API_KEY") ?? "",
    model: env("AI_PRICE_MODEL") ?? "gpt-6-luna",
    dailyLimit: number(env("AI_PRICE_DAILY_LIMIT"), 10),
    fetchFn: aiFetch(env),
  };
}
