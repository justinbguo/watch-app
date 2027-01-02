import type { Result } from "./types.ts";
import { err, ok } from "./types.ts";

/** The RPC derives the limit from verified, unexpired paid entitlements, including trials. */
export async function requirePriceAccess(client: {
  rpc(name: string): PromiseLike<{ data: unknown; error: unknown }>;
}): Promise<Result<true>> {
  const { data, error } = await client.rpc("get_my_entitlement_summary");
  if (error || !data || typeof data !== "object" || !("watch_limit" in data)) {
    return err({ code: "internal_error", message: "Could not verify price access.", status: 500 });
  }
  if (data.watch_limit !== null) {
    return err({ code: "forbidden", message: "A paid plan is required to find watch prices.", status: 403 });
  }
  return ok(true);
}
