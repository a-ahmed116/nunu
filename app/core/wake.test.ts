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

  it("reports unsupported without a wake lock API", async () => {
    const hold = await holdScreenAwake();
    expect(hold.getState()).toBe("unsupported");
  });
});
