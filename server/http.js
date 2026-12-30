const MAX_BODY_BYTES = 16 * 1024;

export class HttpError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

/**
 * The recovery code travels in its own header: the host reads Authorization
 * itself to admit API keys.
 */
export function playerCode(request) {
  return request.headers.get("x-player-code");
}

export async function readJson(request) {
  // Requiring JSON makes a cross-site form post impossible without CORS.
  if (!request.headers.get("content-type")?.startsWith("application/json")) {
    throw new HttpError(415, "json_required");
  }
  const text = await request.text();
  if (Buffer.byteLength(text) > MAX_BODY_BYTES) throw new HttpError(413, "body_too_large");
  try {
    return JSON.parse(text);
  } catch {
    throw new HttpError(400, "invalid_json");
  }
}

/** Wrap a handler that returns plain data, and turn errors into JSON. */
export function route(handler) {
  return async (request) => {
    try {
      return Response.json(await handler(request), { headers: { "cache-control": "no-store" } });
    } catch (error) {
      const known = error instanceof HttpError;
      if (!known) console.error("ranking api failed:", error?.message);
      return Response.json(
        { error: known ? error.code : "server_error" },
        { status: known ? error.status : 500, headers: { "cache-control": "no-store" } },
      );
    }
  };
}
