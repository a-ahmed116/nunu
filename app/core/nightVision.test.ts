import { medianBrightness, nightGain } from "./nightVision";

const grey = (...values: number[]): number[] => values.flatMap((value) => [value, value, value, 255]);
const lifted = (x: number, gain: number): number => (x * gain) / (1 + x * (gain - 1));

describe("nightVision", () => {
  it("ignores a small bright lamp when it measures the picture", () => {
    expect(medianBrightness(grey(10, 10, 10, 10, 255))).toBeCloseTo(10 / 255);
    expect(medianBrightness([])).toBe(0);
  });

  it("brings a dim picture up to the target and leaves a bright one alone", () => {
    expect(lifted(0.1, nightGain(0.1))).toBeCloseTo(0.4);
    expect(lifted(0.25, nightGain(0.25))).toBeCloseTo(0.4);
    expect(nightGain(0.4)).toBe(1);
    expect(nightGain(0.8)).toBe(1);
  });

  it("caps the gain in the dark and never clips highlights", () => {
    expect(nightGain(0)).toBe(10);
    expect(nightGain(0.01)).toBe(10);
    expect(lifted(1, 10)).toBe(1);
  });
});
