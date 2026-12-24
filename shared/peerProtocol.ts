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
}

export interface SettingsMessage {
  t: "settings";
  cry: Sensitivity;
  move: Sensitivity;
}

export interface LightMessage {
  t: "light";
  level: number;
}

export interface TorchMessage {
  t: "torch";
  on: boolean;
}

export type PeerMessage = StatusMessage | SettingsMessage | LightMessage | TorchMessage;

type Fields = Record<string, unknown>;

const isFields = (value: unknown): value is Fields =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const isCharging = (value: unknown): value is ChargingState =>
  value === "charging" || value === "not_charging" || value === "unknown";

const isWake = (value: unknown): value is WakeStatus =>
  value === "held" || value === "refused" || value === "unsupported";

const isSensitivity = (value: unknown): value is Sensitivity =>
  value === "low" || value === "medium" || value === "high";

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
    case "status":
      return isCharging(value.charging) &&
        isWake(value.wake) &&
        typeof value.camera === "boolean" &&
        typeof value.mic === "boolean"
        ? { t: "status", charging: value.charging, wake: value.wake, camera: value.camera, mic: value.mic }
        : null;
    case "settings":
      return isSensitivity(value.cry) && isSensitivity(value.move)
        ? { t: "settings", cry: value.cry, move: value.move }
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
