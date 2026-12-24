import { getActiveBabySession } from "./babySession";
import { useConnectStore } from "./connectStore";
import type { PeerStatsSummary } from "./peer";
import { siren } from "./siren";

interface NunuDebug {
  dropSignaling: () => void;
  sirenOn: () => boolean;
  stopCamera: () => void;
}

declare global {
  interface Window {
    __nunuStats?: () => Promise<Record<string, PeerStatsSummary>>;
    __nunuDebug?: NunuDebug;
  }
}

export const DEBUG_QUERY = "debug";

const debugEnabled = (): boolean =>
  import.meta.env.DEV || new URLSearchParams(window.location.search).get(DEBUG_QUERY) === "1";

const endCameraTrack = (): void => {
  const track = getActiveBabySession()?.getMedia()?.tracks.videoTrack;
  if (!track) return;
  track.stop();
  track.dispatchEvent(new Event("ended"));
};

export const installDebugHooks = (): void => {
  if (!debugEnabled()) return;
  const store = useConnectStore.getState();
  window.__nunuStats = () => store.getPeerStats();
  window.__nunuDebug = {
    dropSignaling: () => store.dropSignaling(),
    sirenOn: () => siren.isOn(),
    stopCamera: endCameraTrack,
  };
};
