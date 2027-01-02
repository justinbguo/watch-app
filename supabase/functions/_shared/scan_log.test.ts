import { assertEquals } from "@std/assert";
import type { SupabaseClient } from "@supabase/supabase-js";
import { ScanLog } from "./scan_log.ts";

const request = { functionName: "identify-watch", requestId: "req-12345678", userId: "u1" };

Deno.test("steps are saved together, and a late scan id reaches every row", async () => {
  // deno-lint-ignore no-explicit-any
  const saved: any[][] = [];
  const admin = { from: () => ({ insert: (rows: []) => { saved.push(rows); return Promise.resolve({ error: null }); } }) };
  const log = new ScanLog(admin as unknown as SupabaseClient, request);
  await log.flush();
  assertEquals(saved.length, 0);
  log.add("first_read", "ok", { brand: "Seiko" }, performance.now());
  log.add("image_search", "skipped", { reason: "no_watch" });
  log.scanId = "s1";
  await log.flush();
  await log.flush();
  assertEquals(saved.length, 1);
  assertEquals(saved[0]!.map((r) => [r.scan_id, r.request_id, r.step, r.status, r.latency_ms === null]), [
    ["s1", "req-12345678", "first_read", "ok", false],
    ["s1", "req-12345678", "image_search", "skipped", true],
  ]);
});

Deno.test("a log that cannot be saved does not throw", async () => {
  for (const insert of [() => Promise.resolve({ error: { message: "down" } }), () => Promise.reject(new Error("down"))]) {
    const log = new ScanLog({ from: () => ({ insert }) } as unknown as SupabaseClient, request);
    log.add("response", "failed");
    await log.flush();
  }
});
