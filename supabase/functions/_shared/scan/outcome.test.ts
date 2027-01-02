import { assertEquals } from "@std/assert";
import { keepFailedScanPhotos } from "../ai.ts";
import { keepsFailedPhoto, nameFailure } from "./outcome.ts";
import type { Match, Traits } from "./types.ts";

const traits = (t: Partial<Traits>): Traits => ({
  brand: "", model_family: "", variant: "", dial_color: "white", bezel_type: "smooth", bezel_color: "gold",
  complications: [], case_shape: "round", case_material: "two_tone", strap_type: "metal_bracelet",
  visible_dial_text: ["QUARTZ"], optional_candidate_refs: [], ...t,
});
const noWatch = traits({ dial_color: "unknown", case_shape: "unknown" });
const unknown: Match = { kind: "unknown" };
const brandOnly: Match = { kind: "unlisted", brand: "Castleton", name: "" };
const named: Match = { kind: "unlisted", brand: "Skagen", name: "233 Series" };

Deno.test("each way to miss a name has its own reason", () => {
  assertEquals(nameFailure(noWatch, unknown), "no_watch");
  assertEquals(nameFailure(traits({}), unknown), "brand_unreadable");
  assertEquals(nameFailure(traits({ brand: "Castleton" }), brandOnly), "model_unknown");
  assertEquals(nameFailure(traits({ brand: "Skagen" }), named), undefined);
  assertEquals(nameFailure(traits({}), { kind: "choose", options: [] }), undefined);
});

Deno.test("only a failed scan of a watch keeps its photo, and only when the setting is on", () => {
  assertEquals(keepsFailedPhoto(traits({}), unknown, true), true);
  assertEquals(keepsFailedPhoto(traits({ brand: "Castleton" }), brandOnly, true), true);
  assertEquals(keepsFailedPhoto(traits({}), unknown, false), false);
  assertEquals(keepsFailedPhoto(noWatch, unknown, true), false);
  assertEquals(keepsFailedPhoto(traits({ brand: "Skagen" }), named, true), false);
});

Deno.test("failed photos are dropped unless a project turns the setting on", () => {
  assertEquals(keepFailedScanPhotos(() => undefined), false);
  assertEquals(keepFailedScanPhotos(() => "false"), false);
  assertEquals(keepFailedScanPhotos((n) => n === "SCAN_KEEP_FAILED_PHOTOS" ? "true" : undefined), true);
});
