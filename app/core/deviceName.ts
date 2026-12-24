import type { Role } from "../../shared/protocol";
import { t } from "./i18n";

export type DeviceKind = "iphone" | "android" | "other";

export const detectDevice = (userAgent: string): DeviceKind => {
  if (/iPhone|iPad|iPod/i.test(userAgent)) return "iphone";
  if (/Android/i.test(userAgent)) return "android";
  return "other";
};

export const currentDevice = (): DeviceKind => detectDevice(navigator.userAgent);

export const deviceName = (role: Role, userAgent: string = navigator.userAgent): string => {
  const label = t(`names.${role}`);
  const device = detectDevice(userAgent);
  return device === "other" ? label : `${label} (${t(`names.${device}`)})`;
};
