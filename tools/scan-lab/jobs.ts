// Work that goes on after a request has answered. A failure is kept so the page can offer another try.
export type JobState = { status: "pending" } | { status: "failed"; error: string } | undefined;

export class Jobs {
  private states = new Map<string, JobState>();

  state(key: string): JobState {
    return this.states.get(key);
  }
  /** Asking twice for the same thing pays for it once. */
  start(key: string, work: () => Promise<void>): Promise<void> {
    if (this.state(key)?.status === "pending") return Promise.resolve();
    this.states.set(key, { status: "pending" });
    return work().then(
      () => void this.states.delete(key),
      (e) => void this.states.set(key, { status: "failed", error: e instanceof Error ? e.message : String(e) }),
    );
  }
}
