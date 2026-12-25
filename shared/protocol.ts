export type Role = "baby" | "parent";
export type Lang = "ar" | "en";
export type RoomKind = "net" | "qr";
export type DeclineReason = "away";
export type AlertKind = "cry" | "move" | "wake" | "fault";
export type ErrorCode =
  | "rate_limited"
  | "room_full"
  | "too_large"
  | "baby_full"
  | "pending_code"
  | "unknown_peer"
  | "bad_message";

export const MAX_NAME_LENGTH = 40;
export const MAX_SDP_LENGTH = 60 * 1024;
export const MAX_MESSAGE_BYTES = 64 * 1024;
export const MAX_PEERS_LISTED = 10;
export const CODE_TTL_MS = 60_000;
export const RESUME_GRACE_MS = 30_000;
export const MAX_RESUME_CLAIMS = 3;

export interface PushSubscriptionJson {
  endpoint: string;
  expirationTime: number | null;
  keys: { p256dh: string; auth: string };
}

export type ClientMessage =
  | { t: "hello"; id: string; role: Role; name: string; lang: Lang; visible: boolean; resume?: string[] }
  | { t: "connect"; to: string }
  | { t: "accept"; from: string }
  | { t: "decline"; from: string }
  | { t: "cancel"; to: string }
  | { t: "offer"; to: string; sdp: string; restart?: boolean }
  | { t: "answer"; to: string; sdp: string }
  | { t: "visibility"; visible: boolean }
  | { t: "push"; subscription: PushSubscriptionJson | null }
  | { t: "alert"; kind: AlertKind; fault?: string }
  | { t: "end"; with: string }
  | { t: "bye" };

export interface PeerListItem {
  id: string;
  role: Role;
  name: string;
  busy: boolean;
  away: boolean;
}

export type ServerMessage =
  | { t: "welcome"; id: string; room: RoomKind }
  | { t: "peers"; list: PeerListItem[] }
  | { t: "code"; code: string; with: string; role: Role; expiresAt: number }
  | { t: "accepted"; with: string }
  | { t: "declined"; with: string; reason?: DeclineReason }
  | { t: "expired"; with: string }
  | { t: "cancelled"; with: string }
  | { t: "offer"; from: string; sdp: string; restart?: boolean }
  | { t: "answer"; from: string; sdp: string }
  | { t: "peer-left"; id: string; clean: boolean }
  | { t: "alert"; from: string; kind: AlertKind; fault?: string; at: number }
  | { t: "error"; code: ErrorCode };

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const CODE_PATTERN = /^\d{4}$/;
const FAULT_PATTERN = /^[a-z_-]{1,32}$/;

const ERROR_CODES: readonly ErrorCode[] = [
  "rate_limited",
  "room_full",
  "too_large",
  "baby_full",
  "pending_code",
  "unknown_peer",
  "bad_message",
];

type Fields = Record<string, unknown>;

const isFields = (value: unknown): value is Fields =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const isUuid = (value: unknown): value is string => typeof value === "string" && UUID_PATTERN.test(value);
const isRole = (value: unknown): value is Role => value === "baby" || value === "parent";
const isLang = (value: unknown): value is Lang => value === "ar" || value === "en";
const isBoolean = (value: unknown): value is boolean => typeof value === "boolean";
const isRoomKind = (value: unknown): value is RoomKind => value === "net" || value === "qr";
const isAlertKind = (value: unknown): value is AlertKind =>
  value === "cry" || value === "move" || value === "wake" || value === "fault";
const isErrorCode = (value: unknown): value is ErrorCode =>
  typeof value === "string" && (ERROR_CODES as readonly string[]).includes(value);

const isName = (value: unknown): value is string =>
  typeof value === "string" && value.trim().length > 0 && value.length <= MAX_NAME_LENGTH;

const isSdp = (value: unknown): value is string =>
  typeof value === "string" && value.length > 0 && value.length <= MAX_SDP_LENGTH;

const isOptionalBoolean = (value: unknown): value is boolean | undefined =>
  value === undefined || typeof value === "boolean";

const isOptionalFault = (value: unknown): value is string | undefined =>
  value === undefined || (typeof value === "string" && FAULT_PATTERN.test(value));

const parseResume = (value: unknown): string[] | null => {
  if (!Array.isArray(value) || value.length > MAX_RESUME_CLAIMS) return null;
  const ids: string[] = [];
  for (const item of value) {
    if (!isUuid(item)) return null;
    const id = item.toLowerCase();
    if (!ids.includes(id)) ids.push(id);
  }
  return ids;
};

const isTimestamp = (value: unknown): value is number =>
  typeof value === "number" && Number.isFinite(value) && value >= 0;

const parseSubscription = (value: unknown): PushSubscriptionJson | null => {
  if (!isFields(value) || !isFields(value.keys)) return null;
  const { endpoint, expirationTime, keys } = value;
  const { p256dh, auth } = keys;
  if (typeof endpoint !== "string" || endpoint.length > 2048 || !endpoint.startsWith("https://")) return null;
  if (expirationTime !== undefined && expirationTime !== null && !isTimestamp(expirationTime)) return null;
  if (typeof p256dh !== "string" || p256dh.length === 0 || p256dh.length > 256) return null;
  if (typeof auth !== "string" || auth.length === 0 || auth.length > 128) return null;
  return { endpoint, expirationTime: expirationTime ?? null, keys: { p256dh, auth } };
};

