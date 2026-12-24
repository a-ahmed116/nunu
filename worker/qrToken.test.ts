import { createQrToken, isQrId, newQrId, verifyQrToken } from "./qrToken";

const SECRET = "test-secret";
const NOW = 1_700_000_000_000;

describe("qrToken", () => {
  it("creates a 60 second token that verifies to its id", async () => {
    const id = newQrId();
    expect(isQrId(id)).toBe(true);
    const { token, expiresAt } = await createQrToken(SECRET, id, NOW);
    expect(expiresAt).toBe(Math.floor(NOW / 1000) * 1000 + 60_000);
    expect(await verifyQrToken(SECRET, token, NOW + 30_000)).toBe(id);
  });

  it("rejects an expired token", async () => {
    const { token } = await createQrToken(SECRET, newQrId(), NOW);
    expect(await verifyQrToken(SECRET, token, NOW + 61_000)).toBeNull();
  });

  it("rejects a tampered id, expiry, signature or other secret", async () => {
    const id = newQrId();
    const { token } = await createQrToken(SECRET, id, NOW);
    const [, expiry, signature] = token.split(".");
    const otherId = newQrId();
    expect(await verifyQrToken(SECRET, `${otherId}.${expiry}.${signature}`, NOW)).toBeNull();
    expect(await verifyQrToken(SECRET, `${id}.${Number(expiry) + 600}.${signature}`, NOW)).toBeNull();
    const flipped = signature?.startsWith("A") ? `B${signature.slice(1)}` : `A${signature?.slice(1)}`;
    expect(await verifyQrToken(SECRET, `${id}.${expiry}.${flipped}`, NOW)).toBeNull();
    expect(await verifyQrToken("other-secret", token, NOW)).toBeNull();
  });

  it("rejects malformed tokens", async () => {
    expect(await verifyQrToken(SECRET, "", NOW)).toBeNull();
    expect(await verifyQrToken(SECRET, "a.b", NOW)).toBeNull();
    expect(await verifyQrToken(SECRET, "a.b.c.d", NOW)).toBeNull();
    expect(await verifyQrToken(SECRET, `${newQrId()}.abc.${"A".repeat(43)}`, NOW)).toBeNull();
  });
});
