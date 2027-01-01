import { showsWatch } from "./lookup.ts";
import type { Match, Traits } from "./types.ts";

/** Why a scan ended without a model name. */
export type NameFailure = "no_watch" | "brand_unreadable" | "model_unknown";

export function nameFailure(t: Traits, match: Match): NameFailure | undefined {
  if (match.kind === "sure" || match.kind === "choose") return undefined;
  if (match.kind === "unlisted") return match.name ? undefined : "model_unknown";
  return showsWatch(t) ? "brand_unreadable" : "no_watch";
}

/** A photo with no watch could show anything, so it is never kept. */
export function keepsFailedPhoto(t: Traits, match: Match, isOn: boolean): boolean {
  const failure = nameFailure(t, match);
  return isOn && failure !== undefined && failure !== "no_watch";
}
