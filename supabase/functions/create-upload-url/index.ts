import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  parseJsonBody,
} from "../_shared/http.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { extensionForMime, validateUploadRequest } from "../_shared/validation.ts";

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

  const parsedBody = await parseJsonBody(req, 16 * 1024);
  if (!parsedBody.ok) return errorResponse(parsedBody.error, requestId);

  const validated = validateUploadRequest(parsedBody.value);
  if (!validated.ok) return errorResponse(validated.error, requestId);

  const { bucket, contentType } = validated.value;
  const ext = extensionForMime(contentType);
  const objectPath = `${auth.value.userId}/${crypto.randomUUID()}.${ext}`;

  const admin = createAdminClient();
  const { data, error } = await admin.storage
    .from(bucket)
    .createSignedUploadUrl(objectPath);

  if (error || !data) {
    return errorResponse(
      { code: "internal_error", message: "Could not issue signed upload URL.", status: 500 },
      requestId,
    );
  }

  return jsonResponse(
    {
      bucket,
      path: objectPath,
      signed_url: data.signedUrl,
      token: data.token,
      content_type: contentType,
    },
    200,
    requestId,
  );
});
