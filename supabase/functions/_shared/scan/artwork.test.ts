import { assert, assertEquals, assertRejects } from "@std/assert";
import { canShow, drawWatch, lookKey, lookOf } from "./artwork.ts";
import { AiError, toBase64 } from "./read.ts";
import type { CanonicalModel, Traits } from "./types.ts";

const model: CanonicalModel = { id: "rolex-submariner", brand: "Rolex", name: "Submariner", aliases: [], rank: 1 };
const traits: Traits = {
  brand: "Rolex", model_family: "Submariner", variant: "Hulk", dial_color: "green", bezel_type: "dive", bezel_color: "green", complications: [],
  case_shape: "round", case_material: "steel", strap_type: "metal_bracelet", visible_dial_text: [], optional_candidate_refs: [],
};
const look = lookOf(model.id, traits);
const photo = { mime: "image/jpeg", bytes: new Uint8Array([0xff, 0xd8, 1]) };

const textBytes = (s: string) => [...new TextEncoder().encode(s)];
/** Only the outer chunks of a WebP, because nothing here reads the pixels. */
function webp(...tags: string[]): Uint8Array<ArrayBuffer> {
  return new Uint8Array([...textBytes("RIFF"), 0, 0, 0, 0, ...textBytes("WEBP"), ...tags.flatMap((t) => [...textBytes(t), 3, 0, 0, 0, 1, 2, 3, 0])]);
}
/** Minimal lossless VP8L WebP with signature 0x2f and alpha_is_used at bit 28. */
function vp8l(alpha: boolean): Uint8Array<ArrayBuffer> {
  const bits = alpha ? (1 << 28) : 0;
  const header = new Uint8Array(5);
  header[0] = 0x2f;
  new DataView(header.buffer).setUint32(1, bits, true);
  return new Uint8Array([
    ...textBytes("RIFF"), 0, 0, 0, 0, ...textBytes("WEBP"),
    ...textBytes("VP8L"), 5, 0, 0, 0, ...header, 0,
  ]);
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
const draw = (fetchFn: typeof fetch) =>
  drawWatch({ model, look, photo }, { openaiKey: "sk-secret", fetchFn });

Deno.test("a look has one stable key that is safe as a file name", () => {
  assertEquals(lookKey(look), "rolex-submariner.green.steel.dive.green.metal_bracelet");
  assertEquals(lookKey(look), lookKey(lookOf(model.id, { ...traits, variant: "", visible_dial_text: ["x"] })));
  assert(/^[a-z0-9_.-]+$/.test(lookKey({ ...look, model_id: "../Évil/ID" })));
  assert(lookKey(look) !== lookKey({ ...look, dial_color: "black" }));
});

Deno.test("a picture stands in for the same watch read with another metal, and for no other watch", () => {
  const t80 = { ...traits, dial_color: "silver", bezel_type: "smooth", bezel_color: "silver" } as Traits;
  const key = lookKey(lookOf("timex-t80", { ...t80, case_material: "unknown" }));
  const fits = (over: Partial<Traits>, k = key) => canShow(k, lookOf("timex-t80", { ...t80, ...over }));
  assertEquals([fits({ case_material: "unknown" }), fits({}), fits({ case_material: "resin" })], [true, true, true]);
  assertEquals([fits({ dial_color: "blue" }), fits({ strap_type: "leather" }), fits({ bezel_color: "gold" })], [false, false, false]);
  const steel = lookKey(lookOf("timex-t80", t80));
  assertEquals([fits({ case_material: "titanium" }, steel), fits({ case_material: "rose_gold" }, steel)], [true, false]);
  // Without a bezel color, an unread metal could be gold.
  const blind = { ...t80, bezel_color: "unknown" } as Traits;
  assertEquals(canShow(lookKey(lookOf("timex-t80", { ...blind, case_material: "unknown" })), lookOf("timex-t80", blind)), false);
  assertEquals(canShow("timex-t80.silver.steel.smooth.metal_bracelet", lookOf("timex-t80", t80)), false);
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

Deno.test("a cutout comes back with its cost, for both lossy ALPH and lossless VP8L alpha WebPs", async () => {
  const r = await draw(reply(cutout));
  assertEquals(r.webp, cutout);
  assertEquals(r.usd, (1000 * 8 + 100 * 5 + 1500 * 30) / 1e6);
  assertEquals(sent.getAll("image[]").length, 1);
  assertEquals(
    ["background", "size", "output_format", "quality"].map((k) => sent.get(k)),
    ["transparent", "1024x1536", "webp", "low"],
  );
  const lossless = vp8l(true);
  assertEquals((await draw(reply(lossless))).webp, lossless);
});

Deno.test("a picture without a clear background is refused", async () => {
  for (const bytes of [webp("VP8X", "VP8 "), webp("VP8 "), vp8l(false), new Uint8Array([0xff, 0xd8, 1]), cutout.slice(0, 14)]) {
    assertEquals((await assertRejects(() => draw(reply(bytes)), AiError)).code, "bad_reply");
  }
});

Deno.test("an image model with no known price is refused", async () => {
  const e = await assertRejects(() => drawWatch({ model, look, photo }, { openaiKey: "k", model: "other" }), AiError);
  assertEquals(e.code, "no_price");
});
