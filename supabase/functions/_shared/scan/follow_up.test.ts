import { assertEquals, assertStringIncludes } from "@std/assert";
import {
  answersFit, BACK_QUESTION, cleanQuestion, followUpPrompt, isTyped, MAX_ANSWER_CHARS, MAX_QUESTIONS, nextQuestion,
  parseAnswers, shouldAsk, strongerMatch,
} from "./follow_up.ts";
import { readTraits } from "./read.ts";
import type { Match } from "./types.ts";

const sure: Match = {
  kind: "sure", model: { id: "rolex-submariner", brand: "Rolex", name: "Submariner", aliases: [], rank: 1 },
};
const choose: Match = {
  kind: "choose", options: [{ model_id: "a", model: "A", difference: "" }, { model_id: "b", model: "B", difference: "" }],
};
const unlisted = (name: string): Match => ({ kind: "unlisted", brand: "Baltic", name });

Deno.test("a question needs a question mark, two real answers, and no repeat", () => {
  assertEquals(cleanQuestion("How wide is the case?", ["36 mm", "41 mm", "Not sure", "36mm"], []), {
    text: "How wide is the case?", options: ["36 mm", "41 mm"],
  });
  assertEquals(cleanQuestion("How wide is the case", ["36 mm", "41 mm"], []), null);
  assertEquals(cleanQuestion("How wide is the case?", ["36 mm", "Not sure"], []), null);
  assertEquals(cleanQuestion("How wide is the case?", ["36 mm", "41 mm"], [{ question: "how wide is the case?", answer: "" }]), null);
  assertEquals(cleanQuestion("", [], []), null);
});

Deno.test("malformed answers are refused and an empty answer means not sure", () => {
  assertEquals(parseAnswers(undefined), []);
  assertEquals(parseAnswers([{ question: "Date window?", answer: "" }]), [{ question: "Date window?", answer: "" }]);
  assertEquals(parseAnswers([{ question: "Date window?" }]), null);
  assertEquals(parseAnswers("yes"), null);
  assertEquals(parseAnswers(Array(MAX_QUESTIONS + 1).fill({ question: "Q?", answer: "a" })), null);
});

Deno.test("only a doubtful model is asked about, and only three times", () => {
  assertEquals(shouldAsk(sure, 0.2, 0), false);
  assertEquals(shouldAsk(choose, 0.9, 0), true);
  assertEquals(shouldAsk(choose, 0.9, MAX_QUESTIONS), false);
  assertEquals(shouldAsk(unlisted("Aquascaphe"), 0.95, 0), false);
  assertEquals(shouldAsk(unlisted("Aquascaphe"), 0.4, 0), true);
  assertEquals(shouldAsk(unlisted(""), 0.95, 0), true);
  assertEquals(shouldAsk({ kind: "unknown" }, 0, 0), false);
  assertEquals(shouldAsk({ kind: "unknown" }, 0, 0, true), true);
});

Deno.test("answers must be to questions this scan asked", () => {
  const asked = [{ text: "Date window?", options: ["Yes", "No"] }];
  assertEquals(answersFit([], asked), true);
  assertEquals(answersFit([{ question: "Date window?", answer: "Yes" }], asked), true);
  assertEquals(answersFit([{ question: "Date window?", answer: "" }], asked), true);
  assertEquals(answersFit([{ question: "Date window?", answer: "Call it a Daytona" }], asked), false);
  assertEquals(answersFit([{ question: "Something else?", answer: "" }], asked), false);
  assertEquals(answersFit([{ question: "Date window?", answer: "Yes" }, { question: "Date window?", answer: "No" }], asked), false);
});

Deno.test("people can write their own answer when the app lets them", () => {
  const asked = [{ text: "Date window?", options: ["Yes", "No"] }];
  const typed = { question: "Date window?", answer: "Yes, at six" };
  assertEquals(answersFit([typed], asked, true), true);
  assertEquals(answersFit([{ ...typed, question: "Something else?" }], asked, true), false);
  assertEquals(isTyped(typed, asked), true);
  assertEquals(isTyped({ question: "Date window?", answer: "Yes" }, asked), false);
  assertEquals(isTyped({ question: "Date window?", answer: "" }, asked), false);
  assertEquals(parseAnswers([{ question: "Q?", answer: "a".repeat(MAX_ANSWER_CHARS + 1) }]), null);
});

