import { assertEquals } from "@std/assert";
import {
  parseSuperwallEvent,
  reduceSuperwallEventToEntitlement,
  verifySuperwallSignature,
} from "./superwall.ts";

async function signSvix(
  secret: string,
  svixId: string,
  svixTimestamp: string,
  rawBody: string,
): Promise<string> {
  const rawKey = Uint8Array.from(atob(secret.slice(6)), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "raw",
    rawKey,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(`${svixId}.${svixTimestamp}.${rawBody}`),
  );
  const b64 = btoa(String.fromCharCode(...new Uint8Array(sig)));
  return `v1,${b64}`;
}

Deno.test("verifySuperwallSignature accepts valid Svix signature and rejects tampered/expired", async () => {
  const secret = `whsec_${btoa("test-superwall-webhook-secret-32b")}`;
  const rawBody = JSON.stringify({ type: "initial_purchase" });
  const now = 1_766_000_000;
  const sig = await signSvix(secret, "msg_123", String(now), rawBody);

  const validHeaders = new Headers({
    "svix-id": "msg_123",
    "svix-timestamp": String(now),
    "svix-signature": sig,
  });

  const okRes = await verifySuperwallSignature({
    rawBody,
    headers: validHeaders,
    secret,
    nowSeconds: now + 10,
  });
  assertEquals(okRes.ok, true);

  const tampered = await verifySuperwallSignature({
    rawBody: rawBody + " ",
    headers: validHeaders,
    secret,
    nowSeconds: now + 10,
  });
  assertEquals(tampered.ok, false);

  const replayed = await verifySuperwallSignature({
    rawBody,
    headers: validHeaders,
    secret,
    nowSeconds: now + 600,
  });
  assertEquals(replayed.ok, false);
});

Deno.test("verifySuperwallSignature requires a timestamp on HMAC signatures", async () => {
  const secret = "plain-hmac-secret";
  const rawBody = JSON.stringify({ type: "initial_purchase" });
  const missingTimestamp = await verifySuperwallSignature({
    rawBody,
    headers: new Headers({ "x-superwall-signature": "ab" }),
    secret,
  });
  assertEquals(missingTimestamp.ok, false);
});

Deno.test("parseSuperwallEvent and reducer map PricingCatalog products, renewals, unknown events, and unknown products", () => {
  const parsed = parseSuperwallEvent({
    type: "initial_purchase",
    data: {
      id: "evt_001",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "watchapp.standard.annual.rescue",
      periodType: "TRIAL",
      expirationAt: 1_800_000_000_000,
      originalTransactionId: "tx_999",
      environment: "SANDBOX",
    },
  });
  assertEquals(parsed.ok, true);
  if (!parsed.ok || parsed.value.kind !== "event") return;

  const { row, analyticsEventName } = reduceSuperwallEventToEntitlement(parsed.value.event);
  assertEquals(row.tier, "standard");
  assertEquals(row.plan, "standard_annual");
  assertEquals(row.offer, "rescue");
  assertEquals(row.status, "trialing");
  assertEquals(row.environment, "sandbox");
  assertEquals(analyticsEventName, "trial_started");

  // Ordinary renewal with isTrialConversion: false must be active, never trialing.
  const renewal = parseSuperwallEvent({
    type: "renewal",
    data: {
      id: "evt_renew",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "watchapp.standard.annual",
      periodType: "NORMAL",
      isTrialConversion: false,
      expirationAt: 1_850_000_000_000,
    },
  });
  assertEquals(renewal.ok, true);
  if (!renewal.ok || renewal.value.kind !== "event") return;
  const renewed = reduceSuperwallEventToEntitlement(renewal.value.event);
  assertEquals(renewed.row.status, "active");
  assertEquals(renewed.analyticsEventName, "subscription_started");

  // Unknown event types return ignored (ack 200) instead of failing with 400.
  const unknownType = parseSuperwallEvent({
    type: "test_ping",
    data: { id: "evt_ping" },
  });
  assertEquals(unknownType.ok, true);
  if (unknownType.ok) assertEquals(unknownType.value.kind, "ignored");

  // Unknown product IDs are rejected with 400 rather than silently granting Annual.
  const unknownProduct = parseSuperwallEvent({
    type: "initial_purchase",
    data: {
      id: "evt_bad_prod",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "bogus.product.id",
    },
  });
  assertEquals(unknownProduct.ok, false);

  const expired = parseSuperwallEvent({
    type: "expiration",
    data: {
      id: "evt_002",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "watchapp.standard.annual.rescue",
      expirationAt: 1_800_000_000_000,
    },
  });
  assertEquals(expired.ok, true);
  if (!expired.ok || expired.value.kind !== "event") return;

  const exp = reduceSuperwallEventToEntitlement(expired.value.event);
  assertEquals(exp.row.tier, "free");
  assertEquals(exp.row.plan, "free");
  assertEquals(exp.row.status, "expired");
  assertEquals(exp.analyticsEventName, "subscription_expired");

  const lifetime = parseSuperwallEvent({
    type: "non_renewing_purchase",
    data: {
      id: "evt_life",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "watchapp.standard.lifetime",
      periodType: "NORMAL",
    },
  });
  assertEquals(lifetime.ok, true);
  if (!lifetime.ok || lifetime.value.kind !== "event") return;
  const life = reduceSuperwallEventToEntitlement(lifetime.value.event);
  assertEquals(life.row.plan, "lifetime");
  assertEquals(life.row.status, "active");
  assertEquals(life.row.expires_at, null);

  const refund = parseSuperwallEvent({
    type: "refund",
    data: {
      id: "evt_life_refund",
      originalAppUserId: "11111111-1111-1111-1111-111111111111",
      productId: "watchapp.standard.lifetime",
    },
  });
  assertEquals(refund.ok, true);
  if (!refund.ok || refund.value.kind !== "event") return;
  const refunded = reduceSuperwallEventToEntitlement(refund.value.event);
  assertEquals(refunded.row.tier, "free");
  assertEquals(refunded.row.plan, "free");
  assertEquals(refunded.row.status, "expired");
});
