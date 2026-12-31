// Re-encodes a JPEG for upload-size benchmarks. Uses macOS `sips` or ImageMagick `magick`.
export async function prepareUpload(
  bytes: Uint8Array,
  maxSide?: number,
  quality?: number,
): Promise<Uint8Array> {
  if (!maxSide && !quality) return bytes;
  const dir = await Deno.makeTempDir();
  const input = `${dir}/in.jpg`, output = `${dir}/out.jpg`;
  await Deno.writeFile(input, bytes);
  const q = Math.round((quality ?? 0.85) * 100);
  const sips = new Deno.Command("sips", {
    args: [
      ...(maxSide ? ["-Z", String(maxSide)] : []),
      "-s", "format", "jpeg",
      "-s", "formatOptions", String(q),
      input, "--out", output,
    ],
    stdout: "null",
    stderr: "piped",
  });
  const magick = new Deno.Command("magick", {
    args: [
      input,
      ...(maxSide ? ["-resize", `${maxSide}x${maxSide}>`] : []),
      "-quality", String(q),
      output,
    ],
    stdout: "null",
    stderr: "piped",
  });
  try {
    let ran = await sips.output().catch(() => null);
    if (!ran || ran.code !== 0) ran = await magick.output();
    if (ran.code !== 0) {
      throw new Error("Need macOS sips or ImageMagick magick to resize upload JPEGs.");
    }
    return await Deno.readFile(output);
  } finally {
    await Deno.remove(dir, { recursive: true }).catch(() => {});
  }
}
