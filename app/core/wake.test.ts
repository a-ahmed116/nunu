import { holdScreenAwake } from "./wake";

interface FakeSentinel extends EventTarget {
  release: () => Promise<void>;
}

const makeSentinel = (): FakeSentinel => {
  const target = new EventTarget() as FakeSentinel;
  target.release = vi.fn(async () => {
    target.dispatchEvent(new Event("release"));
  });
  return target;
};

const setVisibility = (state: DocumentVisibilityState): void => {
  Object.defineProperty(document, "visibilityState", { configurable: true, get: () => state });
  document.dispatchEvent(new Event("visibilitychange"));
};

const flush = async (): Promise<void> => {
  await Promise.resolve();
  await Promise.resolve();
};

describe("holdScreenAwake", () => {
  afterEach(() => {
    Reflect.deleteProperty(navigator, "wakeLock");
    setVisibility("visible");
  });

  it("holds the lock and requests it again when the page becomes visible after a system release", async () => {
    const sentinels: FakeSentinel[] = [];
    const request = vi.fn(async () => {
      const sentinel = makeSentinel();
      sentinels.push(sentinel);
      return sentinel;
    });
    Object.defineProperty(navigator, "wakeLock", { configurable: true, value: { request } });

    const hold = await holdScreenAwake();
    expect(hold.getState()).toBe("held");
    expect(request).toHaveBeenCalledTimes(1);

    setVisibility("hidden");
    sentinels[0]?.dispatchEvent(new Event("release"));
    await flush();
    expect(hold.getState()).toBe("refused");
    expect(request).toHaveBeenCalledTimes(1);

    setVisibility("visible");
    await flush();
    expect(request).toHaveBeenCalledTimes(2);
    expect(hold.getState()).toBe("held");
    await hold.release();
  });

  it("reports refused when the request is rejected and notifies subscribers", async () => {
    const request = vi.fn(async () => {
      throw new DOMException("no", "NotAllowedError");
    });
    Object.defineProperty(navigator, "wakeLock", { configurable: true, value: { request } });
    const hold = await holdScreenAwake();
    expect(hold.getState()).toBe("refused");
    const states: string[] = [];
    hold.subscribe((state) => states.push(state));
    request.mockImplementationOnce(async () => makeSentinel() as unknown as never);
    setVisibility("hidden");
    setVisibility("visible");
    await flush();
    expect(states).toEqual(["held"]);
    await hold.release();
  });
});

describe("holdScreenAwake video fallback", () => {
  const play = vi.fn<() => Promise<void>>();
  const pause = vi.fn<() => void>();

  beforeEach(() => {
    play.mockReset().mockResolvedValue(undefined);
    pause.mockReset();
    vi.spyOn(HTMLMediaElement.prototype, "play").mockImplementation(play);
    vi.spyOn(HTMLMediaElement.prototype, "pause").mockImplementation(pause);
    vi.spyOn(HTMLMediaElement.prototype, "load").mockImplementation(() => undefined);
  });

  afterEach(() => {
    vi.restoreAllMocks();
    setVisibility("visible");
    document.body.innerHTML = "";
  });

  it("holds by playing an unmuted, non looping inline video", async () => {
    const hold = await holdScreenAwake();
    const video = document.querySelector("video");
    expect(hold.getState()).toBe("held");
    expect(video?.getAttribute("src")).toBe("/wake.mp4");
    expect(video?.hasAttribute("playsinline")).toBe(true);
    expect(video?.muted).toBe(false);
    expect(video?.loop).toBe(false);
    await hold.release();
  });

  it("is refused without a gesture and holds after a later pointerdown", async () => {
    play.mockRejectedValueOnce(new DOMException("no", "NotAllowedError"));
    const hold = await holdScreenAwake();
    expect(hold.getState()).toBe("refused");
    document.dispatchEvent(new Event("pointerdown"));
    await flush();
    expect(hold.getState()).toBe("held");
    await hold.release();
  });

  it("is refused when the system pauses it and plays again once visible", async () => {
    const hold = await holdScreenAwake();
    setVisibility("hidden");
    document.querySelector("video")?.dispatchEvent(new Event("pause"));
    expect(hold.getState()).toBe("refused");
    setVisibility("visible");
    await flush();
    expect(hold.getState()).toBe("held");
    expect(play).toHaveBeenCalledTimes(2);
    await hold.release();
  });

  it("removes the element and stops retrying on release", async () => {
    play.mockRejectedValue(new DOMException("no", "NotAllowedError"));
    const hold = await holdScreenAwake();
    await hold.release();
    document.dispatchEvent(new Event("click"));
    setVisibility("visible");
    expect(document.querySelector("video")).toBeNull();
    expect(pause).toHaveBeenCalled();
    expect(play).toHaveBeenCalledTimes(1);
  });
});
