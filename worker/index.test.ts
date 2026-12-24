import worker from "./index";
import { verifyQrToken } from "./qrToken";

const SECRET = "unit-secret";

interface RoomCall {
  name: string;
  kind: string | null;
}

const makeEnv = (calls: RoomCall[] = []): Env =>
  ({
    ROOM_KEY_SECRET: SECRET,
    ROOM: {
      idFromName: (name: string) => name,
      get: (name: string) => ({
        fetch: async (request: Request) => {
          calls.push({ name, kind: request.headers.get("x-nunu-room-kind") });
          return new Response("upgraded", { status: 200 });
        },
      }),
    },
  }) as unknown as Env;

const upgrade = (url: string, headers: Record<string, string> = {}): Request =>
  new Request(url, { headers: { upgrade: "websocket", ...headers } });

describe("worker", () => {
  it("answers health checks", async () => {
    const response = await worker.fetch(new Request("https://nunu.test/api/health"), makeEnv());
    expect(response.status).toBe(200);
    expect(response.headers.get("cache-control")).toBe("no-store");
    expect(await response.json()).toEqual({ ok: true });
  });

  it("returns 404 for unknown api paths", async () => {
    const response = await worker.fetch(new Request("https://nunu.test/api/nope"), makeEnv());
    expect(response.status).toBe(404);
    expect(await response.json()).toEqual({ error: "not_found" });
  });

  it("rejects non-GET on health with 405", async () => {
    const response = await worker.fetch(new Request("https://nunu.test/api/health", { method: "POST" }), makeEnv());
    expect(response.status).toBe(405);
  });

  it("requires a WebSocket upgrade on /api/ws", async () => {
    const response = await worker.fetch(new Request("https://nunu.test/api/ws"), makeEnv());
    expect(response.status).toBe(426);
  });

  it("routes phones with the same IPv6 /64 to the same net room and passes the kind", async () => {
    const calls: RoomCall[] = [];
    const env = makeEnv(calls);
    await worker.fetch(upgrade("https://nunu.test/api/ws", { "cf-connecting-ip": "2001:db8:1:2::a" }), env);
    await worker.fetch(upgrade("https://nunu.test/api/ws", { "cf-connecting-ip": "2001:db8:1:2::b" }), env);
    await worker.fetch(upgrade("https://nunu.test/api/ws", { "cf-connecting-ip": "203.0.113.9" }), env);
    expect(calls[0]).toEqual(calls[1]);
    expect(calls[0]?.name).toMatch(/^net:[0-9a-f]{64}$/);
    expect(calls[0]?.kind).toBe("net");
    expect(calls[2]?.name).not.toBe(calls[0]?.name);
  });

  it("answers 400 when the network is unknown", async () => {
    const response = await worker.fetch(upgrade("https://nunu.test/api/ws"), makeEnv());
    expect(response.status).toBe(400);
  });

  it("creates QR tokens and routes a valid token to a qr room", async () => {
    const calls: RoomCall[] = [];
    const env = makeEnv(calls);
    const created = await worker.fetch(new Request("https://nunu.test/api/qr", { method: "POST" }), env);
    const { token, expiresAt } = (await created.json()) as { token: string; expiresAt: number };
    expect(created.status).toBe(200);
    expect(expiresAt).toBeGreaterThan(Date.now());
    expect(await verifyQrToken(SECRET, token, Date.now())).not.toBeNull();

    await worker.fetch(upgrade(`https://nunu.test/api/ws?qr=${token}`), env);
    const renewed = await worker.fetch(
      new Request("https://nunu.test/api/qr", { method: "POST", body: JSON.stringify({ id: token.split(".")[0] }) }),
      env,
    );
    const second = (await renewed.json()) as { token: string };
    await worker.fetch(upgrade(`https://nunu.test/api/ws?qr=${second.token}`), env);
    expect(calls[0]?.name).toMatch(/^qr:[0-9a-f]{64}$/);
    expect(calls[0]).toEqual(calls[1]);
    expect(calls[0]?.kind).toBe("qr");
  });

  it("rejects bad QR tokens with 403 and bad ids with 400", async () => {
    const env = makeEnv();
    const forbidden = await worker.fetch(upgrade("https://nunu.test/api/ws?qr=nope"), env);
    expect(forbidden.status).toBe(403);
    const bad = await worker.fetch(
      new Request("https://nunu.test/api/qr", { method: "POST", body: JSON.stringify({ id: "short" }) }),
      env,
    );
    expect(bad.status).toBe(400);
  });
});
