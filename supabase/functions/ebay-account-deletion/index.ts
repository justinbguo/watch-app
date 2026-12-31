import { challengeResponse } from "../_shared/ebay_deletion.ts";
import { createRequestId, errorResponse, jsonResponse } from "../_shared/http.ts";

// eBay calls this without a login. We store no eBay user data (0070), so a notice needs only a 200.
// If that changes, check the x-ebay-signature header and delete the user's data here.
Deno.serve(async (req: Request): Promise<Response> => {
  const requestId = createRequestId(req);
  if (req.method === "POST") {
    // The body names an eBay user, so it is neither read nor logged.
    await req.body?.cancel();
    return jsonResponse({ received: true }, 200, requestId);
  }
  if (req.method !== "GET") {
    return errorResponse({ code: "method_not_allowed", message: "Use GET or POST.", status: 405 }, requestId);
  }
  const code = new URL(req.url).searchParams.get("challenge_code");
  if (!code) {
    return errorResponse({ code: "bad_request", message: "challenge_code is required.", status: 400 }, requestId);
  }
  const token = Deno.env.get("EBAY_VERIFICATION_TOKEN")?.trim(), base = Deno.env.get("SUPABASE_URL");
  if (!token || !base) {
    return errorResponse({ code: "internal_error", message: "Not set up.", status: 503 }, requestId);
  }
  // Must match the URL saved on eBay exactly. Behind the gateway, req.url is not that URL.
  const endpoint = `${base}/functions/v1/ebay-account-deletion`;
  return jsonResponse({ challengeResponse: await challengeResponse(code, token, endpoint) }, 200, requestId);
});
