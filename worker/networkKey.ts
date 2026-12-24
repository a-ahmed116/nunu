const IPV4_PATTERN = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/;
const HEXTET_PATTERN = /^[0-9a-f]{1,4}$/;
const encoder = new TextEncoder();

const parseIpv4 = (value: string): number[] | null => {
  const match = IPV4_PATTERN.exec(value);
  if (!match) return null;
  const octets = match.slice(1).map(Number);
  return octets.every((octet) => octet <= 255) ? octets : null;
};

const parseHextets = (part: string): number[] | null => {
  if (part === "") return [];
  const groups = part.split(":");
  const tail = groups[groups.length - 1] ?? "";
  const ipv4 = tail.includes(".") ? parseIpv4(tail) : null;
  if (tail.includes(".") && !ipv4) return null;
  const hexGroups = ipv4 ? groups.slice(0, -1) : groups;
  if (!hexGroups.every((group) => HEXTET_PATTERN.test(group))) return null;
  const values = hexGroups.map((group) => parseInt(group, 16));
  if (ipv4) {
    const [a = 0, b = 0, c = 0, d = 0] = ipv4;
    values.push(a * 256 + b, c * 256 + d);
  }
  return values;
};

const expandIpv6 = (address: string): number[] | null => {
  const halves = address.split("::");
  if (halves.length > 2) return null;
  const head = parseHextets(halves[0] ?? "");
  if (!head) return null;
  if (halves.length === 1) return head.length === 8 ? head : null;
  const tail = parseHextets(halves[1] ?? "");
  if (!tail) return null;
  const missing = 8 - head.length - tail.length;
  if (missing < 1) return null;
  return [...head, ...Array<number>(missing).fill(0), ...tail];
};

const isIpv4Mapped = (hextets: number[]): boolean =>
  hextets.slice(0, 5).every((value) => value === 0) && hextets[5] === 0xffff;

const hextetsToIpv4 = (high: number, low: number): string =>
  [high >> 8, high & 255, low >> 8, low & 255].join(".");

export const networkKey = (rawAddress: string | null | undefined): string | null => {
  if (!rawAddress) return null;
  const address = rawAddress.trim().replace(/^\[|\]$/g, "").split("%")[0]?.toLowerCase() ?? "";
  const ipv4 = parseIpv4(address);
  if (ipv4) return ipv4.join(".");
  if (!address.includes(":")) return null;
  const hextets = expandIpv6(address);
  if (!hextets) return null;
  if (isIpv4Mapped(hextets)) return hextetsToIpv4(hextets[6] ?? 0, hextets[7] ?? 0);
  return hextets
    .slice(0, 4)
    .map((value) => value.toString(16).padStart(4, "0"))
    .join(":");
};

export const toHex = (bytes: ArrayBuffer | Uint8Array): string =>
  Array.from(bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes), (byte) =>
    byte.toString(16).padStart(2, "0"),
  ).join("");

export const importHmacKey = (secret: string, usages: Array<"sign" | "verify">): Promise<CryptoKey> =>
  crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, usages);

export const hmacBytes = async (secret: string, message: string): Promise<ArrayBuffer> =>
  crypto.subtle.sign("HMAC", await importHmacKey(secret, ["sign"]), encoder.encode(message));

export const hmacHex = async (secret: string, message: string): Promise<string> =>
  toHex(await hmacBytes(secret, message));
