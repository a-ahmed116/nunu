import { hmacHex, networkKey } from "./networkKey";
import { createQrToken, isQrId, newQrId, verifyQrToken } from "./qrToken";
import { checkUsage, type UsageEnv } from "./usage";

export { Room } from "./room";

const JSON_HEADERS = { "content-type": "application/json; charset=utf-8" };
const NO_STORE = { "cache-control": "no-store" };
const ROOM_KIND_HEADER = "x-nunu-room-kind";
const MAX_QR_BODY_BYTES = 256;

const jsonResponse = (body: unknown, status: number, extraHeaders: Record<string, string> = {}): Response =>
  new Response(JSON.stringify(body), { status, headers: { ...JSON_HEADERS, ...extraHeaders } });

const forwardToRoom = (request: Request, env: Env, roomName: string, kind: "net" | "qr"): Promise<Response> => {
  const forwarded = new Request(request);
  forwarded.headers.set(ROOM_KIND_HEADER, kind);
  return env.ROOM.get(env.ROOM.idFromName(roomName)).fetch(forwarded);
};

const handleSocket = async (request: Request, env: Env): Promise<Response> => {
  if (request.method !== "GET") return jsonResponse({ error: "method_not_allowed" }, 405, { allow: "GET" });
  if (request.headers.get("upgrade")?.toLowerCase() !== "websocket") {
    return jsonResponse({ error: "upgrade_required" }, 426, { upgrade: "websocket" });
  }
  const url = new URL(request.url);
  const qrToken = url.searchParams.get("qr");
  if (qrToken !== null) {
    const id = await verifyQrToken(env.ROOM_KEY_SECRET, qrToken, Date.now());
    if (!id) return jsonResponse({ error: "invalid_qr" }, 403);
    return forwardToRoom(request, env, `qr:${await hmacHex(env.ROOM_KEY_SECRET, id)}`, "qr");
  }
  const key = networkKey(request.headers.get("cf-connecting-ip"));
  if (!key) return jsonResponse({ error: "unknown_network" }, 400);
  return forwardToRoom(request, env, `net:${await hmacHex(env.ROOM_KEY_SECRET, key)}`, "net");
};

const readQrId = async (request: Request): Promise<string | null | undefined> => {
  const text = await request.text();
  if (text.length === 0) return undefined;
  if (text.length > MAX_QR_BODY_BYTES) return null;
  try {
    const body: unknown = JSON.parse(text);
    if (typeof body !== "object" || body === null || Array.isArray(body)) return null;
    const { id } = body as { id?: unknown };
    if (id === undefined) return undefined;
    return isQrId(id) ? id : null;
  } catch {
    return null;
  }
};

const handleQr = async (request: Request, env: Env): Promise<Response> => {
  if (request.method !== "POST") return jsonResponse({ error: "method_not_allowed" }, 405, { allow: "POST" });
  const id = await readQrId(request);
  if (id === null) return jsonResponse({ error: "bad_request" }, 400, NO_STORE);
  const token = await createQrToken(env.ROOM_KEY_SECRET, id ?? newQrId(), Date.now());
  return jsonResponse(token, 200, NO_STORE);
};

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const { pathname } = new URL(request.url);

    if (pathname === "/api/health") {
      if (request.method !== "GET") return jsonResponse({ error: "method_not_allowed" }, 405, { allow: "GET" });
      return jsonResponse({ ok: true }, 200, NO_STORE);
    }
    if (pathname === "/api/ws") return handleSocket(request, env);
    if (pathname === "/api/qr") return handleQr(request, env);

    return jsonResponse({ error: "not_found" }, 404);
  },

  async scheduled(controller: ScheduledController, env: Env & UsageEnv): Promise<void> {
    await checkUsage(env, controller.scheduledTime);
  },
};

