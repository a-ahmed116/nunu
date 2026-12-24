const JSON_HEADERS = { "content-type": "application/json; charset=utf-8" };

const jsonResponse = (body: unknown, status: number, extraHeaders: Record<string, string> = {}): Response =>
  new Response(JSON.stringify(body), { status, headers: { ...JSON_HEADERS, ...extraHeaders } });

export default {
  fetch(request: Request): Response {
    const { pathname } = new URL(request.url);

    if (pathname === "/api/health") {
      if (request.method !== "GET") return jsonResponse({ error: "method_not_allowed" }, 405, { allow: "GET" });
      return jsonResponse({ ok: true }, 200, { "cache-control": "no-store" });
    }

    return jsonResponse({ error: "not_found" }, 404);
  },
};
