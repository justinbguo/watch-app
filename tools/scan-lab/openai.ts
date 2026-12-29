// OpenAI calls that only the lab makes: the model list and web search. Reading a photo is shared code.
import { callProvider, PRICED_MODELS, textCost } from "../../supabase/functions/_shared/scan/read.ts";

const BASE = "https://api.openai.com/v1";
const SEARCH_USD = 0.01;

export interface Ask {
  model: string;
  key: string;
  fetchFn?: typeof fetch;
}

/** Models this account can use and whose cost we can count, cheapest first. */
export async function listModels(key: string, fetchFn?: typeof fetch): Promise<string[]> {
  const r = await callProvider("OpenAI", `${BASE}/models`, { headers: { authorization: `Bearer ${key}` } }, {
    model: "the model list", timeoutMs: 15_000, fetchFn,
  });
  const has = new Set((r.data ?? []).map((m: { id: string }) => m.id));
  return PRICED_MODELS.filter((m) => has.has(m)).sort((a, b) => textCost(a, 1, 1) - textCost(b, 1, 1));
}

export interface Found {
  text: string;
  /** Pages the search really returned. A link the AI writes itself proves nothing. */
  sources: string[];
  usd: number;
}

/** One web-searched answer in the given JSON shape. */
export async function searchWeb(ask: Ask, input: string, format: unknown): Promise<Found> {
  const r = await callProvider("OpenAI", `${BASE}/responses`, {
    method: "POST",
    headers: { authorization: `Bearer ${ask.key}`, "content-type": "application/json" },
    body: JSON.stringify({
      model: ask.model, input, tools: [{ type: "web_search" }], tool_choice: "required",
      include: ["web_search_call.action.sources"],
      text: { format: { type: "json_schema", name: "result", strict: true, schema: format } },
    }),
  }, { model: ask.model, timeoutMs: 60_000, fetchFn: ask.fetchFn });
  let text = "", searches = 0;
  const sources: string[] = [];
  for (const item of r.output ?? []) {
    if (item.type === "web_search_call") {
      if (item.action?.type !== "open_page" && item.action?.type !== "find_in_page") searches++;
      for (const s of item.action?.sources ?? []) if (s.url) sources.push(s.url);
      if (item.action?.url) sources.push(item.action.url);
    }
    for (const c of item.type === "message" ? item.content ?? [] : []) {
      text += c.text ?? "";
      for (const a of c.annotations ?? []) if (a.url) sources.push(a.url);
    }
  }
  return {
    text, sources,
    usd: textCost(ask.model, r.usage?.input_tokens ?? 0, r.usage?.output_tokens ?? 0) + searches * SEARCH_USD,
  };
}
