import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  readBoundedText,
} from "../_shared/http.ts";
import { createAdminClient } from "../_shared/supabase.ts";
import {
  parseSuperwallEvent,
  reduceSuperwallEventToEntitlement,
  verifySuperwallSignature,
} from "../_shared/superwall.ts";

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

  const secret = Deno.env.get("SUPERWALL_WEBHOOK_SECRET")?.trim();
  if (!secret) {
    return errorResponse(
      { code: "internal_error", message: "SUPERWALL_WEBHOOK_SECRET is not configured.", status: 500 },
      requestId,
    );
  }

  const rawBodyResult = await readBoundedText(req, 512 * 1024);
  if (!rawBodyResult.ok) return errorResponse(rawBodyResult.error, requestId);
  const rawBody = rawBodyResult.value;

  const verified = await verifySuperwallSignature({
    rawBody,
    headers: req.headers,
    secret,
  });
  if (!verified.ok) {
    logStructured("warn", "superwall_webhook_rejected", {
      request_id: requestId,
      reason: verified.error.message,
    });
    return errorResponse(verified.error, requestId);
  }

  let parsedJson: Record<string, unknown>;
  try {
    const obj: unknown = JSON.parse(rawBody);
    if (typeof obj !== "object" || obj === null || Array.isArray(obj)) {
      return errorResponse(
        { code: "bad_request", message: "Webhook payload must be a JSON object.", status: 400 },
        requestId,
      );
    }
    parsedJson = obj as Record<string, unknown>;
  } catch {
    return errorResponse(
      { code: "bad_request", message: "Invalid webhook JSON.", status: 400 },
      requestId,
    );
  }

  const eventResult = parseSuperwallEvent(parsedJson);
  if (!eventResult.ok) return errorResponse(eventResult.error, requestId);

  if (eventResult.value.kind === "ignored") {
    return jsonResponse(
      {
        status: "ignored",
        event_id: eventResult.value.eventId,
        event_type: eventResult.value.rawType,
      },
      200,
      requestId,
    );
  }

  const event = eventResult.value.event;
  const { row, analyticsEventName } = reduceSuperwallEventToEntitlement(event);

  const admin = createAdminClient();
  const { data, error } = await admin.rpc("apply_superwall_webhook_event", {
    p_event_id: event.eventId,
    p_event_type: event.type,
    p_event_at: event.eventAtIso,
    p_user_id: event.userId,
    p_payload: parsedJson,
    p_tier: row.tier,
    p_plan: row.plan,
    p_offer: row.offer,
    p_status: row.status,
    p_product_id: row.product_id,
    p_expires_at: row.expires_at,
    p_trial_ends_at: row.trial_ends_at,
    p_original_transaction_id: row.original_transaction_id,
    p_environment: row.environment,
    p_analytics_event_name: analyticsEventName,
  });

  if (error || !data) {
    logStructured("error", "superwall_webhook_apply_failed", {
      request_id: requestId,
      event_id: event.eventId,
      error: error?.message ?? "unknown",
    });
    return errorResponse(
      { code: "internal_error", message: "Failed to apply webhook event.", status: 500 },
      requestId,
    );
  }

  if (data.status === "user_not_found") {
    return errorResponse(
      { code: "not_found", message: "Target user profile not found.", status: 404 },
      requestId,
    );
  }

  logStructured("info", "superwall_webhook_applied", {
    request_id: requestId,
    event_id: event.eventId,
    user_id: event.userId,
    status: data.status,
  });

  return jsonResponse(data, 200, requestId);
});
