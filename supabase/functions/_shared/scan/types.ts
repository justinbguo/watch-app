// The scan contract. The server, the scan lab and the iOS app all follow it.
// Brand and model are the answer. A reference is an optional refinement.

export const DIAL_COLORS = [
  "black", "white", "silver", "grey", "blue", "green", "cream", "champagne", "gold", "brown",
  "red", "orange", "yellow", "pink", "purple", "turquoise", "other", "unknown",
] as const;
export const CASE_MATERIALS = [
  "steel", "titanium", "yellow_gold", "rose_gold", "white_gold", "platinum", "two_tone",
  "ceramic", "bronze", "carbon", "resin", "other", "unknown",
] as const;
export const CASE_SHAPES = [
  "round", "square", "rectangular", "tonneau", "cushion", "octagonal", "other", "unknown",
] as const;
export const BEZEL_TYPES = [
  "smooth", "fluted", "dive", "gmt", "tachymeter", "slide_rule", "gem_set", "engine_turned",
  "screwed", "other", "unknown",
] as const;
/**
 * Black with one other color counts as the other color, and any other mix is multicolor. So a
 * blue-and-black GMT is blue and a blue-and-red one is multicolor, and each gets its own picture.
 */
export const BEZEL_COLORS = [
  "black", "blue", "red", "green", "silver", "gold", "white", "grey", "brown", "multicolor",
  "other", "unknown",
] as const;
export const STRAP_TYPES = [
  "metal_bracelet", "leather", "rubber", "fabric", "resin", "other", "unknown",
] as const;

export type DialColor = typeof DIAL_COLORS[number];
export type CaseMaterial = typeof CASE_MATERIALS[number];
export type CaseShape = typeof CASE_SHAPES[number];
export type BezelType = typeof BEZEL_TYPES[number];
export type BezelColor = typeof BEZEL_COLORS[number];
export type StrapType = typeof STRAP_TYPES[number];

/** What the AI read from the photo. Strings are "" and lists are [] when it could not tell. */
export interface Traits {
  brand: string;
  model_family: string;
  variant: string;
  dial_color: DialColor;
  bezel_type: BezelType;
  bezel_color: BezelColor;
  complications: string[];
  case_shape: CaseShape;
  case_material: CaseMaterial;
  strap_type: StrapType;
  visible_dial_text: string[];
  /** Words elsewhere on the watch: strap, clasp, case or back. Absent on scans from before it was read. */
  other_visible_text?: string[];
  /** Evidence for the model, and a hint for which listings to price from. Never shown as the answer. */
  optional_candidate_refs: string[];
}

/** One name a collector would use, such as Submariner. Sizes, metals and references are not models. */
export interface CanonicalModel {
  id: string;
  brand: string;
  name: string;
  /** Nicknames, other spellings and older names. */
  aliases: string[];
  /** 0 for names printed on many models, such as Oyster Perpetual. A specific name beats a broad one. */
  rank: 0 | 1 | 2;
}

export interface KnownReference {
  id: string;
  model_id: string;
  reference: string;
  dial_color: DialColor;
  case_material: CaseMaterial;
  size_mm: number | null;
  years: string;
}

export interface CloseMatch {
  model_id: string;
  model: string;
  /** One plain sentence on how to tell this one from the others. */
  difference: string;
}

/**
 * sure: one model fits.
 * choose: one to three models fit, so the person picks.
 * unlisted: the AI named a model we do not have yet. It is queued for review.
 * unknown: no watch, or no brand could be read.
 */
export type Match =
  | { kind: "sure"; model: CanonicalModel }
  | { kind: "choose"; options: CloseMatch[] }
  | { kind: "unlisted"; brand: string; name: string }
  | { kind: "unknown" };

