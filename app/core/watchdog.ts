import { isWarningFault, sortFaults, type FaultKind } from "../../shared/faults";
import type { LinkState } from "./peer";

export const SILENCE_LIMIT_MS = 10_000;
export const LINK_LIMIT_MS = 10_000;
export const WATCHDOG_TICK_MS = 500;

export interface WatchdogSnapshot {
  faults: FaultKind[];
  sirenNeeded: boolean;
}

export interface Watchdog {
  start: () => void;
  stop: () => void;
  setLink: (state: LinkState) => void;
  receiveStatus: (faults: readonly FaultKind[]) => void;
  receiveFault: (kind: FaultKind) => void;
  acknowledge: () => void;
  tick: () => void;
  getSnapshot: () => WatchdogSnapshot;
  subscribe: (listener: (snapshot: WatchdogSnapshot) => void) => () => void;
}

interface WatchdogOptions {
  now: () => number;
}

const IDLE: WatchdogSnapshot = { faults: [], sirenNeeded: false };

export const createWatchdog = ({ now }: WatchdogOptions): Watchdog => {
  const listeners = new Set<(snapshot: WatchdogSnapshot) => void>();
  let running = false;
  let lastStatusAt = 0;
  let notLiveSince: number | null = null;
  let reported = new Set<FaultKind>();
  let active = new Set<FaultKind>();
  let sirenNeeded = false;
  let snapshot: WatchdogSnapshot = IDLE;

  const isLost = (): boolean =>
    now() - lastStatusAt >= SILENCE_LIMIT_MS || (notLiveSince !== null && now() - notLiveSince >= LINK_LIMIT_MS);

  const evaluate = (): void => {
    if (!running) return;
    const next = new Set(reported);
    if (isLost()) next.add("lost");
    for (const kind of next) {
      if (!active.has(kind) && !isWarningFault(kind)) sirenNeeded = true;
    }
    active = next;
    const faults = sortFaults(active);
    const changed =
      snapshot.sirenNeeded !== sirenNeeded ||
      snapshot.faults.length !== faults.length ||
      snapshot.faults.some((kind, index) => kind !== faults[index]);
    if (!changed) return;
    snapshot = { faults, sirenNeeded };
    listeners.forEach((listener) => listener(snapshot));
  };

  return {
    start: () => {
      if (running) return;
      running = true;
      lastStatusAt = now();
      notLiveSince = now();
      reported = new Set();
      active = new Set();
      sirenNeeded = false;
      snapshot = IDLE;
    },
    stop: () => {
      const wasActive = snapshot !== IDLE;
      running = false;
      reported = new Set();
      active = new Set();
      sirenNeeded = false;
      snapshot = IDLE;
      if (wasActive) listeners.forEach((listener) => listener(IDLE));
    },
    setLink: (state) => {
      if (!running) return;
      if (state === "live") notLiveSince = null;
      else notLiveSince ??= now();
      evaluate();
    },
    receiveStatus: (faults) => {
      if (!running) return;
      lastStatusAt = now();
      reported = new Set(faults);
      evaluate();
    },
    receiveFault: (kind) => {
      if (!running) return;
      reported.add(kind);
      evaluate();
    },
    acknowledge: () => {
      if (!running || !sirenNeeded) return;
      sirenNeeded = false;
      evaluate();
    },
    tick: evaluate,
    getSnapshot: () => snapshot,
    subscribe: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
};
