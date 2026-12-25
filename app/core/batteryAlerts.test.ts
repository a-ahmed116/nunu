import type { ChargingState } from "../../shared/peerProtocol";
import { evaluateBatteryAlert, type BatteryThreshold } from "./batteryAlerts";

const run = (readings: Array<[number | null, ChargingState]>): Array<BatteryThreshold | null> => {
  let fired: readonly BatteryThreshold[] = [];
  return readings.map(([level, charging]) => {
    const result = evaluateBatteryAlert(fired, level, charging);
    fired = result.fired;
    return result.alert;
  });
};

describe("evaluateBatteryAlert", () => {
  it("alerts once when the level drops to 20", () => {
    expect(run([[0.21, "not_charging"], [0.2, "not_charging"], [0.19, "not_charging"], [0.2, "not_charging"]])).toEqual([null, 20, null, null]);
  });

  it("alerts only for 20 when the first reading is 15", () => {
    expect(run([[0.15, "not_charging"], [0.14, "not_charging"]])).toEqual([20, null]);
  });

  it("alerts for 10 and then 5 after 20", () => {
    expect(run([[0.2, "not_charging"], [0.09, "not_charging"], [0.05, "not_charging"], [0.04, "not_charging"]])).toEqual([20, 10, 5, null]);
  });

  it("names the lowest threshold when several are crossed at once", () => {
    expect(run([[0.04, "not_charging"], [0.03, "not_charging"]])).toEqual([5, null]);
  });

  it("re-arms a threshold only once the level is 5 points above it", () => {
    expect(run([[0.2, "not_charging"], [0.24, "not_charging"], [0.2, "not_charging"], [0.25, "not_charging"], [0.2, "not_charging"]])).toEqual([20, null, null, null, 20]);
  });

  it("stays quiet while charging and alerts again after unplugging", () => {
    expect(run([[0.2, "not_charging"], [0.15, "charging"], [0.15, "not_charging"]])).toEqual([20, null, 20]);
  });

  it("alerts when the charging state is unknown and ignores an unknown level", () => {
    expect(run([[null, "unknown"], [0.1, "unknown"]])).toEqual([null, 10]);
  });
});
