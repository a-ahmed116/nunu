import { watchCharging } from "./battery";

const makeBattery = (charging: boolean) => {
  const target = new EventTarget() as EventTarget & { charging: boolean };
  target.charging = charging;
  return target;
};

describe("watchCharging", () => {
  afterEach(() => {
    Reflect.deleteProperty(navigator, "getBattery");
  });

  it("reports unknown when the Battery API is missing", () => {
    const states: string[] = [];
    watchCharging((state) => states.push(state));
    expect(states).toEqual(["unknown"]);
  });

  it("reports the current state and follows changes", async () => {
    const battery = makeBattery(true);
    Object.defineProperty(navigator, "getBattery", { configurable: true, value: async () => battery });
    const states: string[] = [];
    const stop = watchCharging((state) => states.push(state));
    await Promise.resolve();
    await Promise.resolve();
    expect(states).toEqual(["charging"]);
    battery.charging = false;
    battery.dispatchEvent(new Event("chargingchange"));
    expect(states).toEqual(["charging", "not_charging"]);
    stop();
    battery.dispatchEvent(new Event("chargingchange"));
    expect(states).toHaveLength(2);
  });

  it("reports unknown when getBattery rejects", async () => {
    Object.defineProperty(navigator, "getBattery", {
      configurable: true,
      value: async () => {
        throw new Error("blocked");
      },
    });
    const states: string[] = [];
    watchCharging((state) => states.push(state));
    await Promise.resolve();
    await Promise.resolve();
    expect(states).toEqual(["unknown"]);
  });
});
