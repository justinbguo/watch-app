import { assertEquals, assertRejects } from "@std/assert";
import { aiFailure, aiFetch, isAccountFailure, readPhoto, ScanAiConfig, scanAiConfig } from "./ai.ts";
import { AiError } from "./scan/read.ts";

const PHOTO = { mime: "image/jpeg", bytes: new Uint8Array([0xff, 0xd8, 0xff]) };

const reply = (content: string) =>
  Response.json({
    choices: [{ message: { content } }],
    usage: { prompt_tokens: 1000, completion_tokens: 200 },
  });
const GOOD = () => reply(JSON.stringify({ brand: "Rolex", model_family: "Submariner" }));

/** Answers per model name, and keeps the order in which models were asked. */
function provider(answers: Record<string, () => Response | Promise<Response>>) {
  const asked: string[] = [];
  const fetchFn: typeof fetch = async (_url, init) => {
    const { model } = JSON.parse(String(init?.body));
    asked.push(model);
    return await answers[model]!();
  };
  const config: ScanAiConfig = {
    ...scanAiConfig((name) =>
      name === "OPENAI_API_KEY" ? "test" : name === "OPENROUTER_API_KEY" ? "or-test" : undefined
    ),
    fetchFn,
  };
  return { asked, config };
}

Deno.test("by default one model reads the photo", async () => {
  const { asked, config } = provider({ "gpt-6.2-sol": GOOD });
  const read = await readPhoto(PHOTO, [], config);
  assertEquals([asked, read.model, read.traits.brand, read.fallbackUsed], [["gpt-6.2-sol"], "gpt-6.2-sol", "Rolex", false]);
});

Deno.test("the other vendor steps in when the first fails, including a refused account", async () => {
  const spare = provider({ "gpt-6.2-sol": () => reply("not json"), "google/gemini-4-hydrogen": GOOD });
  const read = await readPhoto(PHOTO, [], spare.config);
  assertEquals([read.model, read.fallbackUsed, read.provider], ["google/gemini-4-hydrogen", true, "openrouter"]);
  // Primary (gpt-6.2-sol: 1000*2 + 200*10 = $0.004) + fallback (gemini: 1000*1.50 + 200*7.50 = $0.003).
  assertEquals(Number(read.usd.toFixed(6)), 0.007);
  const broke = provider({
    "gpt-6.2-sol": () => new Response("insufficient_quota", { status: 429 }),
    "google/gemini-4-hydrogen": GOOD,
  });
  const afterBroke = await readPhoto(PHOTO, [], broke.config);
  assertEquals([afterBroke.model, afterBroke.fallbackUsed, broke.asked], ["google/gemini-4-hydrogen", true, ["gpt-6.2-sol", "google/gemini-4-hydrogen"]]);
});

Deno.test("same-vendor fallback still stops when the account is refused", async () => {
  const broke = provider({ "gpt-6.2-sol": () => new Response("insufficient_quota", { status: 429 }), "gpt-6.1-terra": GOOD });
  await assertRejects(
    () => readPhoto(PHOTO, [], { ...broke.config, fallbackModel: "gpt-6.1-terra" }),
    AiError,
  );
  assertEquals(broke.asked, ["gpt-6.2-sol"]);
});

Deno.test("fallback spend is preserved on timeout, rate limit, and double failure", async () => {
  // Primary timeout + fallback succeeds: conservative extra spend counted.
  const timedOut = provider({
    "gpt-6.2-sol": () => Promise.reject(new DOMException("late", "TimeoutError")),
    "google/gemini-4-hydrogen": GOOD,
  });
  const afterTimeout = await readPhoto(PHOTO, [], timedOut.config);
  assertEquals(Number(afterTimeout.usd.toFixed(6)), 0.006);

  // Primary rate_limited ($0) + fallback succeeds: only fallback spend counted.
  const throttled = provider({
    "gpt-6.2-sol": () => new Response("slow down", { status: 429 }),
    "google/gemini-4-hydrogen": GOOD,
  });
  const afterLimit = await readPhoto(PHOTO, [], throttled.config);
  assertEquals(Number(afterLimit.usd.toFixed(6)), 0.003);

  // Primary timeout (unknown cost) + fallback rate_limited ($0): total cost stays unknown (null), not $0.
  const bothTimeoutFirst = provider({
    "gpt-6.2-sol": () => Promise.reject(new DOMException("late", "TimeoutError")),
    "google/gemini-4-hydrogen": () => new Response("slow down", { status: 429 }),
  });
  const errTimeout = await assertRejects(() => readPhoto(PHOTO, [], bothTimeoutFirst.config), AiError);
  assertEquals(aiFailure(errTimeout).costUsd, null);

  // Primary billed bad_reply ($0.004) + fallback rate_limited ($0): exact primary spend is kept.
  const bothBadFirst = provider({
    "gpt-6.2-sol": () => reply("not json"),
    "google/gemini-4-hydrogen": () => new Response("slow down", { status: 429 }),
  });
  const errBad = await assertRejects(() => readPhoto(PHOTO, [], bothBadFirst.config), AiError);
  assertEquals(Number((aiFailure(errBad).costUsd ?? 0).toFixed(6)), 0.004);
});

