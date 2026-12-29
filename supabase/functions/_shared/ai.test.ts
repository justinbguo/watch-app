import { assertEquals, assertRejects } from "@std/assert";
import { aiFailure, aiFetch, isAccountFailure, readTwice, ScanAiConfig, scanAiConfig } from "./ai.ts";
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
    ...scanAiConfig((name) => name === "OPENAI_API_KEY" ? "test" : undefined),
    fetchFn,
  };
  return { asked, config };
}

Deno.test("both models read the photo, and both are counted in the cost", async () => {
  const { asked, config } = provider({ "gpt-6-luna": GOOD, "gpt-6.1-terra": GOOD });
  const read = await readTwice(PHOTO, [], config);
  assertEquals(asked.sort(), ["gpt-6-luna", "gpt-6.1-terra"]);
  assertEquals([read.strong.brand, read.second?.brand, read.fallbackUsed], ["Rolex", "Rolex", false]);
  assertEquals([read.model, read.input_tokens, read.output_tokens], ["gpt-6.1-terra+gpt-6-luna", 2000, 400]);
  assertEquals(read.usd.toFixed(6), "0.002200");
});

const FAILURES: Record<string, () => Response> = {
  "is refused": () => new Response("no longer available to new users", { status: 404 }),
  "times out": () => {
    throw new DOMException("late", "TimeoutError");
  },
  "gives a bad reply": () => reply("not json"),
};
for (const [name, fail] of Object.entries(FAILURES)) {
  Deno.test(`one answer is kept, and marked as only one, when the other model ${name}`, async () => {
    for (const [down, up] of [["gpt-6-luna", "gpt-6.1-terra"], ["gpt-6.1-terra", "gpt-6-luna"]] as const) {
      const { config } = provider({ [down]: fail, [up]: GOOD });
      const read = await readTwice(PHOTO, [], config);
      assertEquals([read.model, read.strong.brand, read.second, read.fallbackUsed], [up, "Rolex", null, true]);
    }
  });
}

Deno.test("the same model set twice is only one reader", async () => {
  const { asked, config } = provider({ "gpt-6-luna": GOOD });
  const read = await readTwice(PHOTO, [], { ...config, strongModel: "gpt-6-luna" });
  assertEquals([asked.length, read.second], [1, null]);
});

Deno.test("both models down is one error, never a made-up watch", async () => {
  const down = () => new Response("insufficient_quota", { status: 429 });
  const { config } = provider({ "gpt-6-luna": down, "gpt-6.1-terra": down });
  const error = await assertRejects(() => readTwice(PHOTO, [], config), AiError);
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

Deno.test("the local stand-in is ignored on a hosted project", () => {
  const env = (url: string) => (name: string) =>
    ({ LOCAL_AI_STANDIN_URL: "http://host.docker.internal:9", SUPABASE_URL: url })[name];
  assertEquals(aiFetch(env("https://abc.supabase.co")), fetch);
  assertEquals(aiFetch(env("http://kong:8000")) === fetch, false);
});
