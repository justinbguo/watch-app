// What a scan holds, and which watch it stands for. No network and no storage here.
import { lookOf } from "../../supabase/functions/_shared/scan/artwork.ts";
import { findReferences, modelOfReference, nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import { brandKey, slug } from "../../supabase/functions/_shared/scan/models.ts";
import type { CanonicalModel, Look, Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";
import type { Known } from "./known.ts";
import { SEED, seedBezelColor, seedMetal } from "./seed.ts";

export interface Named {
  brand: string;
  model: string;
  reference: string;
}
export interface Scan {
  id: string;
  hash: string;
  at: string;
  source: string;
  /** The AI model that read the photo. */
  model: string;
  usd: number;
  ms: number;
  error?: string;
  traits?: Traits;
  match?: Match;
  /** What the person chose from the close matches. */
  picked?: Named;
  /** What the person saved. It wins over everything else. */
  truth?: Named;
  watchId?: string | null;
  /** Only on scans made before the model-first flow. */
  answers?: Record<string, Named | undefined>;
}

export interface Subject extends Named {
  known: CanonicalModel;
}

/** The model a typed or read name stands for. A name we don't list still gets a stable id. */
export function modelFor(brand: string, name: string, k: Known): CanonicalModel {
  const id = `${slug(brand)}-${slug(name)}`;
  return nameModel(brand, name, k.models) ?? { id, brand, name, aliases: [], rank: 1 };
}

/** Undefined until there is one answer to show, so nothing is priced or drawn on a maybe. */
export function subjectOf(s: Scan, k: Known): Subject | undefined {
  const old = !s.traits ? ["web", "both", "ai", "image"].map((m) => s.answers?.[m]).find((a) => a?.brand && a.model) : undefined;
  const sure = s.match?.kind === "sure" ? { brand: s.match.model.brand, model: s.match.model.name, reference: "" } : undefined;
  // The old scan could file a reference under a neighbor's name, such as GMT-Master for a GMT-Master II.
  const filed = old?.reference ? modelOfReference(old.brand, old.reference, k.models, k.refs) : undefined;
  const n = s.truth ?? s.picked ?? sure ?? (old && filed ? { ...old, model: filed.name } : old);
  return n && { brand: n.brand, model: n.model, reference: n.reference, known: modelFor(n.brand, n.model, k) };
}

export const lookFor = (s: Scan, subject: Subject): Look | undefined =>
  s.traits && lookOf(subject.known.id, s.traits);

/** A bundled cutout is free, but showing it for another dial, metal or bezel color would be a wrong picture. */
export function cutoutFor(look: Look, k: Known): string | undefined {
  return SEED.find((v) =>
    modelFor(v.brand, v.model, k).id === look.model_id && v.dial === look.dial_color &&
    seedMetal(v.id) === look.case_material && seedBezelColor(v.id) === look.bezel_color
  )?.id;
}

/** The cutout that shows the AI how to frame its picture: the same model if we have it. */
export const styleFor = (model: CanonicalModel, k: Known) =>
  SEED.find((v) => modelFor(v.brand, v.model, k).id === model.id) ?? SEED.find((v) => v.id === "rolex-datejust-126334")!;

/** True when a listing's reference is on file for another model or another metal. */
export function isOtherWatch(reference: string, subject: Subject, metal: string, k: Known): boolean {
  const model = modelOfReference(subject.brand, reference, k.models, k.refs);
  if (model && model.id !== subject.known.id && model.rank > 0 && subject.known.rank > 0) return true;
  const metals = findReferences(subject.brand, reference, k.models, k.refs).map((r) => r.case_material);
  return metal !== "unknown" && metals.length > 0 && metals.every((m) => m !== "unknown" && m !== metal);
}

export const reviewKey = (brand: string, name: string) => `${brandKey(brand)}|${slug(name)}`;