Deno.test("fallback is skipped when primary and fallback name the same model", async () => {
  const same = provider({ "gpt-6.2-sol": () => reply("not json") });
  await assertRejects(
    () => readPhoto(PHOTO, [], { ...same.config, fallbackModel: same.config.model }),
    AiError,
  );
  assertEquals(same.asked, ["gpt-6.2-sol"]);
});

Deno.test("readPhoto forwards search pages on the second look", async () => {
  let body = "";
  const config: ScanAiConfig = {
    ...scanAiConfig((name) => name === "OPENAI_API_KEY" ? "test" : undefined),
    fetchFn: (_url, init) => {
      body = String(init?.body);
      return Promise.resolve(GOOD());
    },
  };
  await readPhoto(PHOTO, [], config, { same: ["Rolex Submariner review"], similar: [] });
  assertEquals(body.includes("Rolex Submariner review"), true);
});

Deno.test("both models down is one error, never a made-up watch", async () => {
  const down = () => new Response("insufficient_quota", { status: 429 });
  const { config } = provider({ "gpt-6.2-sol": down, "google/gemini-4-hydrogen": down });
  const error = await assertRejects(() => readPhoto(PHOTO, [], config), AiError);
  assertEquals([aiFailure(error).reason, aiFailure(error).timedOut], ["no_credits", false]);
});

Deno.test("a failed call reports an unknown cost only when it may have been billed", () => {
  assertEquals(aiFailure(new AiError("timeout", "")).costUsd, null);
  assertEquals(aiFailure(new AiError("bad_reply", "")).costUsd, null);
  assertEquals(aiFailure(new AiError("no_credits", "")).costUsd, 0);
});

Deno.test("only a refused account keeps a picture's tries", () => {
  assertEquals(isAccountFailure(new AiError("no_credits", "")), true);
  assertEquals(isAccountFailure(new AiError("bad_reply", "")), false);
  assertEquals(isAccountFailure(new Error("storage")), false);
});

Deno.test("the default fallback is the other vendor", () => {
  assertEquals(scanAiConfig(() => undefined).fallbackModel, "google/gemini-4-hydrogen");
  assertEquals(
    scanAiConfig((name) => name === "AI_SCAN_MODEL" ? "google/gemini-3.8-flash" : undefined).fallbackModel,
    "gpt-6.2-sol",
  );
});

Deno.test("the local stand-in is ignored on a hosted project", () => {
  const env = (url: string) => (name: string) =>
    ({ LOCAL_AI_STANDIN_URL: "http://host.docker.internal:9", SUPABASE_URL: url })[name];
  assertEquals(aiFetch(env("https://abc.supabase.co")), fetch);
  assertEquals(aiFetch(env("http://kong:8000")) === fetch, false);
});


Deno.test("fallback retains both pictures and caseback text", async () => {
  const contents: { type: string; text?: string }[][] = [];
  const fetchFn: typeof fetch = async (_url, init) => {
    const body = JSON.parse(String(init?.body));
    contents.push(body.messages[0].content);
    return contents.length === 1 ? reply("not json") : GOOD();
  };
  await readPhoto(PHOTO, ["front"], { ...provider({}).config, fetchFn }, undefined, undefined, { photo: PHOTO, ocr: ["14060"] });
  assertEquals(contents.length, 2);
  for (const content of contents) {
    assertEquals(content.filter((c) => c.type === "image_url").length, 2);
    assertEquals(content[0]?.text?.includes("14060"), true);
  }
});
