export type ApiErrorCode =
  | "bad_request"
  | "unauthorized"
  | "forbidden"
  | "not_found"
  | "method_not_allowed"
  | "payload_too_large"
  | "rate_limited"
  | "upstream_error"
  | "internal_error";

export interface ApiError {
  readonly code: ApiErrorCode;
  readonly message: string;
  readonly status: number;
  readonly details?: Record<string, unknown>;
}

export type Result<T, E = ApiError> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: E };

export function ok<T>(value: T): Result<T, never> {
  return { ok: true, value };
}

export function err<E>(error: E): Result<never, E> {
  return { ok: false, error };
}

export type EntitlementTier = "free" | "standard" | "premium";
export type EntitlementPlan = "free" | "standard_monthly" | "standard_annual" | "premium_annual";
export type EntitlementOffer = "list_price" | "rescue";
export type EntitlementStatus = "active" | "trialing" | "expired" | "canceled";

export interface ProductMapping {
  readonly tier: EntitlementTier;
  readonly plan: EntitlementPlan;
  readonly offer: EntitlementOffer;
}

export const PRICING_CATALOG_PRODUCTS: Readonly<Record<string, ProductMapping>> = {
  "watchapp.standard.monthly": {
    tier: "standard",
    plan: "standard_monthly",
    offer: "list_price",
  },
  "watchapp.standard.annual": {
    tier: "standard",
    plan: "standard_annual",
    offer: "list_price",
  },
  "watchapp.standard.annual.rescue": {
    tier: "standard",
    plan: "standard_annual",
    offer: "rescue",
  },
  "watchapp.premium.annual": {
    tier: "premium",
    plan: "premium_annual",
    offer: "list_price",
  },
  "watchapp.premium.annual.rescue": {
    tier: "premium",
    plan: "premium_annual",
    offer: "rescue",
  },
} as const;

export interface CatalogWatchRow {
  readonly id: string;
  readonly brand: string;
  readonly model: string;
  readonly line_name: string;
  readonly reference: string;
  readonly artwork_style: string;
  readonly estimated_market_value: number;
  readonly currency: string;
}

export interface PricePoint {
  readonly date: string;
  readonly value_cents: number;
}

export interface WatchIdentificationResponse {
  readonly brand: string;
  readonly model: string;
  readonly reference_number: string;
  readonly estimated_market_value_cents: number;
  readonly currency_code: string;
  readonly confidence: number;
  readonly artwork_style: string;
  readonly catalog_id: string | null;
  readonly historical_series: readonly PricePoint[];
  readonly provider: string;
  readonly model_used: string;
  readonly quota_remaining_24h: number;
}
