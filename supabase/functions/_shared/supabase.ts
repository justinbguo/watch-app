import { createClient, SupabaseClient } from "@supabase/supabase-js";
import { err, ok, Result } from "./types.ts";

export interface AuthenticatedContext {
  readonly userId: string;
  readonly isAnonymous: boolean;
  readonly userClient: SupabaseClient;
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name)?.trim();
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

export function createAdminClient(): SupabaseClient {
  return createClient(
    requiredEnv("SUPABASE_URL"),
    requiredEnv("SUPABASE_SERVICE_ROLE_KEY"),
    {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
      },
    },
  );
}

export async function requireUser(
  req: Request,
): Promise<Result<AuthenticatedContext>> {
  const authHeader = req.headers.get("authorization");
  if (!authHeader || !authHeader.toLowerCase().startsWith("bearer ")) {
    return err({
      code: "unauthorized",
      message: "Missing Bearer authorization token.",
      status: 401,
    });
  }

  const token = authHeader.slice(7).trim();
  if (token.length === 0) {
    return err({
      code: "unauthorized",
      message: "Empty Bearer authorization token.",
      status: 401,
    });
  }

  const supabaseUrl = requiredEnv("SUPABASE_URL");
  const anonKey = requiredEnv("SUPABASE_ANON_KEY");

  const userClient = createClient(supabaseUrl, anonKey, {
    global: {
      headers: {
        Authorization: `Bearer ${token}`,
      },
    },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
    },
  });

  const { data, error } = await userClient.auth.getUser(token);
  if (error || !data.user) {
    return err({
      code: "unauthorized",
      message: "Invalid or expired session token.",
      status: 401,
    });
  }

  return ok({
    userId: data.user.id,
    isAnonymous: Boolean(data.user.is_anonymous),
    userClient,
  });
}
