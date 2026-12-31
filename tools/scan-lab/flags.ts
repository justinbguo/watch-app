// CLI flags for the scan lab. Positional args stay as they were.

export interface LabFlags {
  readonly reader?: string;
  readonly maxSide?: number;
  readonly quality?: number;
  readonly prices?: string;
  readonly rest: string[];
}

const FLAG = /^(--reader|--max-side|--quality|--prices)$/;

export function parseLabFlags(args: readonly string[]): LabFlags {
  const rest: string[] = [];
  let reader: string | undefined, maxSide: number | undefined, quality: number | undefined, prices: string | undefined;
  for (let i = 0; i < args.length; i++) {
    const arg = args[i]!;
    if (!FLAG.test(arg)) {
      rest.push(arg);
      continue;
    }
    const value = args[++i];
    if (!value) throw new Error(`${arg} needs a value`);
    if (arg === "--reader") reader = value;
    if (arg === "--prices") prices = value;
    if (arg === "--max-side") {
      maxSide = Number(value);
      if (!Number.isFinite(maxSide) || maxSide < 32) throw new Error("--max-side must be a pixel size of at least 32");
    }
    if (arg === "--quality") {
      quality = Number(value);
      if (!Number.isFinite(quality) || quality <= 0 || quality > 1) throw new Error("--quality must be in (0, 1]");
    }
  }
  return { reader, maxSide, quality, prices, rest };
}

/** Saved-answer file note, so a 1024 px run does not overwrite the default crop. */
export function uploadNote(flags: LabFlags, idea = ""): string {
  const size = flags.maxSide || flags.quality
    ? `${flags.maxSide ?? "full"}px-q${Math.round((flags.quality ?? 0.85) * 100)}`
    : "";
  return [idea, size].filter(Boolean).join("-");
}
