import type { ChargingState } from "../../shared/peerProtocol";

export const BATTERY_THRESHOLDS = [20, 10, 5] as const;
export const BATTERY_REARM_MARGIN = 5;

export type BatteryThreshold = (typeof BATTERY_THRESHOLDS)[number];

export interface BatteryAlertResult {
  fired: readonly BatteryThreshold[];
  alert: BatteryThreshold | null;
}

export const evaluateBatteryAlert = (
  fired: readonly BatteryThreshold[],
  level: number | null,
  charging: ChargingState,
): BatteryAlertResult => {
  if (charging === "charging") return { fired: [], alert: null };
  if (level === null) return { fired, alert: null };
  const percent = Math.round(level * 100);
  const armed = fired.filter((threshold) => percent < threshold + BATTERY_REARM_MARGIN);
  const crossed = BATTERY_THRESHOLDS.filter((threshold) => percent <= threshold && !armed.includes(threshold));
  return { fired: [...armed, ...crossed], alert: crossed.at(-1) ?? null };
};
