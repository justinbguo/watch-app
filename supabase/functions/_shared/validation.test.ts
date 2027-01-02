import { assertEquals } from "@std/assert";
import {
  BUCKET_LIMITS,
  decodeValidatedBase64Image,
  decodeScanPhotos,
  detectImageMimeFromBytes,
  isUuid,
  parseOcrText,
  validateUploadRequest,
} from "./validation.ts";

Deno.test("detectImageMimeFromBytes recognizes JPEG, PNG, WebP, and HEIC", () => {
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0, 0, 0, 0, 0]);
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0]);
  const webp = new Uint8Array([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50]);
  const heic = new Uint8Array([0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63]);
  const html = new TextEncoder().encode("<html><script>alert(1)</script></html>");

  assertEquals(detectImageMimeFromBytes(jpeg), "image/jpeg");
  assertEquals(detectImageMimeFromBytes(png), "image/png");
  assertEquals(detectImageMimeFromBytes(webp), "image/webp");
  assertEquals(detectImageMimeFromBytes(heic), "image/heic");
  assertEquals(detectImageMimeFromBytes(html), null);
});

Deno.test("decodeValidatedBase64Image rejects disguised HTML and oversized payloads", () => {
  const fakeImg = btoa("<html>not a jpeg</html>");
  const badResult = decodeValidatedBase64Image(fakeImg, 1024);
  assertEquals(badResult.ok, false);
  if (!badResult.ok) assertEquals(badResult.error.status, 400);

  const validJpegBytes = new Uint8Array(64);
  validJpegBytes[0] = 0xff;
  validJpegBytes[1] = 0xd8;
  validJpegBytes[2] = 0xff;
  const b64 = btoa(String.fromCharCode(...validJpegBytes));

  const tooBig = decodeValidatedBase64Image(b64, 32);
  assertEquals(tooBig.ok, false);
  if (!tooBig.ok) assertEquals(tooBig.error.status, 413);

  const okRes = decodeValidatedBase64Image(`data:image/jpeg;base64,${b64}`, 1024);
  assertEquals(okRes.ok, true);
  if (okRes.ok) assertEquals(okRes.value.mime, "image/jpeg");
});

Deno.test("validateUploadRequest enforces per-bucket size caps and allowed MIMEs", () => {
  const valid = validateUploadRequest({
    bucket: "avatars",
    content_type: "image/jpeg",
    byte_size: 1024,
  });
  assertEquals(valid.ok, true);

  const oversizedAvatar = validateUploadRequest({
    bucket: "avatars",
    content_type: "image/jpeg",
    byte_size: BUCKET_LIMITS.avatars + 1,
  });
  assertEquals(oversizedAvatar.ok, false);
  if (!oversizedAvatar.ok) assertEquals(oversizedAvatar.error.status, 413);

  const badMime = validateUploadRequest({
    bucket: "watch-photos",
    content_type: "image/svg+xml",
    byte_size: 512,
  });
  assertEquals(badMime.ok, false);
  if (!badMime.ok) assertEquals(badMime.error.status, 400);
});

Deno.test("isUuid accepts canonical UUIDs and rejects garbage", () => {
  assertEquals(isUuid("11111111-1111-1111-1111-111111111111"), true);
  assertEquals(isUuid("not-a-uuid"), false);
  assertEquals(isUuid(123), false);
});

Deno.test("parseOcrText keeps only lines of text", () => {
  assertEquals(parseOcrText(["ROLEX", 5, null, "Submariner"]), ["ROLEX", "Submariner"]);
  assertEquals(parseOcrText("ROLEX"), []);
});


Deno.test("paired scans validate the back as strictly as the front before any AI call", () => {
  const jpeg = btoa(String.fromCharCode(255, 216, 255, 224, 0, 0, 0, 0, 0, 0, 0, 0));
  const pair = decodeScanPhotos({ image_base64: jpeg, caseback_image_base64: jpeg, caseback_ocr_text: ["14060", 7] });
  assertEquals(pair.ok, true);
  if (pair.ok) assertEquals(pair.value.caseback?.ocr, ["14060"]);
  const old = decodeScanPhotos({ image_base64: jpeg });
  assertEquals(old.ok, true);
  if (old.ok) assertEquals(old.value.caseback, undefined);
  for (const back of [null, 7, "", "not base64", btoa("<html>not a photo</html>"),
    btoa(String.fromCharCode(0, 0, 0, 24, 102, 116, 121, 112, 104, 101, 105, 99))]) {
    assertEquals(decodeScanPhotos({ image_base64: jpeg, caseback_image_base64: back }).ok, false);
  }
});
