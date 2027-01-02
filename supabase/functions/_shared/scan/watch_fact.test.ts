import { assertEquals } from "@std/assert";
import { cleanWatchFact, watchFactForMatch } from "./watch_fact.ts";
import type { Match } from "./types.ts";

const match: Match = { kind: "sure", model: { id: "cartier-santos", brand: "Cartier", name: "Santos", aliases: ["Santos de Cartier"], rank: 1 } };
const story = { brand: "Cartier", model: "Santos de Cartier", text: "The Santos has an aviation origin." };

Deno.test("curated model facts take priority over the reader's story", () => {
  assertEquals(watchFactForMatch(" Curated story. ", story, match), "Curated story.");
  assertEquals(watchFactForMatch(null, story, match), story.text);
});

Deno.test("a fact does not follow a changed identity, a lookalike or an ambiguous match", () => {
  assertEquals(watchFactForMatch(null, { ...story, brand: "Other maker" }, match), undefined);
  assertEquals(watchFactForMatch(null, { ...story, model: "Santos-inspired" }, match), undefined);
  assertEquals(watchFactForMatch(null, story, { kind: "unknown" }), undefined);
  assertEquals(watchFactForMatch(null, story, { kind: "unlisted", brand: "Cartier", name: "Tank" }), undefined);
  assertEquals(watchFactForMatch(null, story, { kind: "unlisted", brand: "Cartier", name: "Santos de Cartier" }), story.text);
});

Deno.test("missing, untrusted or oversized stories do not turn into display copy", () => {
  for (const raw of [null, 42, "", "unknown", "https://example.com/story", "<b>Fact</b>", "Guaranteed profit.", "a".repeat(241)]) {
    assertEquals(cleanWatchFact(raw, "Cartier", "Santos", 0.95), undefined);
  }
  assertEquals(cleanWatchFact(story.text, "Cartier", "Santos", 0.4), undefined);
  assertEquals(cleanWatchFact(story.text, "Cartier", "Santos", NaN), undefined);
  assertEquals(cleanWatchFact(story.text, "", "", 1), undefined);
  assertEquals(cleanWatchFact("  A short\nmodel story.  ", "Cartier", "Santos", 0.9)?.text, "A short model story.");
});
