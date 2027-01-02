import { err, ok, Result } from "./types.ts";

export type AllowedBucket = "watch-photos" | "feed-photos" | "avatars";
export type AllowedImageMime = "image/jpeg" | "image/png" | "image/webp" | "image/heic";

export const BUCKET_LIMITS: Readonly<Record<AllowedBucket, number>> = {
  "watch-photos": 10 * 1024 * 1024,
  "feed-photos": 10 * 1024 * 1024,
  avatars: 5 * 1024 * 1024,
};

const MIME_EXTENSIONS: Readonly<Record<AllowedImageMime, string>> = {
  "image/jpeg": "jpg",
  "image/png": "png",
  "image/webp": "webp",
  "image/heic": "heic",
};

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_PATTERN.test(value);
}

export function isAllowedBucket(value: unknown): value is AllowedBucket {
  return (
    value === "watch-photos" ||
    value === "feed-photos" ||
    value === "avatars"
  );
}

export function isAllowedImageMime(value: unknown): value is AllowedImageMime {
  return (
    value === "image/jpeg" ||
    value === "image/png" ||
    value === "image/webp" ||
    value === "image/heic"
  );
}

/** The image model takes no HEIC file. */
export function isDrawableMime(mime: AllowedImageMime): boolean {
  return mime !== "image/heic";
}

export function parseOcrText(value: unknown): string[] {
  return Array.isArray(value)
    ? value.filter((line): line is string => typeof line === "string").slice(0, 40)
    : [];
}

export function extensionForMime(mime: AllowedImageMime): string {
  return MIME_EXTENSIONS[mime];
}

export function detectImageMimeFromBytes(bytes: Uint8Array): AllowedImageMime | null {
  if (bytes.length < 12) return null;

  // JPEG: FF D8 FF
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return "image/jpeg";
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return "image/png";
  }

  // WebP: RIFF....WEBP
  if (
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return "image/webp";
  }

  // HEIC/HEIF ISO BMFF: ....ftyp(heic|heix|hevc|mif1|msf1)
  if (
    bytes[4] === 0x66 &&
    bytes[5] === 0x74 &&
    bytes[6] === 0x79 &&
    bytes[7] === 0x70
  ) {
    const brand = String.fromCharCode(
      bytes[8] ?? 0,
      bytes[9] ?? 0,
      bytes[10] ?? 0,
      bytes[11] ?? 0,
    );
    if (
      brand === "heic" ||
      brand === "heix" ||
      brand === "hevc" ||
      brand === "mif1" ||
      brand === "msf1"
    ) {
      return "image/heic";
    }
  }

  return null;
}

export function decodeValidatedBase64Image(
  rawBase64: string,
  maxBytes: number,
): Result<{ bytes: Uint8Array; mime: AllowedImageMime }> {
  const cleaned = rawBase64
    .replace(/^data:image\/[a-zA-Z0-9.+-]+;base64,/, "")
    .replace(/\s+/g, "");

  if (cleaned.length === 0) {
    return err({
      code: "bad_request",
      message: "Image payload is empty.",
      status: 400,
    });
  }

  const estimatedBytes = Math.ceil((cleaned.length * 3) / 4);
  if (estimatedBytes > maxBytes) {
    return err({
      code: "payload_too_large",
      message: `Image exceeds maximum size of ${maxBytes} bytes.`,
      status: 413,
    });
  }

  let binary: string;
  try {
    binary = atob(cleaned);
  } catch {
    return err({
      code: "bad_request",
      message: "Invalid base64 image payload.",
      status: 400,
    });
  }

  if (binary.length > maxBytes) {
    return err({
      code: "payload_too_large",
      message: `Image exceeds maximum size of ${maxBytes} bytes.`,
      status: 413,
    });
  }

  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }

  const mime = detectImageMimeFromBytes(bytes);
  if (mime === null) {
    return err({
      code: "bad_request",
      message: "Unsupported or invalid image format. Allowed: JPEG, PNG, WebP, HEIC.",
      status: 400,
    });
  }

  return ok({ bytes, mime });
}

export function validateUploadRequest(
  body: Record<string, unknown>,
): Result<{ bucket: AllowedBucket; contentType: AllowedImageMime; byteSize: number }> {
  const bucket = body.bucket;
  const contentType = body.content_type;
  const byteSize = body.byte_size;

  if (!isAllowedBucket(bucket)) {
    return err({
      code: "bad_request",
      message: "bucket must be one of watch-photos, feed-photos, avatars.",
      status: 400,
    });
  }

  if (!isAllowedImageMime(contentType)) {
    return err({
      code: "bad_request",
      message: "content_type must be image/jpeg, image/png, image/webp, or image/heic.",
      status: 400,
    });
  }

  if (
    typeof byteSize !== "number" ||
    !Number.isInteger(byteSize) ||
    byteSize <= 0
  ) {
    return err({
      code: "bad_request",
      message: "byte_size must be a positive integer.",
      status: 400,
    });
  }

  const limit = BUCKET_LIMITS[bucket];
  if (byteSize > limit) {
    return err({
      code: "payload_too_large",
      message: `File exceeds ${bucket} limit of ${limit} bytes.`,
      status: 413,
    });
  }

  return ok({ bucket, contentType, byteSize });
}


/** Validate both photos before reserving any scan quota. Older clients may send only the front. */
export function decodeScanPhotos(body: Record<string, unknown>): Result<{
  front: { bytes: Uint8Array; mime: AllowedImageMime };
  caseback?: { photo: { bytes: Uint8Array; mime: AllowedImageMime }; ocr: string[] };
}> {
  const decode = (value: unknown) => {
    if (typeof value !== "string" || !value) {
      return err({ code: "bad_request" as const, message: "Provide a valid watch photo.", status: 400 });
    }
    const result = decodeValidatedBase64Image(value, BUCKET_LIMITS["watch-photos"]);
    if (result.ok && result.value.mime === "image/heic") {
      return err({ code: "bad_request" as const, message: "Send JPEG, PNG, or WebP photos.", status: 400 });
    }
    return result;
  };
  const front = decode(body.image_base64);
  if (!front.ok) return front;
  if (body.caseback_image_base64 === undefined) return ok({ front: front.value });
  const back = decode(body.caseback_image_base64);
  if (!back.ok) return back;
  return ok({ front: front.value, caseback: { photo: back.value, ocr: parseOcrText(body.caseback_ocr_text) } });
}
