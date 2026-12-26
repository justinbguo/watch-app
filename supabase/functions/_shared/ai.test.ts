import { assertEquals } from "@std/assert";
import {
  estimateCostCents,
  matchCatalogWatch,
  parseAiCandidateJson,
  runWatchIdentification,
} from "./ai.ts";
import { CatalogWatchRow } from "./types.ts";

const SAMPLE_CATALOG: readonly CatalogWatchRow[] = [
  {
    id: "rolex-submariner-124060",
    brand: "Rolex",
    model: "Submariner",
    line_name: "Submariner",
    reference: "124060",
    artwork_style: "submariner",
    estimated_market_value: 10850,
    currency: "USD",
  },
];

Deno.test("parseAiCandidateJson parses fenced JSON and rejects invalid payloads", () => {
  const valid = parseAiCandidateJson(
    '```json\n{"brand":"Rolex","model":"Submariner","reference_number":"124060","confidence":0.94,"estimated_market_value_cents":1085000}\n```',
  );
  assertEquals(valid.ok, true);
  if (valid.ok) {
    assertEquals(valid.value.brand, "Rolex");
    assertEquals(valid.value.confidence, 0.94);
  }

  const badConfidence = parseAiCandidateJson(
    '{"brand":"Rolex","model":"Submariner","confidence":2.5}',
  );
  assertEquals(badConfidence.ok, false);

  const nonJson = parseAiCandidateJson("I think this is a Rolex");
  assertEquals(nonJson.ok, false);
});

Deno.test("runWatchIdentification falls back from OpenRouter failure to OpenAI", async () => {
  let calls = 0;
  const fakeFetch: typeof fetch = async (input) => {
    calls++;
    const url = String(input);
    if (url.includes("openrouter.ai")) {
      return new Response("upstream down", { status: 503 });
    }
    return new Response(
      JSON.stringify({
        choices: [
          {
            message: {
              content: JSON.stringify({
                brand: "Rolex",
                model: "Submariner",
                reference_number: "124060",
                confidence: 0.91,
                estimated_market_value_cents: 1085000,
              }),
            },
          },
        ],
        usage: { prompt_tokens: 1200, completion_tokens: 90 },
      }),
      { status: 200, headers: { "content-type": "application/json" } },
    );
  };

  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4, 5, 6, 7, 8]);
  const res = await runWatchIdentification({
    imageBytes: jpeg,
    mime: "image/jpeg",
    config: {
      openRouterApiKey: "or-key",
      openAiApiKey: "oa-key",
      defaultModel: "deepseek/deepseek-chat",
      fallbackModel: "gpt-4o-mini",
      timeoutMs: 5000,
      allowCatalogFallback: false,
    },
    catalog: SAMPLE_CATALOG,
    fetchFn: fakeFetch,
  });

  assertEquals(calls, 2);
  assertEquals(res.ok, true);
  if (res.ok) {
    assertEquals(res.value.provider, "openai");
    assertEquals(res.value.fallbackUsed, true);
    assertEquals(res.value.costCents >= 1, true);
    const matched = matchCatalogWatch(res.value.candidate, SAMPLE_CATALOG);
    assertEquals(matched?.id, "rolex-submariner-124060");
  }
});

Deno.test("estimateCostCents returns integer cents >= 1 for billable token usage", () => {
  assertEquals(estimateCostCents("openrouter", 0, 0), 0);
  assertEquals(estimateCostCents("openrouter", 1000, 200), 1);
});
