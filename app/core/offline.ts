import { registerSW } from "virtual:pwa-register";

export type OfflineState = "unsupported" | "preparing" | "ready";

interface OfflineOptions {
  isSessionActive: () => boolean;
}

const listeners = new Set<() => void>();
let state: OfflineState = "preparing";

const setState = (next: OfflineState): void => {
  if (state === next) return;
  state = next;
  listeners.forEach((listener) => listener());
};

export const getOfflineState = (): OfflineState => state;

export const subscribeOffline = (listener: () => void): (() => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const initOffline = ({ isSessionActive }: OfflineOptions): void => {
  if (!("serviceWorker" in navigator)) {
    setState("unsupported");
    return;
  }
  if (navigator.serviceWorker.controller) setState("ready");
  const updateSW = registerSW({
    onOfflineReady: () => setState("ready"),
    onNeedRefresh: () => {
      if (!isSessionActive()) void updateSW(true);
    },
  });
};
