import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
} from "../_shared/http.ts";
import { requireUser } from "../_shared/supabase.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  const preflight = handlePreflight(req);
  if (preflight) return preflight;

  const requestId = createRequestId(req);
  if (req.method !== "GET") {
    return errorResponse(
      { code: "method_not_allowed", message: "Use GET.", status: 405 },
      requestId,
    );
  }

  const auth = await requireUser(req);
  if (!auth.ok) return errorResponse(auth.error, requestId);

  const { data, error } = await auth.value.userClient.rpc("get_my_entitlement_summary");
  if (error) {
    return errorResponse(
      { code: "internal_error", message: "Failed to load entitlement summary.", status: 500 },
      requestId,
    );
  }

  if (
    typeof data !== "object" ||
    data === null ||
    Array.isArray(data) ||
    typeof (data as { plan?: unknown }).plan !== "string" ||
    typeof (data as { status?: unknown }).status !== "string"
  ) {
    return errorResponse(
      { code: "internal_error", message: "Entitlement summary was incomplete.", status: 500 },
      requestId,
    );
  }

  return jsonResponse(data, 200, requestId);
});
