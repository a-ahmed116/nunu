import { toChargingState, type StatusMessage } from "../../shared/peerProtocol";
import { watchBabyFaults, type BabyFaultMonitor } from "./babyFaults";
import type { BatteryReading } from "./battery";
import { useConnectStore } from "./connectStore";
import { createBabyMix, setAudioSessionType, unlockAudio, type BabyMix } from "./audio";
import { createBabyLight, type BabyLight } from "./babyLight";
import { MediaOpenError, openCamera, stopMedia, type CameraSession, type Facing, type MediaErrorCode } from "./media";
import type { BabyTracks } from "./peer";
import { holdScreenAwake, type WakeHold } from "./wake";

export class BabyStartError extends Error {
  readonly code: MediaErrorCode;

  constructor(code: MediaErrorCode) {
    super(code);
    this.name = "BabyStartError";
    this.code = code;
  }
}

export interface BabyMedia {
  preview: MediaStream;
  tracks: BabyTracks;
  faults: BabyFaultMonitor;
  light: BabyLight;
  getStatus: (battery: BatteryReading) => StatusMessage;
}

export interface BabySession {
  wake: WakeHold;
  getMedia: () => BabyMedia | null;
  openMedia: (facing: Facing) => Promise<BabyMedia>;
  closeMedia: () => void;
  stop: () => Promise<void>;
}

let activeSession: BabySession | null = null;

export const getActiveBabySession = (): BabySession | null => activeSession;

const openBabyMedia = async (
  facing: Facing,
  wake: WakeHold,
): Promise<{ media: BabyMedia; release: () => void }> => {
  setAudioSessionType("play-and-record");
  void unlockAudio();
  let camera: CameraSession;
  try {
    camera = await openCamera(facing);
  } catch (error) {
    throw new BabyStartError(error instanceof MediaOpenError ? error.code : "unknown");
  }
  const mix: BabyMix | null = await createBabyMix(new MediaStream([camera.micTrack])).catch(() => null);
  const faults = watchBabyFaults({ videoTrack: camera.videoTrack, micTrack: camera.micTrack, wake });
  faults.subscribe((_all, added) => added.forEach((kind) => useConnectStore.getState().reportFault(kind)));
  const light = createBabyLight(camera.videoTrack);
  const media: BabyMedia = {
    preview: camera.stream,
    tracks: { videoTrack: camera.videoTrack, audioTrack: mix?.outputTrack ?? camera.micTrack },
    faults,
    light,
    getStatus: (battery) => ({
      t: "status",
      battery: battery.level,
      charging: toChargingState(battery.charging),
      wake: wake.getState(),
      camera: camera.videoTrack.readyState === "live" && !camera.videoTrack.muted,
      mic: camera.micTrack.readyState === "live" && !camera.micTrack.muted,
      faults: faults.getFaults(),
      ...light.getState(),
    }),
  };
  return {
    media,
    release: () => {
      faults.stop();
      light.stop();
      mix?.close();
      stopMedia(camera);
    },
  };
};

export const startBabySession = async (): Promise<BabySession> => {
  const wake = await holdScreenAwake();
  let media: BabyMedia | null = null;
  let release: (() => void) | null = null;

  const closeMedia = (): void => {
    release?.();
    release = null;
    media = null;
  };

  const session: BabySession = {
    wake,
    getMedia: () => media,
    openMedia: async (facing) => {
      if (media) return media;
      const opened = await openBabyMedia(facing, wake);
      media = opened.media;
      release = opened.release;
      return media;
    },
    closeMedia,
    stop: async () => {
      if (activeSession === session) activeSession = null;
      closeMedia();
      await wake.release();
    },
  };
  activeSession = session;
  return session;
};
