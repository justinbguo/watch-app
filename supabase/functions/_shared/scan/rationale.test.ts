import { assertEquals } from "@std/assert";
import { matchRationale } from "./rationale.ts";
import type { Traits } from "./types.ts";

const blank: Traits = {
  brand: "Rolex",
  model_family: "Submariner",
  variant: "",
  dial_color: "unknown",
  bezel_type: "unknown",
  bezel_color: "unknown",
  complications: [],
  case_shape: "unknown",
  case_material: "unknown",
  strap_type: "unknown",
  visible_dial_text: [],
  optional_candidate_refs: [],
};

Deno.test("rationale names the traits the photo showed", () => {
  assertEquals(matchRationale(blank), "matched on the photo");
  assertEquals(
    matchRationale({ ...blank, visible_dial_text: ["SUBMARINER"], bezel_type: "dive" }),
    "matched on dial text and bezel",
  );
  assertEquals(
    matchRationale({ ...blank, visible_dial_text: ["DATEJUST"], bezel_type: "fluted", dial_color: "blue", case_material: "steel" }),
    "matched on dial text, bezel, dial color and case metal",
  );
});
