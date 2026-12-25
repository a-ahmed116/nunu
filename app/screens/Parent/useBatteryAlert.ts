import { useEffect, useState } from "react";
import type { StatusMessage } from "../../../shared/peerProtocol";
import { playBatteryChime } from "../../core/audio";
import { evaluateBatteryAlert, type BatteryThreshold } from "../../core/batteryAlerts";

export const BATTERY_ALERT_MS = 15_000;

interface Tracker {
  seen: StatusMessage | undefined;
  fired: readonly BatteryThreshold[];
  shown: { threshold: BatteryThreshold; serial: number } | null;
  serial: number;
}

export const useBatteryAlert = (status: StatusMessage | undefined): BatteryThreshold | null => {
  const [tracker, setTracker] = useState<Tracker>({ seen: undefined, fired: [], shown: null, serial: 0 });

  if (status && status !== tracker.seen) {
    const { fired, alert } = evaluateBatteryAlert(tracker.fired, status.battery, status.charging);
    const serial = alert === null ? tracker.serial : tracker.serial + 1;
    const kept = status.charging === "charging" ? null : tracker.shown;
    setTracker({ seen: status, fired, serial, shown: alert === null ? kept : { threshold: alert, serial } });
  }

  const shownSerial = tracker.shown?.serial ?? null;

  useEffect(() => {
    if (shownSerial === null) return;
    playBatteryChime();
    const timer = window.setTimeout(() => setTracker((current) => ({ ...current, shown: null })), BATTERY_ALERT_MS);
    return () => window.clearTimeout(timer);
  }, [shownSerial]);

  return tracker.shown?.threshold ?? null;
};
