import type { SupabaseClient } from "@supabase/supabase-js";
import { logStructured } from "./http.ts";

export type StepStatus = "ok" | "skipped" | "failed";
const LOG_DAYS = 30;

/** Collects the steps of one request, then saves them together. A broken log never breaks a scan. */
export class ScanLog {
  /** Set as soon as it is known, so every row of the request carries it. */
  scanId: string | null = null;
  private rows: Record<string, unknown>[] = [];

  constructor(
    private readonly admin: SupabaseClient,
    private readonly request: { readonly functionName: string; readonly requestId: string; readonly userId: string },
  ) {}

  add(step: string, status: StepStatus, detail: Record<string, unknown> = {}, startedAt?: number): void {
    this.rows.push({
      step, status, detail,
      latency_ms: startedAt === undefined ? null : Math.max(0, Math.round(performance.now() - startedAt)),
      created_at: new Date().toISOString(),
    });
  }

  async flush(): Promise<void> {
    if (!this.rows.length) return;
    const { functionName, requestId, userId } = this.request;
    const rows = this.rows.map((row) => ({
      ...row, scan_id: this.scanId, request_id: requestId, user_id: userId, function_name: functionName,
    }));
    this.rows = [];
    try {
      const { error } = await this.admin.from("scan_log").insert(rows);
      if (error) throw new Error(error.message);
    } catch (e) {
      // The steps still reach the function's own log.
      logStructured("error", "scan_log_failed", { error: e instanceof Error ? e.message : String(e), rows });
    }
  }
}

export async function sweepScanLog(admin: SupabaseClient): Promise<void> {
  const { error } = await admin.from("scan_log").delete()
    .lt("created_at", new Date(Date.now() - LOG_DAYS * 24 * 60 * 60 * 1000).toISOString());
  if (error) logStructured("warn", "scan_log_sweep_failed", { error: error.message });
}
