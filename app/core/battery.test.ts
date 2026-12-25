import { watchBattery, type BatteryReading } from "./battery";

const makeBattery = (level: number, charging: boolean) => {
  const target = new EventTarget() as EventTarget & { level: number; charging: boolean };
  target.level = level;
  target.charging = charging;
  return target;
};

const settle = async (): Promise<void> => {
  await Promise.resolve();
  await Promise.resolve();
};

describe("watchBattery", () => {
  afterEach(() => {
    Reflect.deleteProperty(navigator, "getBattery");
  });

  it("reports nothing known when the Battery API is missing", () => {
    const readings: BatteryReading[] = [];
    watchBattery((reading) => readings.push(reading));
    expect(readings).toEqual([{ level: null, charging: null }]);
  });

  it("reports the level and charging state and follows both until stopped", async () => {
    const battery = makeBattery(0.8, true);
    Object.defineProperty(navigator, "getBattery", { configurable: true, value: async () => battery });
    const readings: BatteryReading[] = [];
    const stop = watchBattery((reading) => readings.push(reading));
    await settle();
    battery.charging = false;
    battery.dispatchEvent(new Event("chargingchange"));
    battery.level = 0.79;
    battery.dispatchEvent(new Event("levelchange"));
    expect(readings).toEqual([
      { level: 0.8, charging: true },
      { level: 0.8, charging: false },
      { level: 0.79, charging: false },
    ]);
    stop();
    battery.dispatchEvent(new Event("levelchange"));
    expect(readings).toHaveLength(3);
  });

  it("reports nothing known when getBattery rejects", async () => {
    Object.defineProperty(navigator, "getBattery", {
      configurable: true,
      value: async () => {
        throw new Error("blocked");
      },
    });
    const readings: BatteryReading[] = [];
    watchBattery((reading) => readings.push(reading));
    await settle();
    expect(readings).toEqual([{ level: null, charging: null }]);
  });
});
