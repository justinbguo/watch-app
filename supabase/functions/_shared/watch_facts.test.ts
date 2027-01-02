import { assertEquals, assertRejects } from "@std/assert";
import { factForScan, factIdentity, generateWatchFact, type FactRepository, type FactRecord } from "./watch_facts.ts";
import type { Match } from "./scan/types.ts";

const timex: Match = { kind: "sure", model: { id: "timex-t80", brand: "Timex", name: "T80", aliases: ["T 80"], rank: 1 } };
const text = "The T80 traces its digital roots to 1974, when Timex introduced its first LCD watch.";
function repository() {
  const records = new Map<string, FactRecord>();
  let claims = 0, writes = 0, finishes = 0;
  const repo: FactRepository = {
    curated: () => Promise.resolve(undefined), cached: (k) => Promise.resolve(records.get(k)),
    remember: (i, text) => { writes++; records.set(i.key, { text, origin: "reader", expiresAt: Infinity }); return Promise.resolve(); },
    claim: (i) => { claims++; if (records.get(i.key)?.expiresAt === Infinity) return Promise.resolve(undefined);
      records.set(i.key, { expiresAt: Infinity }); return Promise.resolve("claim"); },
    finish: (i, _, result) => { finishes++; records.set(i.key, { text: result instanceof Error ? undefined : result.text,
      expiresAt: Infinity }); return Promise.resolve(); },
  };
  return { repo, records, counts: () => ({ claims, writes, finishes }) };
}
const unused = () => { throw new Error("Must not generate"); };
Deno.test("curated Timex T80 cache supplies the first and later scan without another AI call", async () => {
  const r = repository(); r.records.set("timex|t80", { text, origin: "curated", expiresAt: Infinity });
  assertEquals(await factForScan(r.repo, timex, undefined, "reader", unused), text);
  assertEquals(await factForScan(r.repo, timex, undefined, "reader", unused), text);
  assertEquals(r.counts(), { claims: 0, writes: 0, finishes: 0 });
  assertEquals(factIdentity({ kind: "unlisted", brand: "Timex", name: "Timex T-80" })?.key, "timex|t80");
});
Deno.test("a new unlisted model stores its same-call fact and reuses it when the next reader omits it", async () => {
  const r = repository(), match: Match = { kind: "unlisted", brand: "Baltic", name: "Aquascaphe" };
  const fact = { brand: "Baltic", model: "Aquascaphe", text: "The Aquascaphe uses a sapphire bezel insert." };
  assertEquals(await factForScan(r.repo, match, fact, "reader", unused), fact.text);
  assertEquals(await factForScan(r.repo, match, undefined, "reader", unused), fact.text);
  assertEquals(r.counts(), { claims: 0, writes: 1, finishes: 0 });
});
Deno.test("a missing fact is generated once and cached with a completed cost record", async () => {
  const r = repository(); let calls = 0;
  const generate = () => { calls++; return Promise.resolve({ text, input: 20, output: 20, cost: .0002 }); };
  assertEquals(await factForScan(r.repo, timex, undefined, "reader", generate), text);
  assertEquals(await factForScan(r.repo, timex, undefined, "reader", generate), text);
  assertEquals(calls, 1); assertEquals(r.counts(), { claims: 1, writes: 0, finishes: 1 });
});
Deno.test("parallel scans share a lease; uncertain and failed facts are not repeatedly charged", async () => {
  for (const generation of [() => Promise.resolve({ input: 20, output: 2, cost: .0001 }), () => Promise.reject(new Error("offline"))]) {
    const r = repository();
    assertEquals(await Promise.all([factForScan(r.repo, timex, undefined, "reader", generation), factForScan(r.repo, timex, undefined, "reader", generation)]), [undefined, undefined]);
    assertEquals(r.counts().finishes, 1);
    assertEquals(await factForScan(r.repo, timex, undefined, "reader", unused), undefined);
  }
});
Deno.test("wrong-model reader facts and ambiguous matches cannot seed the cache", async () => {
  const r = repository(); r.repo.claim = () => Promise.resolve(undefined);
  assertEquals(await factForScan(r.repo, timex, { brand: "Casio", model: "T80", text }, "reader", unused), undefined);
  assertEquals(await factForScan(r.repo, { kind: "unknown" }, undefined, "reader", unused), undefined);
  assertEquals(r.counts().writes, 0);
});
Deno.test("storage failure preserves identification and a valid reader fact", async () => {
  const r = repository(); r.repo.cached = () => Promise.reject(new Error("offline"));
  assertEquals(await factForScan(r.repo, timex, { brand: "Timex", model: "T80", text }, "reader", unused), text);
});
Deno.test("text fallback sends no photos, validates confidence and records billed usage", async () => {
  for (const confidence of [.99, .4]) {
    const config = { model: "gpt-6.2-sol", fallbackModel: "unused", openaiKey: "test", timeoutMs: 10_000,
      fetchFn: (async (_, init) => {
        const request = JSON.parse(String(init?.body));
        assertEquals(request.messages[1].content, JSON.stringify({ brand: "Timex", model: "T80" }));
        assertEquals(request.messages.some((m: { content: unknown }) => Array.isArray(m.content)), false);
        assertEquals(init?.signal instanceof AbortSignal, true);
        return new Response(JSON.stringify({ choices: [{ message: { content: JSON.stringify({ fact: text, confidence }) } }], usage: { prompt_tokens: 100, completion_tokens: 40 } }));
      }) as typeof fetch };
    const result = await generateWatchFact(factIdentity(timex)!, config);
    assertEquals(result.text, confidence > .8 ? text : undefined);
    assertEquals(result.cost, .0006);
  }
});
Deno.test("missing provider or missing usage never becomes a free successful fact call", async () => {
  const config = { model: "gpt-6.2-sol", fallbackModel: "unused", timeoutMs: 4_000, fetchFn: fetch };
  await assertRejects(() => generateWatchFact(factIdentity(timex)!, config));
  await assertRejects(() => generateWatchFact(factIdentity(timex)!, { ...config, openaiKey: "test",
    fetchFn: (() => Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: JSON.stringify({ fact: text, confidence: .99 }) } }] })))) as typeof fetch }));
});

Deno.test("a null fact response still retains its provider cost", async () => {
  const result = await generateWatchFact(factIdentity(timex)!, { model: "gpt-6.2-sol", fallbackModel: "unused", timeoutMs: 4_000, openaiKey: "test",
    fetchFn: (() => Promise.resolve(new Response(JSON.stringify({ choices: [{ message: { content: "null" } }], usage: { prompt_tokens: 100, completion_tokens: 40 } })))) as typeof fetch });
  assertEquals(result.text, undefined);
  assertEquals(result.cost, .0006);
});
