import { ApiError, err, ok, Result } from "./types.ts";

export const CORS_HEADERS: Readonly<Record<string, string>> = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers":
    "authorization, x-client-info, apikey, content-type, x-request-id, svix-id, svix-timestamp, svix-signature, x-superwall-signature, x-superwall-timestamp",
  "access-control-allow-methods": "GET, POST, OPTIONS",
  "x-content-type-options": "nosniff",
  "cache-control": "no-store",
};

export function createRequestId(req: Request): string {
  const incoming = req.headers.get("x-request-id")?.trim();
  if (incoming && /^[a-zA-Z0-9._-]{8,64}$/.test(incoming)) {
    return incoming;
  }
  return crypto.randomUUID();
}

export function handlePreflight(req: Request): Response | null {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  return null;
}

export function jsonResponse(
  body: unknown,
  status: number,
  requestId: string,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "content-type": "application/json; charset=utf-8",
      "x-request-id": requestId,
    },
  });
}

export function errorResponse(error: ApiError, requestId: string): Response {
  return jsonResponse(
    {
      error: {
        code: error.code,
        message: error.message,
        request_id: requestId,
        ...(error.details ? { details: error.details } : {}),
      },
    },
    error.status,
    requestId,
  );
}

export async function readBoundedText(
  req: Request,
  maxBytes: number,
): Promise<Result<string>> {
  const declared = req.headers.get("content-length");
  if (declared !== null) {
    const parsed = Number.parseInt(declared, 10);
    if (Number.isFinite(parsed) && parsed > maxBytes) {
      return err({
        code: "payload_too_large",
        message: `Payload exceeds maximum size of ${maxBytes} bytes.`,
        status: 413,
      });
    }
  }

  const buffer = await req.arrayBuffer();
  if (buffer.byteLength > maxBytes) {
    return err({
      code: "payload_too_large",
      message: `Payload exceeds maximum size of ${maxBytes} bytes.`,
      status: 413,
    });
  }

  return ok(new TextDecoder("utf-8").decode(buffer));
}

export async function parseJsonBody(
  req: Request,
  maxBytes = 1024 * 1024,
): Promise<Result<Record<string, unknown>>> {
  const raw = await readBoundedText(req, maxBytes);
  if (!raw.ok) return raw;
  if (raw.value.trim().length === 0) {
    return ok({});
  }

  try {
    const parsed: unknown = JSON.parse(raw.value);
    if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
      return err({
        code: "bad_request",
        message: "JSON body must be an object.",
        status: 400,
      });
    }
    return ok(parsed as Record<string, unknown>);
  } catch {
    return err({
      code: "bad_request",
      message: "Invalid JSON body.",
      status: 400,
    });
  }
}

export function logStructured(
  level: "info" | "warn" | "error",
  event: string,
  fields: Record<string, unknown>,
): void {
  const entry = JSON.stringify({
    ts: new Date().toISOString(),
    level,
    event,
    ...fields,
  });
  if (level === "error") {
    console.error(entry);
  } else if (level === "warn") {
    console.warn(entry);
  } else {
    console.info(entry);
  }
}
