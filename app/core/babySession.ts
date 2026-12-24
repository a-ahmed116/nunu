import type { ChargingState, StatusMessage } from "../../shared/peerProtocol";
import { watchBabyFaults, type BabyFaultMonitor } from "./babyFaults";
import { useConnectStore } from "./connectStore";
import { createBabyMix, setAudioSessionType, unlockAudio, type BabyMix } from "./audio";
import { MediaOpenError, openCamera, stopMedia, type CameraSession, type Facing, type MediaErrorCode } from "./media";
import type { BabyTracks } from "./peer";
import { holdScreenAwake, type WakeHold } from "./wake";

export type StartFailureRow = "camera" | "screen";

export class BabyStartError extends Error {
  readonly row: StartFailureRow;
  readonly code: MediaErrorCode | "wake";

  constructor(row: StartFailureRow, code: MediaErrorCode | "wake") {
    super(`${row}:${code}`);
    this.name = "BabyStartError";
    this.row = row;
    this.code = code;
  }
}

export interface BabySession {
  preview: MediaStream;
  tracks: BabyTracks;
  wake: WakeHold;
  faults: BabyFaultMonitor;
  getStatus: (charging: ChargingState) => StatusMessage;
  stop: () => Promise<void>;
}

let activeSession: BabySession | null = null;

export const getActiveBabySession = (): BabySession | null => activeSession;

const releaseAll = async (camera: CameraSession, mix: BabyMix | null, wake: WakeHold | null): Promise<void> => {
  mix?.close();
  stopMedia(camera);
  await wake?.release();
};

export const startBabySession = async (facing: Facing): Promise<BabySession> => {
  setAudioSessionType("play-and-record");
  const unlocking = unlockAudio();
  let camera: CameraSession;
  try {
    camera = await openCamera(facing);
  } catch (error) {
    throw new BabyStartError("camera", error instanceof MediaOpenError ? error.code : "unknown");
  }
  await unlocking;
  let mix: BabyMix;
  try {
    mix = await createBabyMix(new MediaStream([camera.micTrack]));
  } catch {
    await releaseAll(camera, null, null);
    throw new BabyStartError("camera", "unknown");
  }
  const wake = await holdScreenAwake();
  const faults = watchBabyFaults({ videoTrack: camera.videoTrack, micTrack: camera.micTrack, wake });
  faults.subscribe((_all, added) => added.forEach((kind) => useConnectStore.getState().reportFault(kind)));
  const session: BabySession = {
    preview: camera.stream,
    tracks: { videoTrack: camera.videoTrack, audioTrack: mix.outputTrack },
    wake,
    faults,
    getStatus: (charging) => ({
      t: "status",
      charging,
      wake: wake.getState(),
      camera: camera.videoTrack.readyState === "live" && !camera.videoTrack.muted,
      mic: camera.micTrack.readyState === "live" && !camera.micTrack.muted,
      faults: faults.getFaults(),
    }),
    stop: async () => {
      if (activeSession === session) activeSession = null;
      faults.stop();
      await releaseAll(camera, mix, wake);
    },
  };
  activeSession = session;
  return session;
};
