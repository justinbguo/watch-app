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
  /** Evidence for the model and the refine list. Never shown as the answer. */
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
  /** Null when the choice is between models. */
  reference_id: string | null;
  reference: string | null;
  /** One plain sentence on how to tell this one from the others. */
  difference: string;
}

/**
 * sure: two readers named the same model.
 * refine: up to three versions to pick from. A version may be missing from our list, so its reference_id can be null.
 * choose: one to three models fit, so the person picks. One means only one reader named it.
 * unlisted: the AI named a model we do not have yet. It is queued for review.
 * unknown: no watch, or no brand could be read.
 */
export type Match =
  | { kind: "sure"; model: CanonicalModel; refine: CloseMatch[] }
  | { kind: "choose"; options: CloseMatch[]; refine?: CloseMatch[] }
  | { kind: "unlisted"; brand: string; name: string }
  | { kind: "unknown" };

export interface Estimate {
  value_cents: number;
  low_cents: number;
  high_cents: number;
  currency_code: "USD";
  /** model: a typical range across versions, never one version's price. reference: that exact version. listings: asking prices found online. */
  basis: "model" | "reference" | "listings";
  /** The pages a listings price came from. The app must link to them. */
  sources?: { site: string; url: string }[];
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

/** Body of POST /functions/v1/identify-watch. Send a tight crop of the watch. */
export interface ScanRequest {
  image_base64?: string;
  storage_path?: string;
  sample_id?: string;
  /** Text read on the phone. */
  ocr_text?: string[];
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
}

/** POST /functions/v1/watch-artwork. Starts or checks a picture. Repeat until it is not pending. */
export interface ArtworkRequest {
  scan_id: string;
  /** Set after the person picks from `choose`. */
  model_id?: string;
}
export interface ArtworkResponse {
  artwork: Artwork;
}

export type Price =
  | { status: "ready"; estimate: Estimate }
  | { status: "pending" }
  | { status: "none" };

/** POST /functions/v1/watch-price. Call when a scan has a name but no estimate. Repeat until it is not pending. */
export interface PriceRequest {
  scan_id: string;
  /** Set after the person picks from `choose`. */
  model_id?: string;
}
export interface PriceResponse {
  price: Price;
}