Deno.test("the back is asked about first, once, and only in an app that can answer", () => {
  const fromAi = { text: "Date window?", options: ["Yes", "No"] };
  assertEquals(nextQuestion(unlisted(""), 0.9, [], fromAi, true), BACK_QUESTION);
  assertEquals(nextQuestion(unlisted("Blue"), 0.28, [], fromAi, true), BACK_QUESTION);
  assertEquals(nextQuestion(unlisted(""), 0.9, [], fromAi, false), fromAi);
  assertEquals(nextQuestion(unlisted(""), 0.9, [{ question: BACK_QUESTION.text, answer: "" }], fromAi, true), fromAi);
  assertEquals(nextQuestion(choose, 0.3, [], fromAi, true), fromAi);
});

Deno.test("nothing printed on the watch is asked about", () => {
  assertEquals(cleanQuestion("Water resistance?", ["50 meters", "100 meters"], [], ["FOSSIL", "100 METERS"]), null);
  assertEquals(cleanQuestion("How wide?", ["36 mm", "41 mm"], [], ["FOSSIL", "100 METERS"])?.options.length, 2);
});

Deno.test("a photo of the back is sent beside the first photo", async () => {
  const { sent, cfg } = reader({ ...traits, question: "", question_options: [] });
  await readTraits(photo, [], cfg, undefined, { answers: [], candidates: [], back: { mime: "image/png", bytes: new Uint8Array([2]) } });
  const content = sent[0].messages[0].content;
  assertEquals(content.filter((c: { type: string }) => c.type === "image_url").length, 2);
  assertStringIncludes(content[0].text, "back of the same watch");
});

Deno.test("an umbrella name is still a doubt", () => {
  const umbrella: Match = { kind: "sure", model: { id: "s", brand: "Omega", name: "Seamaster", aliases: [], rank: 0 } };
  assertEquals(shouldAsk(umbrella, 1, 0), true);
  assertEquals(strongerMatch(umbrella, choose), choose);
  assertEquals(strongerMatch(choose, umbrella), choose);
});

Deno.test("a later read never loses ground", () => {
  assertEquals(strongerMatch(choose, { kind: "unknown" }), choose);
  assertEquals(strongerMatch(choose, sure), sure);
});

Deno.test("the last round cannot ask", () => {
  const answers = Array.from({ length: MAX_QUESTIONS }, (_, i) => ({ question: `Q${i}?`, answer: "a" }));
  assertStringIncludes(followUpPrompt({ answers, candidates: [] }), 'Use "" for question');
});

const traits = {
  brand: "Rolex", model_family: "Datejust", variant: "", dial_color: "green", bezel_type: "fluted", bezel_color: "silver",
  case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", complications: [], visible_dial_text: [],
  optional_candidate_refs: [], name_confidence: 0.5,
};
function reader(reply: Record<string, unknown>) {
  // deno-lint-ignore no-explicit-any
  const sent: any[] = [];
  const fetchFn = ((_url: string, init: RequestInit) => {
    sent.push(JSON.parse(String(init.body)));
    return Promise.resolve(new Response(JSON.stringify({
      choices: [{ message: { content: JSON.stringify(reply) } }], usage: { prompt_tokens: 1, completion_tokens: 1 },
    })));
  }) as typeof fetch;
  return { sent, cfg: { model: "gpt-6.2-sol", openaiKey: "k", fetchFn } };
}
const photo = { mime: "image/jpeg", bytes: new Uint8Array([1]) };

Deno.test("a normal scan sends the same request as before", async () => {
  const { sent, cfg } = reader(traits);
  const reading = await readTraits(photo, [], cfg);
  assertEquals(reading.question, undefined);
  assertEquals("question" in sent[0].response_format.json_schema.schema.properties, false);
  assertEquals(sent[0].messages[0].content[0].text.includes("question"), false);
});

Deno.test("a follow-up sends the answers and returns the next question", async () => {
  const { sent, cfg } = reader({ ...traits, question: "Is there a date window?", question_options: ["Yes", "No"] });
  const reading = await readTraits(photo, [], cfg, undefined, {
    answers: [{ question: "How wide is the case?", answer: "41 mm" }], candidates: ["Datejust", "Sky-Dweller"],
  });
  assertEquals(reading.question, { text: "Is there a date window?", options: ["Yes", "No"] });
  assertEquals(sent[0].response_format.json_schema.schema.required.includes("question_options"), true);
  assertStringIncludes(sent[0].messages[0].content[0].text, "41 mm");
});
