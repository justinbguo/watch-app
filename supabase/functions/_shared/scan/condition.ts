// Owner-side value adjustments. The public `watch_price_daily` curve stays condition-agnostic.

/** Excellent is the market baseline. Unknown or free-text conditions leave the price unchanged. */
export const CONDITION_MULTIPLIER: Record<string, number> = {
  unworn: 1.08,
  excellent: 1,
  good: 0.92,
  fair: 0.82,
};

export function conditionMultiplier(condition: string | null | undefined): number {
  const key = (condition ?? "").trim().toLowerCase();
  return CONDITION_MULTIPLIER[key] ?? 1;
}

/** Box and papers each add a little. Missing both leaves the price unchanged. */
export function boxPapersMultiplier(hasBox: boolean | null | undefined, hasPapers: boolean | null | undefined): number {
  if (hasBox && hasPapers) return 1.08;
  if (hasPapers) return 1.04;
  if (hasBox) return 1.03;
  return 1;
}

export function applyOwnerMultipliers(
  cents: number,
  condition: string | null | undefined,
  hasBox: boolean | null | undefined,
  hasPapers: boolean | null | undefined,
): number {
  return Math.round(cents * conditionMultiplier(condition) * boxPapersMultiplier(hasBox, hasPapers));
}
