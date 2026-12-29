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
    ...scanAiConfig((name) => name === "OPENAI_API_KEY" ? "test" : undefined),
    fetchFn,
  };
  return { asked, config, checked: { ...config, model: "gpt-6.1-terra", checkModel: "gpt-6-luna" } };
}

Deno.test("by default one model reads the photo", async () => {
  const { asked, config } = provider({ "gpt-6.2-sol": GOOD });
  const read = await readPhoto(PHOTO, [], config);
  assertEquals([asked, read.model, read.second, read.fallbackUsed], [["gpt-6.2-sol"], "gpt-6.2-sol", undefined, false]);
});

Deno.test("another model steps in when the first fails, but not when the account is refused", async () => {
  const spare = provider({ "gpt-6.2-sol": () => reply("not json"), "gpt-6.1-terra": GOOD });
  const read = await readPhoto(PHOTO, [], spare.config);
  assertEquals([read.model, read.second, read.fallbackUsed], ["gpt-6.1-terra", undefined, true]);
  const broke = provider({ "gpt-6.2-sol": () => new Response("insufficient_quota", { status: 429 }), "gpt-6.1-terra": GOOD });
  await assertRejects(() => readPhoto(PHOTO, [], broke.config), AiError);
  assertEquals(broke.asked, ["gpt-6.2-sol"]);
});

Deno.test("both models read the photo, and both are counted in the cost", async () => {
  const { asked, checked } = provider({ "gpt-6-luna": GOOD, "gpt-6.1-terra": GOOD });
  const read = await readPhoto(PHOTO, [], checked);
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
      const { checked } = provider({ [down]: fail, [up]: GOOD });
      const read = await readPhoto(PHOTO, [], checked);
      assertEquals([read.model, read.strong.brand, read.second, read.fallbackUsed], [up, "Rolex", null, true]);
    }
  });
}

Deno.test("the same model set twice is only one reader", async () => {
  const { asked, config } = provider({ "gpt-6-luna": GOOD });
  const read = await readPhoto(PHOTO, [], { ...config, model: "gpt-6-luna", checkModel: "gpt-6-luna" });
  assertEquals([asked.length, read.second], [1, undefined]);
});

Deno.test("both models down is one error, never a made-up watch", async () => {
  const down = () => new Response("insufficient_quota", { status: 429 });
  const { checked } = provider({ "gpt-6-luna": down, "gpt-6.1-terra": down });
  const error = await assertRejects(() => readPhoto(PHOTO, [], checked), AiError);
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
