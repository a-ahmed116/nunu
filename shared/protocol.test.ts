import { MAX_SDP_LENGTH, parseClientMessage, parseServerMessage } from "./protocol";

const ID = "3f2b8c1e-5a4d-4e6f-9a1b-2c3d4e5f6a7b";
const OTHER = "9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d";

describe("parseClientMessage", () => {
  it("parses a valid hello and strips unknown fields", () => {
    const raw = JSON.stringify({ t: "hello", id: ID, role: "baby", name: "Baby phone", lang: "ar", visible: true, x: 1 });
    expect(parseClientMessage(raw)).toEqual({
      t: "hello",
      id: ID,
      role: "baby",
      name: "Baby phone",
      lang: "ar",
      visible: true,
    });
  });

  it("rejects invalid json, non-objects and unknown types", () => {
    expect(parseClientMessage("nope")).toBeNull();
    expect(parseClientMessage("[]")).toBeNull();
    expect(parseClientMessage("5")).toBeNull();
    expect(parseClientMessage(JSON.stringify({ t: "explode" }))).toBeNull();
    expect(parseClientMessage(JSON.stringify({}))).toBeNull();
  });

  it("enforces name length, role and uuid format", () => {
    const base = { t: "hello", id: ID, role: "baby", name: "ok", lang: "en", visible: false };
    expect(parseClientMessage(JSON.stringify({ ...base, name: "x".repeat(41) }))).toBeNull();
    expect(parseClientMessage(JSON.stringify({ ...base, name: "x".repeat(40) }))).not.toBeNull();
    expect(parseClientMessage(JSON.stringify({ ...base, name: "  " }))).toBeNull();
    expect(parseClientMessage(JSON.stringify({ ...base, role: "admin" }))).toBeNull();
    expect(parseClientMessage(JSON.stringify({ ...base, id: "123" }))).toBeNull();
  });

  it("enforces sdp size and keeps restart", () => {
    const ok = JSON.stringify({ t: "offer", to: OTHER, sdp: "v=0", restart: true });
    expect(parseClientMessage(ok)).toEqual({ t: "offer", to: OTHER, sdp: "v=0", restart: true });
    const big = JSON.stringify({ t: "answer", to: OTHER, sdp: "a".repeat(MAX_SDP_LENGTH + 1) });
    expect(parseClientMessage(big)).toBeNull();
    expect(parseClientMessage(JSON.stringify({ t: "offer", to: OTHER, sdp: "v=0", restart: "yes" }))).toBeNull();
  });

  it("parses simple messages and push subscriptions", () => {
    expect(parseClientMessage(JSON.stringify({ t: "bye" }))).toEqual({ t: "bye" });
    expect(parseClientMessage(JSON.stringify({ t: "connect", to: OTHER }))).toEqual({ t: "connect", to: OTHER });
    expect(parseClientMessage(JSON.stringify({ t: "push", subscription: null }))).toEqual({
      t: "push",
      subscription: null,
    });
    const subscription = { endpoint: "https://push.example/x", keys: { p256dh: "abc", auth: "def" } };
    expect(parseClientMessage(JSON.stringify({ t: "push", subscription }))).toEqual({
      t: "push",
      subscription: { ...subscription, expirationTime: null },
    });
    expect(
      parseClientMessage(JSON.stringify({ t: "push", subscription: { ...subscription, endpoint: "http://x" } })),
    ).toBeNull();
    expect(parseClientMessage(JSON.stringify({ t: "alert", kind: "cry" }))).toEqual({ t: "alert", kind: "cry" });
    expect(parseClientMessage(JSON.stringify({ t: "alert", kind: "boom" }))).toBeNull();
  });
});

describe("parseServerMessage", () => {
  it("parses peers and code messages", () => {
    const peers = { t: "peers", list: [{ id: ID, role: "baby", name: "Baby", busy: false, away: true, extra: 1 }] };
    expect(parseServerMessage(JSON.stringify(peers))).toEqual({
      t: "peers",
      list: [{ id: ID, role: "baby", name: "Baby", busy: false, away: true }],
    });
    const code = { t: "code", code: "0427", with: ID, role: "parent", expiresAt: 1000 };
    expect(parseServerMessage(JSON.stringify(code))).toEqual(code);
  });

  it("keeps session results apart and accepts only the away decline reason", () => {
    for (const t of ["accepted", "expired", "cancelled", "declined"]) {
      expect(parseServerMessage(JSON.stringify({ t, with: ID }))).toEqual({ t, with: ID });
    }
    const away = { t: "declined", with: ID, reason: "away" };
    expect(parseServerMessage(JSON.stringify(away))).toEqual(away);
    expect(parseServerMessage(JSON.stringify({ ...away, reason: "nope" }))).toBeNull();
  });

  it("rejects malformed codes, unknown errors and unknown types", () => {
    expect(parseServerMessage(JSON.stringify({ t: "code", code: "12", with: ID, role: "parent", expiresAt: 1 }))).toBeNull();
    expect(parseServerMessage(JSON.stringify({ t: "error", code: "nope" }))).toBeNull();
    expect(parseServerMessage(JSON.stringify({ t: "error", code: "baby_full" }))).toEqual({
      t: "error",
      code: "baby_full",
    });
    expect(parseServerMessage(JSON.stringify({ t: "hello" }))).toBeNull();
    expect(parseServerMessage("{")).toBeNull();
  });
});

describe("hello resume", () => {
  const A = "00000000-0000-4000-8000-0000000000a1";
  const B = "00000000-0000-4000-8000-0000000000B2";
  const hello = (resume: unknown): string =>
    JSON.stringify({ t: "hello", id: A, role: "parent", name: "Phone", lang: "en", visible: true, resume });

  it("accepts up to three ids and lowercases them", () => {
    expect(parseClientMessage(hello([B]))).toMatchObject({ resume: [B.toLowerCase()] });
    expect(parseClientMessage(hello([]))).toMatchObject({ resume: [] });
  });

  it("rejects more than three ids, bad ids and non arrays", () => {
    expect(parseClientMessage(hello([A, A, A, A]))).toBeNull();
    expect(parseClientMessage(hello(["nope"]))).toBeNull();
    expect(parseClientMessage(hello("x"))).toBeNull();
  });

  it("keeps hello without resume unchanged and accepts a screen_off fault alert", () => {
    expect(parseClientMessage(JSON.stringify({ t: "hello", id: A, role: "baby", name: "P", lang: "ar", visible: false }))).not.toHaveProperty("resume");
    expect(parseClientMessage('{"t":"alert","kind":"fault","fault":"screen_off"}')).toEqual({ t: "alert", kind: "fault", fault: "screen_off" });
  });
});
