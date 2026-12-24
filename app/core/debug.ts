import { useConnectStore } from "./connectStore";
import type { PeerStatsSummary } from "./peer";

declare global {
  interface Window {
    __nunuStats?: () => Promise<Record<string, PeerStatsSummary>>;
    __nunuDebug?: { dropSignaling: () => void };
  }
}

export const DEBUG_QUERY = "debug";

const debugEnabled = (): boolean =>
  import.meta.env.DEV || new URLSearchParams(window.location.search).get(DEBUG_QUERY) === "1";

export const installDebugHooks = (): void => {
  if (!debugEnabled()) return;
  const store = useConnectStore.getState();
  window.__nunuStats = () => store.getPeerStats();
  window.__nunuDebug = { dropSignaling: () => store.dropSignaling() };
};
