import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
} from "../_shared/http.ts";
import { createAdminClient } from "../_shared/supabase.ts";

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

  try {
    const admin = createAdminClient();
    const { count, error } = await admin
      .from("watch_catalog")
      .select("id", { count: "exact", head: true });

    if (error) {
      return errorResponse(
        { code: "internal_error", message: "Database health check failed.", status: 503 },
        requestId,
      );
    }

    return jsonResponse(
      {
        status: "ok",
        service: "timebox-backend",
        catalog_count: count ?? 0,
        timestamp: new Date().toISOString(),
      },
      200,
      requestId,
    );
  } catch {
    return errorResponse(
      { code: "internal_error", message: "Health check failed.", status: 503 },
      requestId,
    );
  }
});
