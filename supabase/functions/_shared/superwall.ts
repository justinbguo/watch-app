import {
  EntitlementOffer,
  EntitlementPlan,
  EntitlementStatus,
  EntitlementTier,
  err,
  ok,
  PRICING_CATALOG_PRODUCTS,
  Result,
} from "./types.ts";
import { isUuid } from "./validation.ts";

export const WEBHOOK_MAX_AGE_SECONDS = 300;

export type SuperwallEventType =
  | "initial_purchase"
  | "renewal"
  | "product_change"
  | "uncancellation"
  | "non_renewing_purchase"
  | "cancellation"
  | "expiration"
  | "billing_issue"
  | "refund"
  | "revoke";

export interface SuperwallWebhookEvent {
  readonly eventId: string;
  readonly type: SuperwallEventType;
  readonly eventAtIso: string;
  readonly userId: string;
  readonly productId: string;
  readonly isTrial: boolean;
  readonly expiresAtIso: string | null;
  readonly trialEndsAtIso: string | null;
  readonly originalTransactionId: string | null;
  readonly environment: "sandbox" | "production";
}

export type ParsedSuperwallPayload =
  | { readonly kind: "event"; readonly event: SuperwallWebhookEvent }
  | { readonly kind: "ignored"; readonly eventId: string; readonly rawType: string };

export interface EntitlementUpsertRow {
  readonly user_id: string;
  readonly tier: EntitlementTier;
  readonly plan: EntitlementPlan;
  readonly offer: EntitlementOffer;
  readonly status: EntitlementStatus;
  readonly product_id: string | null;
  readonly expires_at: string | null;
  readonly trial_ends_at: string | null;
  readonly original_transaction_id: string | null;
  readonly environment: "sandbox" | "production";
  readonly source: "superwall";
}

const KNOWN_EVENT_TYPES: ReadonlySet<string> = new Set<SuperwallEventType>([
  "initial_purchase",
  "renewal",
  "product_change",
  "uncancellation",
  "non_renewing_purchase",
  "cancellation",
  "expiration",
  "billing_issue",
  "refund",
  "revoke",
]);

function timingSafeEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  }
  return diff === 0;
}

function base64ToBytes(encoded: string): Uint8Array | null {
  try {
    const raw = atob(encoded);
    const bytes = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) {
      bytes[i] = raw.charCodeAt(i);
    }
    return bytes;
  } catch {
    return null;
  }
}

