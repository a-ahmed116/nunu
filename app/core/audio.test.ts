import { RESUME_TIMEOUT_MS, unlockAudio } from "./audio";

describe("unlockAudio", () => {
  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
  });

  it("gives up with null when resume never settles", async () => {
    vi.useFakeTimers();
    const resume = vi.fn(() => new Promise<void>(() => undefined));
    vi.stubGlobal(
      "AudioContext",
      class {
        state = "suspended";
        resume = resume;
      },
    );
    const settled = vi.fn();
    void unlockAudio().then(settled);
    expect(resume).toHaveBeenCalledTimes(1);
    await vi.advanceTimersByTimeAsync(RESUME_TIMEOUT_MS - 1);
    expect(settled).not.toHaveBeenCalled();
    await vi.advanceTimersByTimeAsync(1);
    expect(settled).toHaveBeenCalledWith(null);
  });
});
