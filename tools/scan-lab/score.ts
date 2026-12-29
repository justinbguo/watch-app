// Scores scans of labeled photos. The right answer is a model on our list, found from the label.
import { modelOfReference, nameModel } from "../../supabase/functions/_shared/scan/match.ts";
import { sameBrand } from "../../supabase/functions/_shared/scan/models.ts";
import type { CanonicalModel, Match, Traits } from "../../supabase/functions/_shared/scan/types.ts";
import type { Known } from "./known.ts";

export interface Label {
  file: string;
  brand: string;
  model: string;
  reference: string;
  /** Other numbers for the same watch, such as Omega's case and catalog numbers. */
  also?: string[];
  /** The model on our list, for sets labeled by model. */
  id?: string;
  /** Why this photo can't be scored, decided by looking at it before any run. */
  skip?: string;
}
export interface Row {
  file: string;
  run: number;
  traits: Traits;
  usd: number;
  ms: number;
}
export interface Scored {
  row: Row;
  label: Label;
  truth?: CanonicalModel;
  match: Match;
  brandRight: boolean;
  /** offered: the person was asked, and the right model was one of the choices. */
  result: "right" | "offered" | "wrong";
}

/** Held-out labels name a model id. This gives them the shape of the older sets. */
export function heldLabels(rows: { file: string; model: string; skip?: string }[], models: readonly CanonicalModel[]): Label[] {
  return rows.map(({ file, model, skip }) => {
    const m = models.find((m) => m.id === model);
    if (!m) throw new Error(`${file}: ${model} is not on the list`);
    return { file, id: m.id, brand: m.brand, model: m.name, reference: "", skip };
  });
}

/** The label's reference says more than its name, which can be as broad as "Heritage". */
export function truthOf(l: Label, k: Known): CanonicalModel | undefined {
  if (l.id) return k.models.find((m) => m.id === l.id);
  for (const r of [l.reference, ...l.also ?? []]) {
    const m = modelOfReference(l.brand, r, k.models, k.refs);
    if (m) return m;
  }
  return nameModel(l.brand, l.model, k.models);
}

export function scoreRow(row: Row, label: Label, k: Known, match: Match): Scored {
  const truth = truthOf(label, k);
  const result = match.kind === "sure" && match.model.id === truth?.id
    ? "right"
    : match.kind === "choose" && match.options.some((o) => o.model_id === truth?.id)
    ? "offered"
    : "wrong";
  return { row, label, truth, match, brandRight: sameBrand(row.traits.brand, label.brand), result };
}

export function said(m: Match): string {
  if (m.kind === "sure") return `sure: ${m.model.name}`;
  if (m.kind === "choose") return `choose: ${m.options.map((o) => o.model).join(" / ")}`;
  return m.kind === "unlisted" ? `unlisted: ${m.name || "no name"}` : "unknown";
}

const share = (n: number, of: number) => `${n}/${of}${of ? ` (${Math.round(100 * n / of)}%)` : ""}`;

export function report(all: Scored[]): string {
  const sure = all.filter((s) => s.match.kind === "sure"), n = all.length;
  const count = (f: (s: Scored) => boolean) => all.filter(f).length;
  const right = count((s) => s.result === "right"), offered = count((s) => s.result === "offered");
  const ms = all.map((s) => s.row.ms).sort((a, b) => a - b);
  return [
    ...all.filter((s) => s.result !== "right" || !s.brandRight).map((s) =>
      `${s.result === "offered" ? "ASKED" : "MISS "} ${s.row.file} run ${s.row.run}  ${s.label.brand} ${s.truth?.name ?? "(no model for this label)"
      }, ${s.label.reference}\n      ${said(s.match)}\n      read: ${s.row.traits.brand} ${s.row.traits.model_family}, guesses ${s.row.traits.optional_candidate_refs.join(", ") || "none"}`
    ),
    "",
    `scans                     ${n} of ${new Set(all.map((s) => s.row.file)).size} photos`,
    `brand right               ${share(count((s) => s.brandRight), n)}`,
    `model right               ${share(right, n)}`,
    `right or in the choices   ${share(right + offered, n)}`,
    `said sure                 ${share(sure.length, n)}`,
    `sure and right            ${share(sure.filter((s) => s.result === "right").length, sure.length)}`,
    `said choose, unlisted, unknown   ${["choose", "unlisted", "unknown"].map((k) => count((s) => s.match.kind === k)).join(", ")}`,
    `average cost              $${(all.reduce((t, s) => t + s.row.usd, 0) / (n || 1)).toFixed(5)}`,
    `median time               ${((ms[ms.length >> 1] ?? 0) / 1000).toFixed(1)} s`,
  ].join("\n");
}