export interface Estimate {
  value_cents: number;
  low_cents: number;
  high_cents: number;
  currency_code: "USD";
  /** model: estimated from similar watches, never one version's price. reference: that exact version. listings: asking prices found online. */
  basis: "model" | "reference" | "listings";
  /** The pages a listings price came from. The app must link to them. */
  sources?: { site: string; url: string }[];
  /** The day a listings price was found, as YYYY-MM-DD in UTC. The app shows it once the price is old. */
  priced_on?: string;
  /** True when too few listings had this color, so the price also uses other colors of the model. */
  has_other_colors?: boolean;
  /** How many listings or comps sat behind the price. */
  sample_count?: number;
  /** Distinct sellers, when the search named them. */
  seller_count?: number;
  /** 0 to 1. Daily cache confidence, or a listings share of a full sample. */
  confidence?: number;
}

/** One generated picture per look, shared by everyone whose watch looks like this.
 * A watch that is not on our list has no look: its picture belongs to its scan and only the owner sees it. */
export interface Look {
  model_id: string;
  dial_color: DialColor;
  case_material: CaseMaterial;
  bezel_type: BezelType;
  bezel_color: BezelColor;
  strap_type: StrapType;
}
export type Artwork =
  | { status: "ready"; key: string; url: string }
  | { status: "pending"; key: string }
  | { status: "none" };

/** One question about this watch. The app adds its own "Not sure" and a way to type an answer. */
export interface FollowUpQuestion {
  text: string;
  options: string[];
  /** back: ours, not the AI's. It has no options, and a photo of the back answers it too. */
  kind?: "back";
}

export interface ScanResponse {
  scan_id: string;
  match: Match;
  traits: Traits;
  /** Null when no price is known. Never the AI's own number. */
  estimate: Estimate | null;
  artwork: Artwork;
  model_used: string;
  quota_remaining_24h: number;
  /** True when likely versions differ in value, or the guesses disagree, so a caseback photo would help. */
  needs_caseback?: boolean;
  /** Complete known reference read from the caseback and corroborated by phone OCR. */
  observed_reference?: string;
  /** True when a question could narrow the model. Send the photo again with `follow_up` to get one. */
  can_follow_up?: boolean;
  /** Only in the answer to a follow-up. Absent when nothing useful is left to ask. */
  question?: FollowUpQuestion;
  modified?: boolean;
  aftermarket?: boolean;
  homage?: boolean;
  /** One line on what the photo matched, such as `matched on dial text and bezel`. */
  rationale?: string;
  /** Curated model story, or a bounded, identity-matched fact from the existing reader call. */
  fun_fact?: string;
}

/** POST /functions/v1/watch-artwork. Starts or checks a picture. Repeat until it is not pending. */
export interface ArtworkResponse {
  artwork: Artwork;
}

export type Price =
  | { status: "ready"; estimate: Estimate }
  | { status: "pending" }
  | { status: "none" };

/** Why a listing did not count. */
export type DropReason =
  | "not_opened" | "blocked_site" | "currency" | "not_a_watch" | "other_metal" | "part" | "other_model" | "other_color"
  | "other_version" | "special_edition" | "duplicate" | "far_price" | "new_stock";
export interface PriceSearch {
  site: "ebay" | "web";
  /** What was asked, in words a person can read. */
  query: string;
  /** The version came from the AI's guess, so the app must not present it as the answer. */
  is_guess: boolean;
  found: number;
  used: number;
  dropped: Partial<Record<DropReason, number>>;
  /** saved: an earlier answer for this version was used, so nothing was asked. other_color: this version comes in another color. */
  result: "priced" | "too_few" | "other_color" | "saved" | "failed";
}
export interface ReportListing {
  title: string;
  price_cents: number;
  site: string;
  url: string;
  /** Null when the listing counted. */
  dropped: DropReason | null;
}
/** How one price was found. */
export interface PriceReport {
  read: { brand: string; name: string; reference: string | null; dial_color: DialColor; case_material: CaseMaterial; is_listed: boolean };
  searches: PriceSearch[];
  /** eBay's listings are here only in the answer to the scan that searched. They may not be stored. */
  listings: ReportListing[];
  /** True when the search ran earlier, so eBay's listings are gone. */
  is_saved: boolean;
  /** True when the price comes from our own records, not from these searches. */
  is_own_price: boolean;
}

/** POST /functions/v1/watch-price. Call when a scan has a name but no estimate. Repeat until it is not pending. */
export interface PriceResponse {
  price: Price;
  report: PriceReport | null;
}
