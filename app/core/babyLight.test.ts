import { createBabyLight, exposureValue, nightLightOpacity, TORCH_AUTO_OFF_MS } from "./babyLight";

const fakeVideoTrack = (capabilities: Record<string, unknown>) => {
  const applyConstraints = vi.fn(async () => undefined);
  return {
    track: { getCapabilities: () => capabilities, applyConstraints } as unknown as MediaStreamTrack,
    applyConstraints,
  };
};

const SUPPORTED = { torch: true, exposureCompensation: { min: -2, max: 2, step: 0.5 } };

describe("babyLight", () => {
  afterEach(() => {
    vi.useRealTimers();
  });

  it("maps the level to exposure and night-light opacity", () => {
    const range = { max: 2, step: 0.5 };
    expect([0.4, 0.55, 0.6, 0.7, 1].map((level) => exposureValue(level, range))).toEqual([0, 1, 1.5, 2, 2]);
    expect(nightLightOpacity(0.7)).toBe(0);
    expect(nightLightOpacity(0.85)).toBeCloseTo(0.45);
    expect(nightLightOpacity(1)).toBeCloseTo(0.9);
  });

  it("applies exposure only when its value changes and resets it on stop", () => {
    const { track, applyConstraints } = fakeVideoTrack(SUPPORTED);
    const light = createBabyLight(track);
    light.setLevel(0.3);
    expect(applyConstraints).not.toHaveBeenCalled();
    light.setLevel(0.7);
    expect(applyConstraints).toHaveBeenLastCalledWith({ advanced: [{ exposureCompensation: 2 }] });
    expect(light.getState()).toEqual({ light: 0.7, torch: "off", exposure: true });
    light.stop();
    expect(applyConstraints).toHaveBeenLastCalledWith({ advanced: [{ exposureCompensation: 0 }] });
    expect(light.getState().light).toBe(0);
  });

  it("turns the torch off by itself after 60 s", () => {
    vi.useFakeTimers();
    const { track, applyConstraints } = fakeVideoTrack(SUPPORTED);
    const light = createBabyLight(track);
    light.setTorch(true);
    expect(applyConstraints).toHaveBeenLastCalledWith({ advanced: [{ torch: true }] });
    vi.advanceTimersByTime(TORCH_AUTO_OFF_MS - 1);
    expect(light.getState().torch).toBe("on");
    vi.advanceTimersByTime(1);
    expect(applyConstraints).toHaveBeenLastCalledWith({ advanced: [{ torch: false }] });
    expect(light.getState().torch).toBe("off");
  });

  it("does nothing on a track without torch or exposure", () => {
    const { track, applyConstraints } = fakeVideoTrack({});
    const light = createBabyLight(track);
    light.setLevel(1);
    light.setTorch(true);
    light.stop();
    expect(applyConstraints).not.toHaveBeenCalled();
    expect(light.getState()).toEqual({ light: 0, torch: "unsupported", exposure: false });
  });
});
