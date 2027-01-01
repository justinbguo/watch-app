import { assertEquals, assertRejects, assertStringIncludes } from "@std/assert";
import { hasLeads } from "./lookup.ts";
import { cluesFrom, searchByText } from "./text_search.ts";
import type { Traits } from "./types.ts";

const traits = (over: Partial<Traits>): Traits => ({
  brand: "Fossil", model_family: "", variant: "", dial_color: "blue", bezel_type: "unknown", bezel_color: "unknown",
  case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", complications: [], visible_dial_text: [],
  optional_candidate_refs: [], ...over,
} as Traits);

Deno.test("only words that could find the watch are searched", () => {
  const clues = cluesFrom(
    traits({ visible_dial_text: ["FOSSIL", "BLUE", "100 METERS", "JAPAN MOVT"], other_visible_text: ["AM-4174"] }),
    [{ question: "What’s on the back of the watch?", answer: "251105" }],
  );
  assertEquals(clues?.words, ["251105", "AM-4174", "BLUE"]);
  assertEquals(cluesFrom(traits({ brand: "", visible_dial_text: ["QUARTZ"] })), undefined);
  assertEquals(cluesFrom(traits({ visible_dial_text: ["FOSSIL", "100 METERS"] })), undefined);
});

// deno-lint-ignore no-explicit-any
function config(pages: unknown, sources: string[], sent: any[] = []) {
  const fetchFn = ((_url: string, init: RequestInit) => {
    sent.push(JSON.parse(String(init.body)));
    return Promise.resolve(new Response(JSON.stringify({
      output: [
        { type: "web_search_call", action: { type: "search", sources: sources.map((url) => ({ url })) } },
        { type: "message", content: [{ text: pages === undefined ? "sorry" : JSON.stringify({ pages }) }] },
      ],
      usage: { input_tokens: 1000, output_tokens: 100 },
    })));
  }) as typeof fetch;
  return { openaiKey: "k", model: "gpt-6.2-sol", timeoutMs: 1000, fetchFn };
}
const clues = { brand: "Fossil", words: ["AM-4174"], look: "" };

Deno.test("a page the search never saw is dropped", async () => {
  // deno-lint-ignore no-explicit-any
  const sent: any[] = [];
  const found = await searchByText(clues, config([
    { url: "https://www.shop.example/w/?utm_source=openai", title: "Fossil Blue AM4174" },
    { url: "https://madeup.example/w", title: "Fossil Invented" },
  ], ["https://shop.example/w"], sent));
  assertEquals(found.titles, ["Fossil Blue AM4174"]);
  assertEquals(found.usd > 0.01, true);
  assertStringIncludes(sent[0].input, "AM-4174");
});

Deno.test("an unreadable answer fails", async () => {
  await assertRejects(() => searchByText(clues, config(undefined, [])));
});

Deno.test("generic page titles are not worth a second read", () => {
  assertEquals(hasLeads("Fossil", { same: [], similar: ["Analog watch", "Watch", "Fossil watch"] }), false);
  assertEquals(hasLeads("Fossil", { same: [], similar: [], text: ["Fossil Machine FS4656"] }), true);
});
