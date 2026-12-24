import { hmacBytes, importHmacKey } from "./networkKey";

export const QR_TOKEN_TTL_SECONDS = 60;
export const QR_ID_LENGTH = 22;

const QR_ID_PATTERN = /^[A-Za-z0-9_-]{22}$/;
const SIGNATURE_PATTERN = /^[A-Za-z0-9_-]{43}$/;
const EXPIRY_PATTERN = /^\d{1,12}$/;
const encoder = new TextEncoder();

export const toBase64Url = (bytes: Uint8Array): string => {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

const fromBase64Url = (value: string): Uint8Array | null => {
  try {
    const padded = value.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(value.length / 4) * 4, "=");
    return Uint8Array.from(atob(padded), (char) => char.charCodeAt(0));
  } catch {
    return null;
  }
};

export const isQrId = (value: unknown): value is string => typeof value === "string" && QR_ID_PATTERN.test(value);

export const newQrId = (): string => toBase64Url(crypto.getRandomValues(new Uint8Array(16)));

export interface QrToken {
  token: string;
  expiresAt: number;
}

export const createQrToken = async (secret: string, id: string, nowMs: number): Promise<QrToken> => {
  const expirySeconds = Math.floor(nowMs / 1000) + QR_TOKEN_TTL_SECONDS;
  const signature = toBase64Url(new Uint8Array(await hmacBytes(secret, `${id}.${expirySeconds}`)));
  return { token: `${id}.${expirySeconds}.${signature}`, expiresAt: expirySeconds * 1000 };
};

export const verifyQrToken = async (secret: string, token: string, nowMs: number): Promise<string | null> => {
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const [id, expiry, signature] = parts;
  if (!id || !expiry || !signature) return null;
  if (!isQrId(id) || !EXPIRY_PATTERN.test(expiry) || !SIGNATURE_PATTERN.test(signature)) return null;
  const signatureBytes = fromBase64Url(signature);
  if (!signatureBytes) return null;
  const valid = await crypto.subtle.verify(
    "HMAC",
    await importHmacKey(secret, ["verify"]),
    signatureBytes,
    encoder.encode(`${id}.${expiry}`),
  );
  if (!valid) return null;
  return Number(expiry) * 1000 > nowMs ? id : null;
};
