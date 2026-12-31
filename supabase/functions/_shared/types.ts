export type ApiErrorCode =
  | "bad_request"
  | "unauthorized"
  | "forbidden"
  | "not_found"
  | "method_not_allowed"
  | "payload_too_large"
  | "rate_limited"
  | "scans_paused"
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
