import { sortFaults, type FaultKind } from "../../shared/faults";
import { watchCharging } from "./battery";
import type { WakeHold } from "./wake";

export const MUTE_FAULT_MS = 3000;
export const WAKE_FAULT_MS = 5000;

export interface BabyFaultInputs {
  videoTrack: MediaStreamTrack;
  micTrack: MediaStreamTrack;
  wake: WakeHold;
}

export interface BabyFaultMonitor {
  getFaults: () => FaultKind[];
  subscribe: (listener: (faults: FaultKind[], added: FaultKind[]) => void) => () => void;
  stop: () => void;
}

const watchTrack = (
  track: MediaStreamTrack,
  setFault: (on: boolean) => void,
): (() => void) => {
  let muteTimer: number | undefined;
  const evaluate = (): void => {
    window.clearTimeout(muteTimer);
    muteTimer = undefined;
    if (track.readyState === "ended") {
      setFault(true);
      return;
    }
    if (track.muted) {
      muteTimer = window.setTimeout(() => setFault(true), MUTE_FAULT_MS);
      return;
    }
    setFault(false);
  };
  const events = ["ended", "mute", "unmute"] as const;
  events.forEach((name) => track.addEventListener(name, evaluate));
  evaluate();
  return () => {
    window.clearTimeout(muteTimer);
    events.forEach((name) => track.removeEventListener(name, evaluate));
  };
};

export const watchBabyFaults = ({ videoTrack, micTrack, wake }: BabyFaultInputs): BabyFaultMonitor => {
  const listeners = new Set<(faults: FaultKind[], added: FaultKind[]) => void>();
  const present = new Set<FaultKind>();
  let wakeTimer: number | undefined;
  let stopped = false;
  let wasCharging = false;

  const setFault = (kind: FaultKind, on: boolean): void => {
    if (stopped || present.has(kind) === on) return;
    if (on) present.add(kind);
    else present.delete(kind);
    const faults = sortFaults(present);
    listeners.forEach((listener) => listener(faults, on ? [kind] : []));
  };

  const evaluateWake = (): void => {
    window.clearTimeout(wakeTimer);
    wakeTimer = undefined;
    if (wake.getState() === "held") {
      setFault("wake", false);
      return;
    }
    wakeTimer = window.setTimeout(() => setFault("wake", true), WAKE_FAULT_MS);
  };

  const hide = (): void => setFault("screen_off", true);
  const onVisibility = (): void => {
    if (document.visibilityState === "hidden") hide();
    else setFault("screen_off", false);
  };
  const onPageShow = (): void => {
    if (document.visibilityState === "visible") setFault("screen_off", false);
  };

  const stopVideo = watchTrack(videoTrack, (on) => setFault("camera", on));
  const stopMic = watchTrack(micTrack, (on) => setFault("mic", on));
  const stopCharging = watchCharging((state) => {
    if (state === "charging") {
      wasCharging = true;
      setFault("unplugged", false);
      setFault("not_charging", false);
    } else if (state === "not_charging") {
      setFault(wasCharging ? "unplugged" : "not_charging", true);
    }
  });
  const stopWake = wake.subscribe(evaluateWake);
  evaluateWake();
  document.addEventListener("visibilitychange", onVisibility);
  window.addEventListener("pagehide", hide);
  window.addEventListener("pageshow", onPageShow);

  return {
    getFaults: () => sortFaults(present),
    subscribe: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    stop: () => {
      stopped = true;
      window.clearTimeout(wakeTimer);
      stopVideo();
      stopMic();
      stopCharging();
      stopWake();
      document.removeEventListener("visibilitychange", onVisibility);
      window.removeEventListener("pagehide", hide);
      window.removeEventListener("pageshow", onPageShow);
      listeners.clear();
    },
  };
};
