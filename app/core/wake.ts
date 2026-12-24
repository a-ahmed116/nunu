export type WakeState = "held" | "refused" | "unsupported";

export interface WakeHold {
  getState: () => WakeState;
  subscribe: (listener: (state: WakeState) => void) => () => void;
  release: () => Promise<void>;
}

export const isWakeLockSupported = (): boolean => typeof navigator !== "undefined" && "wakeLock" in navigator;

export const holdScreenAwake = async (): Promise<WakeHold> => {
  const listeners = new Set<(state: WakeState) => void>();
  let state: WakeState = isWakeLockSupported() ? "refused" : "unsupported";
  let sentinel: WakeLockSentinel | null = null;
  let released = false;

  const setState = (next: WakeState): void => {
    if (state === next) return;
    state = next;
    listeners.forEach((listener) => listener(next));
  };

  const acquire = async (): Promise<void> => {
    if (released || state === "unsupported" || sentinel !== null) return;
    if (document.visibilityState !== "visible") return;
    try {
      const acquired = await navigator.wakeLock.request("screen");
      if (released) {
        await acquired.release();
        return;
      }
      sentinel = acquired;
      acquired.addEventListener("release", () => {
        if (sentinel === acquired) sentinel = null;
        if (released) return;
        setState("refused");
        void acquire();
      });
      setState("held");
    } catch {
      setState("refused");
    }
  };

  const onVisibility = (): void => {
    if (document.visibilityState === "visible") void acquire();
  };

  document.addEventListener("visibilitychange", onVisibility);
  await acquire();

  return {
    getState: () => state,
    subscribe: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    release: async () => {
      released = true;
      document.removeEventListener("visibilitychange", onVisibility);
      listeners.clear();
      const held = sentinel;
      sentinel = null;
      await held?.release().catch(() => undefined);
    },
  };
};
