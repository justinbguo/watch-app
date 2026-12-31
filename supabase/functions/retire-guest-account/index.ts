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

async function userFromAccessToken(token: string) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")?.trim();
  if (!supabaseUrl || !anonKey) {
    throw new Error("Missing SUPABASE_URL or SUPABASE_ANON_KEY.");
  }
  const { createClient } = await import("@supabase/supabase-js");
  const client = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return await client.auth.getUser(token);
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

  if (auth.value.isAnonymous) {
    return errorResponse(
      {
        code: "forbidden",
        message: "Only a signed-in account can retire a guest session.",
        status: 403,
      },
      requestId,
    );
  }

  const parsed = await parseJsonBody(req, 8192);
  if (!parsed.ok) return errorResponse(parsed.error, requestId);

  const guestToken = parsed.value.guest_access_token;
  if (typeof guestToken !== "string" || guestToken.trim().length === 0) {
    return errorResponse(
      {
        code: "bad_request",
        message: 'Guest cleanup requires {"guest_access_token":"..."}.',
        status: 400,
      },
      requestId,
    );
  }

  const guest = await userFromAccessToken(guestToken.trim());
  if (guest.error || !guest.data.user) {
    return errorResponse(
      {
        code: "unauthorized",
        message: "Guest session token is invalid or expired.",
        status: 401,
      },
      requestId,
    );
  }

  const guestUser = guest.data.user;
  if (!guestUser.is_anonymous) {
    return errorResponse(
      {
        code: "forbidden",
        message: "Only an anonymous guest account can be retired.",
        status: 403,
      },
      requestId,
    );
  }

  if (guestUser.id === auth.value.userId) {
    return jsonResponse({ retired: false, reason: "same_account" }, 200, requestId);
  }

  const admin = createAdminClient();
  let purgedFiles = 0;
  for (const bucket of USER_BUCKETS) {
    purgedFiles += await purgePrefix(admin, bucket, guestUser.id, 0);
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(guestUser.id);
  if (deleteError) {
    const missing = /not found|user not found/i.test(deleteError.message);
    if (!missing) {
      logStructured("error", "guest_retire_failed", {
        request_id: requestId,
        guest_id: guestUser.id,
        error: deleteError.message,
      });
      return errorResponse(
        { code: "internal_error", message: "Failed to retire guest account.", status: 500 },
        requestId,
      );
    }
  }

  await admin.from("events").insert({
    user_id: auth.value.userId,
    name: "guest_account_retired",
    properties: { purged_files: String(purgedFiles) },
  });

  logStructured("info", "guest_account_retired", {
    request_id: requestId,
    purged_files: purgedFiles,
  });

  return jsonResponse(
    { retired: true, purged_files: purgedFiles },
    200,
    requestId,
  );
});
