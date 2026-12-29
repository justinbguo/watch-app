// Draws TimeBox's own picture of a watch: which watch comes from the person's photo, how to frame
// it comes from one of our cutouts. One picture per look, so it is paid for once.
import { AiError, callProvider } from "./read.ts";
import type { CanonicalModel, Look, Traits } from "./types.ts";

export type WatchName = Pick<CanonicalModel, "brand" | "name">;
interface Picture {
  mime: string;
  bytes: Uint8Array;
}
export interface ArtworkConfig {
  openaiKey: string;
  model?: string;
  quality?: string;
  timeoutMs?: number;
  fetchFn?: typeof fetch;
}

export function lookOf(modelId: string, t: Traits): Look {
  const { dial_color, case_material, bezel_type, strap_type } = t;
  // Scans stored before bezel color was read do not have the field.
  const bezel_color = t.bezel_color ?? "unknown";
  return { model_id: modelId, dial_color, case_material, bezel_type, bezel_color, strap_type };
}

export function lookKey(l: Look): string {
  return [l.model_id, l.dial_color, l.case_material, l.bezel_type, l.bezel_color, l.strap_type]
    .map((s) => s.toLowerCase().replace(/[^a-z0-9_]+/g, "-")).join(".");
}

/** Dollars per million tokens for gpt-image-2.5-sunburst, from OpenAI's price page, December 28, 2026. */
const USD_PER_M: Record<string, { text: number; image: number; out: number }> = {
  "gpt-image-2.5-sunburst": { text: 5, image: 8, out: 30 },
};

const say = (s: string) => s.replaceAll("_", " ");
const isKnown = (s: string) => s !== "unknown" && s !== "other";
function prompt(m: WatchName, l: Look, hasStyle: boolean): string {
  const parts: [string, string][] = [
    [l.dial_color, "dial"], [l.case_material, "case"], [l.bezel_type, "bezel"], [l.strap_type, "strap"],
  ];
  const seen = parts.filter(([v]) => isKnown(v)).map(([v, part]) => `${say(v)} ${part}`).join(", ");
  return `Studio product photograph of the exact watch shown in the reference image (the first image, ${m.brand} ${m.name}${seen ? `: ${seen}` : ""}). Stay completely faithful to the reference watch: preserve the exact brand logo and wordmark, dial typography (including SWISS MADE and model text), indices and numerals, dial texture, sub-dials, date window and complications, bezel markings, crown and pushers, case shape and finishing, hand style, and exact strap or bracelet.
${isKnown(l.bezel_color) ? `Bezel color: ${l.bezel_color}. Match the bezel color in the first image exactly. If it has two colors, keep both and split them in the same places.\n` : ""}${hasStyle ? "The second image shows only how to frame the watch: angle, size and lighting. Copy nothing else from it.\n" : ""}Perfectly centered, straight-on 0° front view in vertical orientation, full watch and strap or bracelet visible with zero clipping, hands set cleanly around 10:10. Move the hands from where the first image shows them: draw exactly as many hands as the watch has, never a second copy of one, and leave nothing at the old positions.
Crisp, even luxury watch e-commerce studio lighting on a transparent background, with no white fill, so the picture sits on any color. Zero drop shadows, zero reflections, zero props, zero human hands or wrists, zero text overlays, zero borders.`;
}

/** True for a WebP with a see-through part. OpenAI leaves the ALPH chunk out of a picture that has none. */
function isCutout(webp: Uint8Array): boolean {
  const tag = (at: number) => String.fromCharCode(...webp.subarray(at, at + 4));
  if (tag(0) !== "RIFF" || tag(8) !== "WEBP") return false;
  const view = new DataView(webp.buffer, webp.byteOffset, webp.byteLength);
  for (let at = 12; at + 8 <= webp.length;) {
    const size = view.getUint32(at + 4, true);
    if (tag(at) === "ALPH") return size > 1;
    at += 8 + size + size % 2;
  }
  return false;
}

export async function drawWatch(
  input: { model: WatchName; look: Look; photo: Picture; style?: Picture }, cfg: ArtworkConfig,
): Promise<{ webp: Uint8Array; usd: number }> {
  const model = cfg.model ?? "gpt-image-2.5-sunburst";
  const price = USD_PER_M[model];
  if (!price) throw new AiError("no_price", `No price is set for ${model}, so its cost can't be counted.`);
  if (!cfg.openaiKey) throw new AiError("no_key", "Pictures need an OpenAI key.");

  const form = new FormData();
  const fields = {
    model, prompt: prompt(input.model, input.look, !!input.style), quality: cfg.quality ?? "low",
    size: "1024x1536", background: "transparent", output_format: "webp",
    // A tenth the size of a PNG, with no loss to see at phone size.
    output_compression: "85",
  };
  for (const [k, v] of Object.entries(fields)) form.append(k, v);
  const add = (p: Picture, name: string) =>
    form.append("image[]", new Blob([new Uint8Array(p.bytes)], { type: p.mime }), `${name}.${p.mime === "image/png" ? "png" : "jpg"}`);
  add(input.photo, "watch");
  if (input.style) add(input.style, "style");

  const r = await callProvider("OpenAI", "https://api.openai.com/v1/images/edits", {
    method: "POST", headers: { authorization: `Bearer ${cfg.openaiKey}` }, body: form,
  }, { model, timeoutMs: cfg.timeoutMs ?? 120_000, fetchFn: cfg.fetchFn });

  const b64 = r?.data?.[0]?.b64_json, u = r?.usage;
  if (typeof b64 !== "string" || typeof u?.output_tokens !== "number") {
    throw new AiError("bad_reply", "OpenAI sent no picture.");
  }
  let webp: Uint8Array;
  try {
    webp = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  } catch {
    throw new AiError("bad_reply", "OpenAI sent a picture that can't be read.");
  }
  if (!isCutout(webp)) throw new AiError("bad_reply", "The picture came back without a clear background.");
  const image = u.input_tokens_details?.image_tokens ?? u.input_tokens ?? 0, text = u.input_tokens_details?.text_tokens ?? 0;
  return { webp, usd: (image * price.image + text * price.text + u.output_tokens * price.out) / 1e6 };
}