const parseJson = (raw: string): Fields | null => {
  try {
    const value: unknown = JSON.parse(raw);
    return isFields(value) ? value : null;
  } catch {
    return null;
  }
};

const withRestart = <T extends object>(base: T, restart: boolean | undefined): T & { restart?: boolean } =>
  restart === undefined ? base : { ...base, restart };

export const parseClientMessage = (raw: string): ClientMessage | null => {
  const m = parseJson(raw);
  if (!m) return null;
  switch (m.t) {
    case "hello": {
      if (!isUuid(m.id) || !isRole(m.role) || !isName(m.name) || !isLang(m.lang) || !isBoolean(m.visible)) return null;
      const base = { t: "hello" as const, id: m.id.toLowerCase(), role: m.role, name: m.name, lang: m.lang, visible: m.visible };
      if (m.resume === undefined) return base;
      const resume = parseResume(m.resume);
      return resume ? { ...base, resume } : null;
    }
    case "connect":
      return isUuid(m.to) ? { t: "connect", to: m.to.toLowerCase() } : null;
    case "accept":
      return isUuid(m.from) ? { t: "accept", from: m.from.toLowerCase() } : null;
    case "decline":
      return isUuid(m.from) ? { t: "decline", from: m.from.toLowerCase() } : null;
    case "cancel":
      return isUuid(m.to) ? { t: "cancel", to: m.to.toLowerCase() } : null;
    case "offer":
      return isUuid(m.to) && isSdp(m.sdp) && isOptionalBoolean(m.restart)
        ? withRestart({ t: "offer" as const, to: m.to.toLowerCase(), sdp: m.sdp }, m.restart)
        : null;
    case "answer":
      return isUuid(m.to) && isSdp(m.sdp) ? { t: "answer", to: m.to.toLowerCase(), sdp: m.sdp } : null;
    case "visibility":
      return isBoolean(m.visible) ? { t: "visibility", visible: m.visible } : null;
    case "push": {
      if (m.subscription === null) return { t: "push", subscription: null };
      const subscription = parseSubscription(m.subscription);
      return subscription ? { t: "push", subscription } : null;
    }
    case "alert":
      if (!isAlertKind(m.kind) || !isOptionalFault(m.fault)) return null;
      return m.fault === undefined ? { t: "alert", kind: m.kind } : { t: "alert", kind: m.kind, fault: m.fault };
    case "end":
      return isUuid(m.with) ? { t: "end", with: m.with.toLowerCase() } : null;
    case "bye":
      return { t: "bye" };
    default:
      return null;
  }
};

const parsePeerList = (value: unknown): PeerListItem[] | null => {
  if (!Array.isArray(value) || value.length > MAX_PEERS_LISTED) return null;
  const list: PeerListItem[] = [];
  for (const item of value) {
    if (!isFields(item) || !isUuid(item.id) || !isRole(item.role) || !isName(item.name) || !isBoolean(item.busy) || !isBoolean(item.away)) {
      return null;
    }
    list.push({ id: item.id, role: item.role, name: item.name, busy: item.busy, away: item.away });
  }
  return list;
};

export const parseServerMessage = (raw: string): ServerMessage | null => {
  const m = parseJson(raw);
  if (!m) return null;
  switch (m.t) {
    case "welcome":
      return isUuid(m.id) && isRoomKind(m.room) ? { t: "welcome", id: m.id, room: m.room } : null;
    case "peers": {
      const list = parsePeerList(m.list);
      return list ? { t: "peers", list } : null;
    }
    case "code":
      return typeof m.code === "string" &&
        CODE_PATTERN.test(m.code) &&
        isUuid(m.with) &&
        isRole(m.role) &&
        isTimestamp(m.expiresAt)
        ? { t: "code", code: m.code, with: m.with, role: m.role, expiresAt: m.expiresAt }
        : null;
    case "declined":
      if (!isUuid(m.with)) return null;
      if (m.reason === undefined) return { t: "declined", with: m.with };
      return m.reason === "away" ? { t: "declined", with: m.with, reason: m.reason } : null;
    case "accepted":
    case "expired":
    case "cancelled":
      return isUuid(m.with) ? { t: m.t, with: m.with } : null;
    case "offer":
      return isUuid(m.from) && isSdp(m.sdp) && isOptionalBoolean(m.restart)
        ? withRestart({ t: "offer" as const, from: m.from, sdp: m.sdp }, m.restart)
        : null;
    case "answer":
      return isUuid(m.from) && isSdp(m.sdp) ? { t: "answer", from: m.from, sdp: m.sdp } : null;
    case "peer-left":
      return isUuid(m.id) && isBoolean(m.clean) ? { t: "peer-left", id: m.id, clean: m.clean } : null;
    case "alert": {
      if (!isUuid(m.from) || !isAlertKind(m.kind) || !isOptionalFault(m.fault) || !isTimestamp(m.at)) return null;
      return m.fault === undefined
        ? { t: "alert", from: m.from, kind: m.kind, at: m.at }
        : { t: "alert", from: m.from, kind: m.kind, fault: m.fault, at: m.at };
    }
    case "error":
      return isErrorCode(m.code) ? { t: "error", code: m.code } : null;
    default:
      return null;
  }
};
