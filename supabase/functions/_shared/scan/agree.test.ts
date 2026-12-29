import { assertEquals } from "@std/assert";
import { settle } from "./agree.ts";
import { MODELS } from "./models.ts";
import type { Traits } from "./types.ts";

const read = (brand: string, model_family: string): Traits => ({
  brand, model_family, variant: "", dial_color: "unknown", bezel_type: "unknown", bezel_color: "unknown",
  complications: [], case_shape: "unknown", case_material: "unknown", strap_type: "unknown",
  visible_dial_text: [], optional_candidate_refs: [],
});
const answer = (strong: Traits, second?: Traits | null) => {
  const { match: m } = settle(strong, second, MODELS, []);
  if (m.kind === "sure") return `sure ${m.model.name}`;
  if (m.kind === "choose") return `ask ${m.options.map((o) => o.model).join(" or ")}`;
  return m.kind === "unlisted" ? `unlisted ${m.name}` : m.kind;
};

Deno.test("two readers that agree are sure", () => {
  assertEquals(answer(read("Rolex", "Submariner"), read("Rolex", "Submariner Date")), "sure Submariner");
});

Deno.test("readers that disagree ask, with the stronger one's answer first", () => {
  assertEquals(answer(read("Rolex", "Air-King"), read("Rolex", "Datejust")), "ask Air-King or Datejust");
});

Deno.test("with no check model, one clear answer is sure", () => {
  assertEquals(answer(read("Rolex", "Submariner")), "sure Submariner");
  assertEquals(answer(read("", "")), "unknown");
});

Deno.test("when the check fails, the other reader never decides", () => {
  assertEquals(answer(read("Seiko", "Sportura"), read("", "")), "ask Sportura");
  assertEquals(answer(read("", ""), read("Seiko", "Sportura")), "ask Sportura");
  assertEquals(answer(read("Rolex", "Submariner"), null), "ask Submariner");
});

Deno.test("a new name from the stronger reader is kept, not swapped for one on the list", () => {
  assertEquals(answer(read("Breitling", "Sprint"), read("Breitling", "Chronomat")), "unlisted Sprint");
});

Deno.test("an option never comes from another brand", () => {
  assertEquals(answer(read("Rolex", "Explorer"), read("Tudor", "Ranger")), "ask Explorer");
});

Deno.test("nothing read stays unknown", () => {
  assertEquals(answer(read("", ""), read("", "")), "unknown");
});

Deno.test("a Grand Seiko filed under Seiko is priced as a Grand Seiko", () => {
  const { match, traits } = settle(read("Seiko", "Grand Seiko Automatic"), undefined, MODELS, []);
  assertEquals([match.kind, traits.brand], ["unlisted", "Grand Seiko"]);
  assertEquals(settle(read("Seiko", "Sportura"), undefined, MODELS, []).traits.brand, "Seiko");
});
