import { evaluateBatteryAlert, type BatteryThreshold } from "./batteryAlerts";

const run = (readings: Array<[number | null, boolean | null]>): Array<BatteryThreshold | null> => {
  let fired: readonly BatteryThreshold[] = [];
  return readings.map(([level, charging]) => {
    const result = evaluateBatteryAlert(fired, level, charging);
    fired = result.fired;
    return result.alert;
  });
};

describe("evaluateBatteryAlert", () => {
  it("alerts once when the level drops to 20", () => {
    expect(run([[0.21, false], [0.2, false], [0.19, false], [0.2, false]])).toEqual([null, 20, null, null]);
  });

  it("alerts only for 20 when the first reading is 15", () => {
    expect(run([[0.15, false], [0.14, false]])).toEqual([20, null]);
  });

  it("alerts for 10 and then 5 after 20", () => {
    expect(run([[0.2, false], [0.09, false], [0.05, false], [0.04, false]])).toEqual([20, 10, 5, null]);
  });

  it("names the lowest threshold when several are crossed at once", () => {
    expect(run([[0.04, false], [0.03, false]])).toEqual([5, null]);
  });

  it("re-arms a threshold only once the level is 5 points above it", () => {
    expect(run([[0.2, false], [0.24, false], [0.2, false], [0.25, false], [0.2, false]])).toEqual([20, null, null, null, 20]);
  });

  it("stays quiet while charging and alerts again after unplugging", () => {
    expect(run([[0.2, false], [0.15, true], [0.15, false]])).toEqual([20, null, 20]);
  });

  it("alerts when the charging state is unknown and ignores an unknown level", () => {
    expect(run([[null, null], [0.1, null]])).toEqual([null, 10]);
  });
});
