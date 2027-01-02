import { assertEquals } from "@std/assert";
import { requirePriceAccess } from "./price_access.ts";

Deno.test("pricing uses effective server access, never the client plan or raw subscription status", async () => {
  for (const [data, allowed] of [
    [{ plan: "standard_annual", status: "trialing", watch_limit: null }, true],
    [{ plan: "lifetime", status: "active", watch_limit: null }, true],
    [{ plan: "standard_monthly", status: "canceled", watch_limit: null }, true],
    [{ plan: "free", status: "active", watch_limit: 10 }, false],
    [{ plan: "standard_annual", status: "expired", watch_limit: 10 }, false],
    [{ plan: "standard_annual", status: "active" }, false],
    [null, false],
  ] as const) {
    const result = await requirePriceAccess({ rpc: (name) => {
      assertEquals(name, "get_my_entitlement_summary");
      return Promise.resolve({ data, error: null });
    } });
    assertEquals(result.ok, allowed);
  }
});

Deno.test("pricing fails closed on entitlement lookup errors", async () => {
  const result = await requirePriceAccess({ rpc: () => Promise.resolve({ data: { watch_limit: null }, error: "offline" }) });
  assertEquals(result.ok, false);
  if (!result.ok) assertEquals(result.error.status, 500);
});
