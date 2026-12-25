export type WakeState = "held" | "refused" | "unsupported";

export interface WakeHold {
  getState: () => WakeState;
  subscribe: (listener: (state: WakeState) => void) => () => void;
  release: () => Promise<void>;
}

export const isWakeLockSupported = (): boolean => typeof navigator !== "undefined" && "wakeLock" in navigator;

const VIDEO_SRC = "/wake.mp4";
const REWIND_AFTER_SECONDS = 5;
const GESTURES = ["pointerdown", "touchend", "click"] as const;

const isVideoSupported = (): boolean =>
  typeof HTMLVideoElement !== "undefined" && typeof HTMLVideoElement.prototype.play === "function";

const createWakeVideo = (): HTMLVideoElement => {
  const video = document.createElement("video");
  video.playsInline = true;
  video.setAttribute("playsinline", "");
  video.setAttribute("aria-hidden", "true");
  video.tabIndex = -1;
  video.src = VIDEO_SRC;
  video.width = 1;
  video.height = 1;
  Object.assign(video.style, { position: "fixed", bottom: "0", left: "0", opacity: "0.01", pointerEvents: "none" });
  document.body.appendChild(video);
  return video;
};

const holdWithVideo = async (): Promise<WakeHold> => {
  const listeners = new Set<(state: WakeState) => void>();
  const video = createWakeVideo();
  let state: WakeState = "refused";
  let released = false;

  const setState = (next: WakeState): void => {
    if (state === next) return;
    state = next;
    listeners.forEach((listener) => listener(next));
  };

  const armRetry = (): void => {
    GESTURES.forEach((gesture) => document.addEventListener(gesture, retry, { once: true }));
  };

  const disarmRetry = (): void => {
    GESTURES.forEach((gesture) => document.removeEventListener(gesture, retry));
  };

  const play = async (): Promise<void> => {
    if (released || document.visibilityState !== "visible") return;
    try {
      await video.play();
      if (released) return;
      disarmRetry();
      setState("held");
    } catch {
      if (released) return;
      setState("refused");
      armRetry();
    }
  };

  const retry = (): void => {
    void play();
  };

  const onPause = (): void => {
    if (released) return;
    setState("refused");
    armRetry();
  };

  const onTimeUpdate = (): void => {
    if (video.currentTime > REWIND_AFTER_SECONDS) video.currentTime = 0;
  };

  const onVisibility = (): void => {
    if (document.visibilityState === "visible") void play();
  };

  video.addEventListener("pause", onPause);
  video.addEventListener("ended", retry);
  video.addEventListener("timeupdate", onTimeUpdate);
  document.addEventListener("visibilitychange", onVisibility);
  await play();

  return {
    getState: () => state,
    subscribe: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    release: async () => {
      released = true;
      disarmRetry();
      document.removeEventListener("visibilitychange", onVisibility);
      listeners.clear();
      video.pause();
      video.removeAttribute("src");
      video.remove();
    },
  };
};

const unsupportedHold: WakeHold = {
  getState: () => "unsupported",
  subscribe: () => () => undefined,
  release: async () => undefined,
};

export const holdScreenAwake = async (): Promise<WakeHold> => {
  if (!isWakeLockSupported()) return isVideoSupported() ? holdWithVideo() : unsupportedHold;
  const listeners = new Set<(state: WakeState) => void>();
  let state: WakeState = "refused";
  let sentinel: WakeLockSentinel | null = null;
  let released = false;

  const setState = (next: WakeState): void => {
    if (state === next) return;
    state = next;
    listeners.forEach((listener) => listener(next));
  };

  const acquire = async (): Promise<void> => {
    if (released || sentinel !== null) return;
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
