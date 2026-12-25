import { watchBabyFaults } from "./babyFaults";
import type { WakeHold, WakeState } from "./wake";

let chargingListener: (state: "charging" | "not_charging" | "unknown") => void = () => undefined;

vi.mock("./battery", () => ({
  watchCharging: (listener: typeof chargingListener) => {
    chargingListener = listener;
    return () => undefined;
  },
}));

interface FakeTrack extends EventTarget {
  readyState: "live" | "ended";
  muted: boolean;
}

const makeTrack = (): FakeTrack => Object.assign(new EventTarget(), { readyState: "live" as const, muted: false });

const makeWake = (initial: WakeState = "held") => {
  let state = initial;
  const listeners = new Set<(next: WakeState) => void>();
  const hold: WakeHold = {
    getState: () => state,
    subscribe: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    release: async () => undefined,
  };
  return {
    hold,
    set: (next: WakeState) => {
      state = next;
      listeners.forEach((listener) => listener(next));
    },
  };
};

const setVisibility = (state: DocumentVisibilityState): void => {
  Object.defineProperty(document, "visibilityState", { configurable: true, get: () => state });
  document.dispatchEvent(new Event("visibilitychange"));
};

const start = (wakeState: WakeState = "held") => {
  const video = makeTrack();
  const mic = makeTrack();
  const wake = makeWake(wakeState);
  const monitor = watchBabyFaults({
    videoTrack: video as unknown as MediaStreamTrack,
    micTrack: mic as unknown as MediaStreamTrack,
    wake: wake.hold,
  });
  const added: string[] = [];
  monitor.subscribe((_faults, newly) => added.push(...newly));
  return { video, mic, wake, monitor, added };
};

describe("watchBabyFaults", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    chargingListener = () => undefined;
  });

  afterEach(() => {
    vi.useRealTimers();
    setVisibility("visible");
  });

  it("reports an ended track at once and a muted track only after 3 s", () => {
    const { video, mic, monitor, added } = start();
    video.readyState = "ended";
    video.dispatchEvent(new Event("ended"));
    expect(monitor.getFaults()).toEqual(["camera"]);
    mic.muted = true;
    mic.dispatchEvent(new Event("mute"));
    vi.advanceTimersByTime(2999);
    expect(monitor.getFaults()).toEqual(["camera"]);
    vi.advanceTimersByTime(1);
    expect(monitor.getFaults()).toEqual(["camera", "mic"]);
    expect(added).toEqual(["camera", "mic"]);
    monitor.stop();
  });

  it("does not report a mute that ends within 3 s", () => {
    const { mic, monitor } = start();
    mic.muted = true;
    mic.dispatchEvent(new Event("mute"));
    vi.advanceTimersByTime(2000);
    mic.muted = false;
    mic.dispatchEvent(new Event("unmute"));
    vi.advanceTimersByTime(5000);
    expect(monitor.getFaults()).toEqual([]);
    monitor.stop();
  });

  it("warns instead of faulting when the phone is not charging from the start, until plugged in", () => {
    const { monitor, added } = start();
    chargingListener("unknown");
    expect(monitor.getFaults()).toEqual([]);
    chargingListener("not_charging");
    expect(monitor.getFaults()).toEqual(["not_charging"]);
    chargingListener("charging");
    expect(monitor.getFaults()).toEqual([]);
    expect(added).toEqual(["not_charging"]);
    monitor.stop();
  });

  it("reports unplugged when the charger is removed during the session", () => {
    const { monitor, added } = start();
    chargingListener("charging");
    chargingListener("not_charging");
    expect(monitor.getFaults()).toEqual(["unplugged"]);
    chargingListener("charging");
    expect(monitor.getFaults()).toEqual([]);
    expect(added).toEqual(["unplugged"]);
    monitor.stop();
  });

  it("reports screen_off immediately when the page is hidden or pagehide fires, and clears it when visible", () => {
    const { monitor, added } = start();
    setVisibility("hidden");
    expect(added).toEqual(["screen_off"]);
    setVisibility("visible");
    expect(monitor.getFaults()).toEqual([]);
    window.dispatchEvent(new Event("pagehide"));
    expect(monitor.getFaults()).toEqual(["screen_off"]);
    monitor.stop();
  });

  it("reports the wake warning only when the lock is not regained within 5 s", () => {
    const { wake, monitor } = start();
    wake.set("refused");
    vi.advanceTimersByTime(4999);
    wake.set("held");
    vi.advanceTimersByTime(10_000);
    expect(monitor.getFaults()).toEqual([]);
    wake.set("refused");
    vi.advanceTimersByTime(5000);
    expect(monitor.getFaults()).toEqual(["wake"]);
    wake.set("held");
    expect(monitor.getFaults()).toEqual([]);
    monitor.stop();
  });

  it("warns about wake after 5 s when the lock was never granted", () => {
    const { monitor } = start("unsupported");
    expect(monitor.getFaults()).toEqual([]);
    vi.advanceTimersByTime(5000);
    expect(monitor.getFaults()).toEqual(["wake"]);
    monitor.stop();
  });
});
