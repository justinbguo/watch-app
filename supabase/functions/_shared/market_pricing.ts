/** WatchCharts-lite valuation math and pluggable comp providers. */

export const EMA_ALPHA = 0.06;
export const MIN_WINDOW_COMPS = 5;
export const LAST_N_COMPS = 10;
export const LAST_N_MIN = 3;

export type CompType = "confirmed_sold" | "asking_removed";
export type CompSource =
  | "web_search"
  | "ebay_sold"
  | "reddit_watchexchange"
  | "auction"
  | "seed";
export type LiquidityTier = "high" | "medium" | "low";

export interface PriceComp {
  readonly priceUsd: number;
  readonly observedAt: Date;
  readonly isOutlier?: boolean;
  readonly isDuplicate?: boolean;
  readonly isGhost?: boolean;
  readonly compType?: CompType;
  readonly source?: CompSource;
  readonly condition?: string | null;
  readonly boxPapers?: string | null;
  readonly rawMetadata?: Record<string, unknown>;
}

export interface DailyPoint {
  readonly pricedOn: string;
  readonly medianUsd: number;
  readonly smoothedUsd: number;
  readonly p25Usd: number | null;
  readonly p75Usd: number | null;
  readonly compCount30d: number;
  readonly windowDays: number;
  readonly confidence: number;
  readonly rolledUpFrom: string | null;
}

export interface CompQuery {
  readonly brand: string;
  readonly model: string;
  readonly referenceNumber: string;
  readonly catalogId?: string;
}

export interface FetchedComp {
  readonly compType: CompType;
  readonly source: CompSource;
  readonly priceUsd: number;
  readonly observedAt: string;
  readonly condition?: string | null;
  readonly boxPapers?: string | null;
  readonly rawMetadata?: Record<string, unknown>;
}

export interface CompProvider {
  readonly id: string;
  fetchComps(query: CompQuery): Promise<FetchedComp[]>;
}

export function usableComps(comps: readonly PriceComp[]): PriceComp[] {
  return comps.filter((comp) =>
    !comp.isDuplicate && !comp.isGhost && !comp.isOutlier &&
    Number.isFinite(comp.priceUsd) && comp.priceUsd > 0
  );
}

export function percentileCont(sorted: readonly number[], q: number): number | null {
  if (sorted.length === 0) return null;
  if (sorted.length === 1) return sorted[0] ?? null;
  const clamped = Math.min(1, Math.max(0, q));
  const pos = 1 + (sorted.length - 1) * clamped;
  const lo = Math.floor(pos);
  const hi = Math.ceil(pos);
  const frac = pos - lo;
  const a = sorted[lo - 1];
  const b = sorted[hi - 1];
  if (a === undefined || b === undefined) return null;
  return a + (b - a) * frac;
}

export function trimmedPrices(prices: readonly number[]): number[] {
  const sorted = [...prices].sort((a, b) => a - b);
  if (sorted.length < 5) return sorted;
  const q1 = percentileCont(sorted, 0.25);
  const q3 = percentileCont(sorted, 0.75);
  if (q1 === null || q3 === null) return sorted;
  const iqr = q3 - q1;
  const lo = q1 - 1.5 * iqr;
  const hi = q3 + 1.5 * iqr;
  const kept = sorted.filter((price) => price >= lo && price <= hi);
  return kept.length === 0 ? sorted : kept;
}

export function trimmedMedian(prices: readonly number[]): number | null {
  return percentileCont(trimmedPrices(prices), 0.5);
}

function isoDay(date: Date): string {
  return date.toISOString().slice(0, 10);
}

