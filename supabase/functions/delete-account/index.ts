import {
  createRequestId,
  errorResponse,
  handlePreflight,
  jsonResponse,
  logStructured,
  parseJsonBody,
} from "../_shared/http.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";
import { AllowedBucket } from "../_shared/validation.ts";

const USER_BUCKETS: readonly AllowedBucket[] = [
  "watch-photos",
  "feed-photos",
  "avatars",
];

async function purgePrefix(
  admin: ReturnType<typeof createAdminClient>,
  bucket: AllowedBucket,
  prefix: string,
  depth = 0,
): Promise<number> {
  if (depth > 8) return 0;
  let removed = 0;
  let offset = 0;

  while (true) {
    const { data: entries, error } = await admin.storage
      .from(bucket)
      .list(prefix, { limit: 100, offset });

    if (error || !entries || entries.length === 0) break;

    const files: string[] = [];
    const subfolders: string[] = [];
    for (const entry of entries) {
      if (!entry.name) continue;
      const fullPath = `${prefix}/${entry.name}`;
      if (entry.id === null) {
        subfolders.push(fullPath);
      } else {
        files.push(fullPath);
      }
    }

    for (const sub of subfolders) {
      removed += await purgePrefix(admin, bucket, sub, depth + 1);
    }

    if (files.length > 0) {
      const { error: removeError } = await admin.storage.from(bucket).remove(files);
      if (removeError) {
        logStructured("warn", "storage_purge_remove_failed", {
          bucket,
          prefix,
          error: removeError.message,
        });
        break;
      }
      removed += files.length;
    }

    if (entries.length < 100) break;
    if (files.length === 0) {
      offset += entries.length;
    }
  }
  return removed;
}

async function purgeUserBucket(
  admin: ReturnType<typeof createAdminClient>,
  bucket: AllowedBucket,
  userId: string,
): Promise<number> {
  return await purgePrefix(admin, bucket, userId, 0);
}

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

  const parsed = await parseJsonBody(req, 4096);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);

  if (parsed.value.confirm !== "DELETE") {
    return errorResponse(
      {
        code: "bad_request",
        message: 'Account deletion requires {"confirm":"DELETE"}.',
        status: 400,
      },
      requestId,
    );
  }

  const userId = auth.value.userId;
  const admin = createAdminClient();

  let purgedFiles = 0;
  for (const bucket of USER_BUCKETS) {
    purgedFiles += await purgeUserBucket(admin, bucket, userId);
  }

  // Record anonymized deletion event before removing auth user.
  await admin.from("events").insert({
    user_id: null,
    name: "account_deleted",
    properties: { purged_files: String(purgedFiles) },
  });

  const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
  if (deleteError) {
    logStructured("error", "account_deletion_failed", {
      request_id: requestId,
      user_id: userId,
      error: deleteError.message,
    });
    return errorResponse(
      { code: "internal_error", message: "Failed to delete account.", status: 500 },
      requestId,
    );
  }

  logStructured("info", "account_deleted", {
    request_id: requestId,
    purged_files: purgedFiles,
  });

  return jsonResponse(
    { deleted: true, purged_files: purgedFiles },
    200,
    requestId,
  );
});
