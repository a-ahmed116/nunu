interface BatteryManagerLike extends EventTarget {
  level: number;
  charging: boolean;
}

interface BatteryNavigator {
  getBattery?: () => Promise<BatteryManagerLike>;
}

export interface BatteryReading {
  level: number | null;
  charging: boolean | null;
}

export const UNKNOWN_BATTERY: BatteryReading = { level: null, charging: null };

const EVENTS = ["levelchange", "chargingchange"] as const;

const readLevel = (level: number): number | null =>
  Number.isFinite(level) && level >= 0 && level <= 1 ? level : null;

export const watchBattery = (listener: (reading: BatteryReading) => void): (() => void) => {
  const getBattery = (navigator as Navigator & BatteryNavigator).getBattery;
  if (typeof getBattery !== "function") {
    listener(UNKNOWN_BATTERY);
    return () => undefined;
  }
  let stopped = false;
  let detach: () => void = () => undefined;
  getBattery.call(navigator).then(
    (battery) => {
      if (stopped) return;
      const report = (): void => listener({ level: readLevel(battery.level), charging: battery.charging });
      EVENTS.forEach((name) => battery.addEventListener(name, report));
      detach = () => EVENTS.forEach((name) => battery.removeEventListener(name, report));
      report();
    },
    () => {
      if (!stopped) listener(UNKNOWN_BATTERY);
    },
  );
  return () => {
    stopped = true;
    detach();
  };
};
