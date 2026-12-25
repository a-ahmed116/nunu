import type { Lang } from "./protocol";
import { isFaultKind, sortFaults, type FaultKind } from "./faults";

export type WakeStatus = "held" | "refused" | "unsupported";
export type Sensitivity = "low" | "medium" | "high";
export type TorchState = "unsupported" | "off" | "on";
export type ChargingState = "charging" | "not_charging" | "unknown";

export const STATUS_INTERVAL_MS = 2000;
export const MAX_PEER_MESSAGE_LENGTH = 2048;

export interface StatusMessage {
  t: "status";
  battery: number | null;
  charging: ChargingState;
  wake: WakeStatus;
  camera: boolean;
  mic: boolean;
  faults: FaultKind[];
  light: number;
  torch: TorchState;
  exposure: boolean;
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

export const toChargingState = (charging: boolean | null): ChargingState => {
  if (charging === null) return "unknown";
  return charging ? "charging" : "not_charging";
};

const parseCharging = (value: unknown): ChargingState | null => {
  if (value === undefined || value === null) return "unknown";
  if (typeof value === "boolean") return toChargingState(value);
  return value === "charging" || value === "not_charging" || value === "unknown" ? value : null;
};

const isWake = (value: unknown): value is WakeStatus =>
  value === "held" || value === "refused" || value === "unsupported";

const isSensitivity = (value: unknown): value is Sensitivity =>
  value === "low" || value === "medium" || value === "high";

const isLang = (value: unknown): value is Lang => value === "ar" || value === "en";

const isLevel = (value: unknown): value is number =>
  typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 1;

const isTorch = (value: unknown): value is TorchState => value === "unsupported" || value === "off" || value === "on";

const parseFaults = (value: unknown): FaultKind[] | null => {
  if (!Array.isArray(value) || !value.every((kind) => typeof kind === "string")) return null;
  return sortFaults(value.filter(isFaultKind));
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
      const { battery = null, light = 0, torch = "unsupported", exposure = false } = value;
      const charging = parseCharging(value.charging);
      return faults &&
        (battery === null || isLevel(battery)) &&
        charging &&
        isLevel(light) &&
        isTorch(torch) &&
        typeof exposure === "boolean" &&
        isWake(value.wake) &&
        typeof value.camera === "boolean" &&
        typeof value.mic === "boolean"
        ? { t: "status", battery, charging, wake: value.wake, camera: value.camera, mic: value.mic, faults, light, torch, exposure }
        : null;
    }
    case "fault":
      return isFaultKind(value.kind) ? { t: "fault", kind: value.kind } : null;
    case "settings":
      return isSensitivity(value.cry) && isSensitivity(value.move) && isLang(value.lang)
        ? { t: "settings", cry: value.cry, move: value.move, lang: value.lang }
        : null;
    case "light":
      return isLevel(value.level)
        ? { t: "light", level: value.level }
        : null;
    case "torch":
      return typeof value.on === "boolean" ? { t: "torch", on: value.on } : null;
    default:
      return null;
  }
};