function hexToBytes(hex: string): Uint8Array | null {
  if (hex.length === 0 || hex.length % 2 !== 0 || !/^[0-9a-fA-F]+$/.test(hex)) {
    return null;
  }
  const bytes = new Uint8Array(hex.length / 2);
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = Number.parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

async function computeHmacSha256(keyBytes: Uint8Array, message: string): Promise<Uint8Array> {
  const cryptoKey = await crypto.subtle.importKey(
    "raw",
    keyBytes.buffer as ArrayBuffer,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "HMAC",
    cryptoKey,
    new TextEncoder().encode(message),
  );
  return new Uint8Array(sig);
}

/**
 * Supports Svix headers (Superwall's production webhook transport: svix-id,
 * svix-timestamp, svix-signature with whsec_ secret) as well as plain
 * x-superwall-signature (hex HMAC-SHA256 of "<ts>.<body>") with a required
 * x-superwall-timestamp inside the replay window.
 */
export async function verifySuperwallSignature(params: {
  rawBody: string;
  headers: Headers;
  secret: string;
  nowSeconds?: number;
}): Promise<Result<true>> {
  const { rawBody, headers, secret } = params;
  const nowSeconds = params.nowSeconds ?? Math.floor(Date.now() / 1000);

  const svixId = headers.get("svix-id")?.trim();
  const svixTs = headers.get("svix-timestamp")?.trim();
  const svixSig = headers.get("svix-signature")?.trim();

  if (svixId && svixTs && svixSig) {
    const tsNum = Number.parseInt(svixTs, 10);
    if (!Number.isFinite(tsNum) || Math.abs(nowSeconds - tsNum) > WEBHOOK_MAX_AGE_SECONDS) {
      return err({
        code: "unauthorized",
        message: "Webhook timestamp outside allowed replay window.",
        status: 401,
      });
    }

    const secretRaw = secret.startsWith("whsec_") ? secret.slice(6) : secret;
    const keyBytes = secret.startsWith("whsec_")
      ? base64ToBytes(secretRaw)
      : new TextEncoder().encode(secretRaw);

    if (!keyBytes) {
      return err({
        code: "internal_error",
        message: "Invalid webhook secret encoding.",
        status: 500,
      });
    }

    const expected = await computeHmacSha256(keyBytes, `${svixId}.${svixTs}.${rawBody}`);
    const candidates = svixSig.split(/\s+/).filter(Boolean);
    for (const candidate of candidates) {
      const [version, b64] = candidate.split(",", 2);
      if (version !== "v1" || !b64) continue;
      const decoded = base64ToBytes(b64);
      if (decoded && timingSafeEqual(expected, decoded)) {
        return ok(true);
      }
    }

    return err({
      code: "unauthorized",
      message: "Invalid Svix webhook signature.",
      status: 401,
    });
  }

  const hexSig = headers.get("x-superwall-signature")?.trim();
  if (hexSig) {
    const tsHeader = headers.get("x-superwall-timestamp")?.trim();
    if (!tsHeader) {
      return err({
        code: "unauthorized",
        message: "Missing webhook timestamp header.",
        status: 401,
      });
    }
    const tsNum = Number.parseInt(tsHeader, 10);
    if (!Number.isFinite(tsNum) || Math.abs(nowSeconds - tsNum) > WEBHOOK_MAX_AGE_SECONDS) {
      return err({
        code: "unauthorized",
        message: "Webhook timestamp outside allowed replay window.",
        status: 401,
      });
    }
    const provided = hexToBytes(hexSig.replace(/^sha256=/i, ""));
    if (!provided) {
      return err({
        code: "unauthorized",
        message: "Malformed webhook signature.",
        status: 401,
      });
    }
    const payloadToSign = tsHeader ? `${tsHeader}.${rawBody}` : rawBody;
    const expected = await computeHmacSha256(
      new TextEncoder().encode(secret),
      payloadToSign,
    );
    if (timingSafeEqual(expected, provided)) {
      return ok(true);
    }
    return err({
      code: "unauthorized",
      message: "Invalid webhook signature.",
      status: 401,
    });
  }

  return err({
    code: "unauthorized",
    message: "Missing webhook signature header.",
    status: 401,
  });
}

function asIsoDate(value: unknown): string | null {
  if (typeof value === "number" && Number.isFinite(value) && value > 0) {
    const ms = value > 1e12 ? value : value * 1000;
    return new Date(ms).toISOString();
  }
  if (typeof value === "string" && value.trim().length > 0) {
    const parsed = Date.parse(value);
    if (!Number.isNaN(parsed)) {
      return new Date(parsed).toISOString();
    }
  }
  return null;
}

export function parseSuperwallEvent(
  body: Record<string, unknown>,
): Result<ParsedSuperwallPayload> {
  const data = (
    typeof body.data === "object" && body.data !== null && !Array.isArray(body.data)
      ? body.data
      : body
  ) as Record<string, unknown>;

  const eventId = typeof data.id === "string"
    ? data.id.trim()
    : typeof body.id === "string"
    ? body.id.trim()
    : "";

  const rawType = (typeof body.type === "string" ? body.type : typeof data.name === "string" ? data.name : "")
    .trim()
    .toLowerCase();

  const userId = typeof data.originalAppUserId === "string"
    ? data.originalAppUserId.trim()
    : typeof data.app_user_id === "string"
    ? data.app_user_id.trim()
    : typeof data.user_id === "string"
    ? data.user_id.trim()
    : "";

  const productId = typeof data.productId === "string"
    ? data.productId.trim()
    : typeof data.product_id === "string"
    ? data.product_id.trim()
    : "";

  if (!eventId) {
    return err({ code: "bad_request", message: "Missing webhook event id.", status: 400 });
  }
  if (!KNOWN_EVENT_TYPES.has(rawType)) {
    // Return 200-ackable ignored state so Svix does not retry non-entitlement events forever.
    return ok({ kind: "ignored", eventId, rawType });
  }
  if (!isUuid(userId)) {
    return err({
      code: "bad_request",
      message: "Webhook user id must be a valid UUID.",
      status: 400,
    });
  }
  if (!productId || !(productId in PRICING_CATALOG_PRODUCTS)) {
    return err({
      code: "bad_request",
      message: `Unknown product_id: ${productId || "(empty)"}`,
      status: 400,
    });
  }

  const periodType = typeof data.periodType === "string"
    ? data.periodType.toLowerCase()
    : typeof data.period_type === "string"
    ? data.period_type.toLowerCase()
    : "";
  const isTrial = periodType === "trial";

  const eventAtIso =
    asIsoDate(body.timestamp ?? data.ts ?? data.purchasedAt ?? data.purchased_at_ms) ??
    new Date().toISOString();
  const expiresAtIso = asIsoDate(data.expirationAt ?? data.expiration_at_ms ?? data.expires_at);
  const trialEndsAtIso = isTrial ? expiresAtIso : null;

  const originalTransactionId = typeof data.originalTransactionId === "string"
    ? data.originalTransactionId
    : typeof data.original_transaction_id === "string"
    ? data.original_transaction_id
    : null;

  const rawEnv = typeof data.environment === "string" ? data.environment.toLowerCase() : "production";
  const environment: "sandbox" | "production" = rawEnv === "sandbox" ? "sandbox" : "production";

  return ok({
    kind: "event",
    event: {
      eventId,
      type: rawType as SuperwallEventType,
      eventAtIso,
      userId,
      productId,
      isTrial,
      expiresAtIso,
      trialEndsAtIso,
      originalTransactionId,
      environment,
    },
  });
}

export function reduceSuperwallEventToEntitlement(
  event: SuperwallWebhookEvent,
): { row: EntitlementUpsertRow; analyticsEventName: string } {
  const mapped = PRICING_CATALOG_PRODUCTS[event.productId];
  if (!mapped) {
    throw new Error(`Unmapped Superwall product_id: ${event.productId}`);
  }

  switch (event.type) {
    case "initial_purchase":
    case "renewal":
    case "product_change":
    case "uncancellation":
    case "non_renewing_purchase": {
      const status: EntitlementStatus = event.isTrial ? "trialing" : "active";
      return {
        row: {
          user_id: event.userId,
          tier: mapped.tier,
          plan: mapped.plan,
          offer: mapped.offer,
          status,
          product_id: event.productId,
          expires_at: event.expiresAtIso,
          trial_ends_at: event.trialEndsAtIso,
          original_transaction_id: event.originalTransactionId,
          environment: event.environment,
          source: "superwall",
        },
        analyticsEventName: status === "trialing" ? "trial_started" : "subscription_started",
      };
    }

    case "cancellation": {
      return {
        row: {
          user_id: event.userId,
          tier: mapped.tier,
          plan: mapped.plan,
          offer: mapped.offer,
          status: "canceled",
          product_id: event.productId,
          expires_at: event.expiresAtIso,
          trial_ends_at: event.trialEndsAtIso,
          original_transaction_id: event.originalTransactionId,
          environment: event.environment,
          source: "superwall",
        },
        analyticsEventName: "subscription_canceled",
      };
    }

    case "expiration":
    case "billing_issue":
    case "refund":
    case "revoke": {
      return {
        row: {
          user_id: event.userId,
          tier: "free",
          plan: "free",
          offer: "list_price",
          status: "expired",
          product_id: event.productId,
          expires_at: event.expiresAtIso,
          trial_ends_at: null,
          original_transaction_id: event.originalTransactionId,
          environment: event.environment,
          source: "superwall",
        },
        analyticsEventName: "subscription_expired",
      };
    }

    default: {
      const _exhaustive: never = event.type;
      throw new Error(`Unhandled event type: ${_exhaustive}`);
    }
  }
}
