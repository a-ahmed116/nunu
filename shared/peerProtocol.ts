import type { Lang } from "./protocol";
import { FAULT_KINDS, isFaultKind, sortFaults, type FaultKind } from "./faults";

export type ChargingState = "charging" | "not_charging" | "unknown";
export type WakeStatus = "held" | "refused" | "unsupported";
export type Sensitivity = "low" | "medium" | "high";

export const STATUS_INTERVAL_MS = 2000;
export const MAX_PEER_MESSAGE_LENGTH = 2048;

export interface StatusMessage {
  t: "status";
  charging: ChargingState;
  wake: WakeStatus;
  camera: boolean;
  mic: boolean;
  faults: FaultKind[];
}

export interface FaultMessage {
  t: "fault";
  kind: FaultKind;
}

export interface SettingsMessage {
  t: "settings";
  cry: Sensitivity;
  move: Sensitivity;
  lang: Lang;
}

export interface LightMessage {
  t: "light";
  level: number;
}

export interface TorchMessage {
  t: "torch";
  on: boolean;
}

export type PeerMessage = StatusMessage | FaultMessage | SettingsMessage | LightMessage | TorchMessage;

type Fields = Record<string, unknown>;

const isFields = (value: unknown): value is Fields =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const isCharging = (value: unknown): value is ChargingState =>
  value === "charging" || value === "not_charging" || value === "unknown";

const isWake = (value: unknown): value is WakeStatus =>
  value === "held" || value === "refused" || value === "unsupported";

const isSensitivity = (value: unknown): value is Sensitivity =>
  value === "low" || value === "medium" || value === "high";

const isLang = (value: unknown): value is Lang => value === "ar" || value === "en";

const parseFaults = (value: unknown): FaultKind[] | null => {
  if (!Array.isArray(value) || value.length > FAULT_KINDS.length || !value.every(isFaultKind)) return null;
  return sortFaults(value);
};

export const parsePeerMessage = (raw: unknown): PeerMessage | null => {
  if (typeof raw !== "string" || raw.length > MAX_PEER_MESSAGE_LENGTH) return null;
  let value: unknown;
  try {
    value = JSON.parse(raw);
  } catch {
    return null;
  }
  if (!isFields(value)) return null;
  switch (value.t) {
    case "status": {
      const faults = parseFaults(value.faults);
      return faults &&
        isCharging(value.charging) &&
        isWake(value.wake) &&
        typeof value.camera === "boolean" &&
        typeof value.mic === "boolean"
        ? { t: "status", charging: value.charging, wake: value.wake, camera: value.camera, mic: value.mic, faults }
        : null;
    }
    case "fault":
      return isFaultKind(value.kind) ? { t: "fault", kind: value.kind } : null;
    case "settings":
      return isSensitivity(value.cry) && isSensitivity(value.move) && isLang(value.lang)
        ? { t: "settings", cry: value.cry, move: value.move, lang: value.lang }
        : null;
    case "light":
      return typeof value.level === "number" && Number.isFinite(value.level) && value.level >= 0 && value.level <= 1
        ? { t: "light", level: value.level }
        : null;
    case "torch":
      return typeof value.on === "boolean" ? { t: "torch", on: value.on } : null;
    default:
      return null;
  }
};