function addDays(day: string, delta: number): string {
  const date = new Date(`${day}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() + delta);
  return isoDay(date);
}

function daysBetween(from: string, to: string): string[] {
  const days: string[] = [];
  let cursor = from;
  while (cursor <= to) {
    days.push(cursor);
    cursor = addDays(cursor, 1);
  }
  return days;
}

export interface WindowSelection {
  readonly prices: number[];
  readonly windowDays: number;
  readonly rolledUpFrom: string | null;
  readonly sourceReferenceId: string;
}

export function selectCompWindow(options: {
  readonly referenceId: string;
  readonly asOf: string;
  readonly compsByReference: ReadonlyMap<string, readonly PriceComp[]>;
  readonly parentByReference: ReadonlyMap<string, string | null>;
}): WindowSelection {
  const { referenceId, asOf, compsByReference, parentByReference } = options;
  const asOfDate = new Date(`${asOf}T23:59:59Z`);

  const usable = usableComps(compsByReference.get(referenceId) ?? []).filter((comp) =>
    comp.observedAt <= asOfDate
  );

  const inWindow = (days: number) =>
    usable.filter((comp) => {
      const ageMs = asOfDate.getTime() - comp.observedAt.getTime();
      return ageMs >= 0 && ageMs < days * 24 * 60 * 60 * 1000;
    }).map((comp) => comp.priceUsd);

  const window30 = inWindow(30);
  if (window30.length >= MIN_WINDOW_COMPS) {
    return {
      prices: window30,
      windowDays: 30,
      rolledUpFrom: null,
      sourceReferenceId: referenceId,
    };
  }

  const window90 = inWindow(90);
  if (window90.length >= MIN_WINDOW_COMPS) {
    return {
      prices: window90,
      windowDays: 90,
      rolledUpFrom: null,
      sourceReferenceId: referenceId,
    };
  }

  const lastN = [...usable]
    .sort((a, b) => b.observedAt.getTime() - a.observedAt.getTime())
    .slice(0, LAST_N_COMPS)
    .map((comp) => comp.priceUsd);
  if (lastN.length >= LAST_N_MIN) {
    return {
      prices: lastN,
      windowDays: 90,
      rolledUpFrom: null,
      sourceReferenceId: referenceId,
    };
  }

  const parentId = parentByReference.get(referenceId) ?? null;
  if (parentId) {
    const parent = selectCompWindow({
      referenceId: parentId,
      asOf,
      compsByReference,
      parentByReference,
    });
    return {
      ...parent,
      rolledUpFrom: referenceId,
    };
  }

  return {
    prices: lastN,
    windowDays: 90,
    rolledUpFrom: null,
    sourceReferenceId: referenceId,
  };
}

export function buildDailyCurve(options: {
  readonly referenceId: string;
  readonly from: string;
  readonly to: string;
  readonly compsByReference: ReadonlyMap<string, readonly PriceComp[]>;
  readonly parentByReference: ReadonlyMap<string, string | null>;
}): DailyPoint[] {
  const points: DailyPoint[] = [];
  let prevMedian: number | null = null;
  let prevSmoothed: number | null = null;

  for (const day of daysBetween(options.from, options.to)) {
    const window = selectCompWindow({
      referenceId: options.referenceId,
      asOf: day,
      compsByReference: options.compsByReference,
      parentByReference: options.parentByReference,
    });
    const trimmed = trimmedPrices(window.prices);
    let median = percentileCont(trimmed, 0.5);
    const p25 = percentileCont(trimmed, 0.25);
    const p75 = percentileCont(trimmed, 0.75);

    if (median === null) {
      median = prevMedian;
    }
    if (median === null) {
      continue;
    }

    const smoothed = prevSmoothed === null
      ? median
      : roundUsd(EMA_ALPHA * median + (1 - EMA_ALPHA) * prevSmoothed);

    const asOfDate = new Date(`${day}T23:59:59Z`);
    const sourceComps = usableComps(
      options.compsByReference.get(window.sourceReferenceId) ?? [],
    );
    const count30 = sourceComps.filter((comp) => {
      const ageMs = asOfDate.getTime() - comp.observedAt.getTime();
      return comp.observedAt <= asOfDate && ageMs < 30 * 24 * 60 * 60 * 1000;
    }).length;

    const windowFactor = window.rolledUpFrom
      ? 0.7
      : window.windowDays === 30
      ? 1
      : 0.85;
    const confidence = Math.min(
      1,
      Math.round((Math.min(count30, 20) / 20) * windowFactor * 1000) / 1000,
    );

    const point: DailyPoint = {
      pricedOn: day,
      medianUsd: roundUsd(median),
      smoothedUsd: smoothed,
      p25Usd: p25 === null || window.prices.length === 0 ? null : roundUsd(p25),
      p75Usd: p75 === null || window.prices.length === 0 ? null : roundUsd(p75),
      compCount30d: count30,
      windowDays: window.windowDays,
      confidence,
      rolledUpFrom: window.rolledUpFrom,
    };
    points.push(point);
    prevMedian = point.medianUsd;
    prevSmoothed = point.smoothedUsd;
  }

  return points;
}

export function roundUsd(value: number): number {
  return Math.round(value * 100) / 100;
}

export function flagCompQuality(comps: readonly PriceComp[]): PriceComp[] {
  const seen = new Set<string>();
  const withDupes = comps.map((comp) => {
    const key = `${comp.source ?? ""}:${Math.round(comp.priceUsd)}:${isoDay(comp.observedAt)}`;
    const duplicate = seen.has(key);
    seen.add(key);
    return { ...comp, isDuplicate: Boolean(comp.isDuplicate) || duplicate };
  });

  const usable = withDupes.filter((comp) => !comp.isDuplicate && !comp.isGhost);
  const median = trimmedMedian(usable.map((comp) => comp.priceUsd));

  return withDupes.map((comp) => {
    const outlier = median !== null && median > 0 &&
      (comp.priceUsd > median * 2.5 || comp.priceUsd < median * 0.35);
    const ghost = Boolean(comp.isGhost) || (
      comp.compType === "asking_removed" &&
      (Date.now() - comp.observedAt.getTime()) > 45 * 24 * 60 * 60 * 1000
    );
    return {
      ...comp,
      isOutlier: Boolean(comp.isOutlier) || outlier,
      isGhost: ghost,
    };
  });
}

/** Deterministic comps so local/staging works without live API keys. */
export class SeedCompProvider implements CompProvider {
  readonly id = "seed";

  constructor(private readonly catalogValueUsd: number) {}

  fetchComps(query: CompQuery): Promise<FetchedComp[]> {
    const seed = `${query.brand}|${query.referenceNumber}`;
    const comps: FetchedComp[] = [];
    for (let n = 0; n < 12; n += 1) {
      const jitter = ((hashString(`${seed}:${n}`) % 11) - 5) * 0.012;
      const observed = new Date();
      observed.setUTCDate(observed.getUTCDate() - n * 3);
      comps.push({
        compType: n % 5 === 0 ? "asking_removed" : "confirmed_sold",
        source: "seed",
        priceUsd: roundUsd(Math.max(10, this.catalogValueUsd * (1 + jitter))),
        observedAt: observed.toISOString(),
        condition: n % 2 === 0 ? "excellent" : "good",
        boxPapers: n % 2 === 0 ? "box_and_papers" : "box",
        rawMetadata: { seed: true, n, catalog_id: query.catalogId ?? null },
      });
    }
    return Promise.resolve(comps);
  }
}

export class WebGroundedCompProvider implements CompProvider {
  readonly id = "web_search";

  constructor(
    private readonly apiKey: string | undefined,
    private readonly timeoutMs: number,
    private readonly fallback: CompProvider,
  ) {}

  async fetchComps(query: CompQuery): Promise<FetchedComp[]> {
    if (!this.apiKey) {
      return this.fallback.fetchComps(query);
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.timeoutMs);
    try {
      const response = await fetch("https://openrouter.ai/api/v1/chat/completions", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${this.apiKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          model: "deepseek/deepseek-chat",
          temperature: 0,
          messages: [
            {
              role: "system",
              content:
                "Return ONLY JSON {\"comps\":[{\"price_usd\":number,\"observed_at\":\"YYYY-MM-DD\",\"comp_type\":\"confirmed_sold\"|\"asking_removed\",\"source\":\"web_search\"}] } with recent public sold or removed asking prices for the watch. No markdown.",
            },
            {
              role: "user",
              content:
                `${query.brand} ${query.model} ${query.referenceNumber} recent sold prices USD`,
            },
          ],
        }),
        signal: controller.signal,
      });
      if (!response.ok) {
        return this.fallback.fetchComps(query);
      }
      const payload = await response.json() as {
        choices?: Array<{ message?: { content?: string } }>;
      };
      const text = payload.choices?.[0]?.message?.content ?? "";
      const parsed = parseGroundedComps(text);
      if (parsed.length === 0) {
        return this.fallback.fetchComps(query);
      }
      return parsed;
    } catch {
      return this.fallback.fetchComps(query);
    } finally {
      clearTimeout(timer);
    }
  }
}

/** Swap-in slot for a dedicated eBay sold-comp API. iOS never talks to providers. */
export class EbaySoldCompProvider implements CompProvider {
  readonly id = "ebay_sold";

  constructor(private readonly fallback: CompProvider) {}

  fetchComps(query: CompQuery): Promise<FetchedComp[]> {
    return this.fallback.fetchComps(query);
  }
}

export function parseGroundedComps(rawText: string): FetchedComp[] {
  const cleaned = rawText.trim().replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/i, "");
  try {
    const parsed: unknown = JSON.parse(cleaned);
    if (typeof parsed !== "object" || parsed === null) return [];
    const comps = (parsed as { comps?: unknown }).comps;
    if (!Array.isArray(comps)) return [];
    const out: FetchedComp[] = [];
    for (const item of comps) {
      if (typeof item !== "object" || item === null) continue;
      const row = item as Record<string, unknown>;
      const price = typeof row.price_usd === "number" ? row.price_usd : Number(row.price_usd);
      const observed = typeof row.observed_at === "string" ? row.observed_at : "";
      if (!Number.isFinite(price) || price <= 0 || !/^\d{4}-\d{2}-\d{2}/.test(observed)) {
        continue;
      }
      const compType = row.comp_type === "asking_removed" ? "asking_removed" : "confirmed_sold";
      out.push({
        compType,
        source: "web_search",
        priceUsd: roundUsd(price),
        observedAt: `${observed.slice(0, 10)}T00:00:00Z`,
        rawMetadata: { grounded: true },
      });
    }
    return out;
  } catch {
    return [];
  }
}

export function hashString(value: string): number {
  let hash = 0;
  for (let i = 0; i < value.length; i += 1) {
    hash = ((hash << 5) - hash + value.charCodeAt(i)) | 0;
  }
  return Math.abs(hash);
}

export function refreshIntervalDays(tier: LiquidityTier): number {
  switch (tier) {
    case "high":
      return 1;
    case "medium":
      return 3;
    case "low":
      return 7;
  }
}

export function isRefreshDue(
  lastRefreshedAt: string | null,
  tier: LiquidityTier,
  now = new Date(),
): boolean {
  if (!lastRefreshedAt) return true;
  const last = new Date(lastRefreshedAt);
  if (Number.isNaN(last.getTime())) return true;
  const ageDays = (now.getTime() - last.getTime()) / (24 * 60 * 60 * 1000);
  return ageDays >= refreshIntervalDays(tier);
}
