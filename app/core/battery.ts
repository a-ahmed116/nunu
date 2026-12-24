import type { ChargingState } from "../../shared/peerProtocol";

interface BatteryManagerLike extends EventTarget {
  charging: boolean;
}

interface BatteryNavigator {
  getBattery?: () => Promise<BatteryManagerLike>;
}

export const watchCharging = (listener: (state: ChargingState) => void): (() => void) => {
  const getBattery = (navigator as Navigator & BatteryNavigator).getBattery;
  if (typeof getBattery !== "function") {
    listener("unknown");
    return () => undefined;
  }
  let stopped = false;
  let detach: () => void = () => undefined;
  getBattery.call(navigator).then(
    (battery) => {
      if (stopped) return;
      const report = (): void => listener(battery.charging ? "charging" : "not_charging");
      battery.addEventListener("chargingchange", report);
      detach = () => battery.removeEventListener("chargingchange", report);
      report();
    },
    () => {
      if (!stopped) listener("unknown");
    },
  );
  return () => {
    stopped = true;
    detach();
  };
};
