import type { Traits } from "./types.ts";

/** One line a collector can read. Only traits the photo actually showed. */
export function matchRationale(traits: Traits): string {
  const bits: string[] = [];
  if (traits.visible_dial_text.length) bits.push("dial text");
  if (traits.bezel_type !== "unknown") bits.push("bezel");
  if (traits.dial_color !== "unknown") bits.push("dial color");
  if (traits.case_material !== "unknown") bits.push("case metal");
  if (!bits.length) return "matched on the photo";
  if (bits.length === 1) return `matched on ${bits[0]}`;
  return `matched on ${bits.slice(0, -1).join(", ")} and ${bits.at(-1)}`;
}
