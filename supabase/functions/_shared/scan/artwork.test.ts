import { assert, assertEquals, assertRejects } from "@std/assert";
import { drawWatch, lookKey, lookOf } from "./artwork.ts";
import { AiError, toBase64 } from "./read.ts";
import type { CanonicalModel, Traits } from "./types.ts";

const model: CanonicalModel = { id: "rolex-submariner", brand: "Rolex", name: "Submariner", aliases: [], rank: 1 };
const traits: Traits = {
  brand: "Rolex", model_family: "Submariner", variant: "Hulk", dial_color: "green", bezel_type: "dive", bezel_color: "green", complications: [],
  case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", visible_dial_text: [], optional_candidate_refs: [],
};
const look = lookOf(model.id, traits);
const photo = { mime: "image/jpeg", bytes: new Uint8Array([0xff, 0xd8, 1]) };

/** Only the outer chunks of a WebP, because nothing here reads the pixels. */
function webp(...tags: string[]): Uint8Array<ArrayBuffer> {
  const text = (s: string) => [...new TextEncoder().encode(s)];
  return new Uint8Array([...text("RIFF"), 0, 0, 0, 0, ...text("WEBP"), ...tags.flatMap((t) => [...text(t), 3, 0, 0, 0, 1, 2, 3, 0])]);
}
const cutout = webp("VP8X", "ALPH", "VP8 ");
let sent: FormData;
const reply = (bytes: Uint8Array) => ((_url: string, init: RequestInit) => {
  sent = init.body as FormData;
  return Promise.resolve(Response.json({
    data: [{ b64_json: toBase64(bytes) }],
    usage: { input_tokens: 1100, input_tokens_details: { image_tokens: 1000, text_tokens: 100 }, output_tokens: 1500 },
  }));
}) as unknown as typeof fetch;
const draw = (fetchFn: typeof fetch, style?: typeof photo) =>
  drawWatch({ model, look, photo, style }, { openaiKey: "sk-secret", fetchFn });

Deno.test("a look has one stable key that is safe as a file name", () => {
  assertEquals(lookKey(look), "rolex-submariner.green.steel.dive.green.metal_bracelet");
  assertEquals(lookKey(look), lookKey(lookOf(model.id, { ...traits, variant: "", visible_dial_text: ["x"] })));
  assert(/^[a-z0-9_.-]+$/.test(lookKey({ ...look, model_id: "../Évil/ID" })));
  assert(lookKey(look) !== lookKey({ ...look, dial_color: "black" }));
});

Deno.test("one model with two bezel colors is two pictures", () => {
  const gmt: Traits = { ...traits, model_family: "GMT-Master II", dial_color: "black", bezel_type: "gmt" };
  const key = (t: Traits) => lookKey(lookOf("rolex-gmt-master-ii", t));
  assert(key({ ...gmt, bezel_color: "multicolor" }) !== key({ ...gmt, bezel_color: "blue" }));
  assertEquals(key({ ...gmt, bezel_color: "unknown" }), "rolex-gmt-master-ii.black.steel.gmt.unknown.metal_bracelet");
  const { bezel_color: _, ...stored } = gmt;
  assertEquals(key(stored as Traits), key({ ...gmt, bezel_color: "unknown" }));
});

Deno.test("the drawing prompt names the bezel color only when it was read", async () => {
  const promptFor = async (bezel_color: Traits["bezel_color"]) => {
    await drawWatch({ model, look: { ...look, bezel_color }, photo }, { openaiKey: "k", fetchFn: reply(cutout) });
    return String(sent.get("prompt"));
  };
  assert((await promptFor("blue")).includes("Bezel color: blue. Match the bezel color in the first image exactly."));
  assert(!(await promptFor("unknown")).includes("Bezel color:"));
});

Deno.test("a cutout comes back with its cost", async () => {
  const r = await draw(reply(cutout), { mime: "image/png", bytes: cutout });
  assertEquals(r.webp, cutout);
  assertEquals(r.usd, (1000 * 8 + 100 * 5 + 1500 * 30) / 1e6);
  assertEquals(sent.getAll("image[]").length, 2);
  assertEquals(
    ["background", "size", "output_format", "quality"].map((k) => sent.get(k)),
    ["transparent", "1024x1536", "webp", "low"],
  );
});

Deno.test("a picture without a clear background is refused", async () => {
  for (const bytes of [webp("VP8X", "VP8 "), webp("VP8 "), new Uint8Array([0xff, 0xd8, 1]), cutout.slice(0, 14)]) {
    assertEquals((await assertRejects(() => draw(reply(bytes)), AiError)).code, "bad_reply");
  }
});

Deno.test("an image model with no known price is refused", async () => {
  const e = await assertRejects(() => drawWatch({ model, look, photo }, { openaiKey: "k", model: "other" }), AiError);
  assertEquals(e.code, "no_price");
});
