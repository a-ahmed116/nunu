import type { ChargingState, StatusMessage } from "../../shared/peerProtocol";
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
  getStatus: (charging: ChargingState) => StatusMessage;
  stop: () => Promise<void>;
}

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
  if (wake.getState() !== "held") {
    await releaseAll(camera, mix, wake);
    throw new BabyStartError("screen", "wake");
  }
  return {
    preview: camera.stream,
    tracks: { videoTrack: camera.videoTrack, audioTrack: mix.outputTrack },
    wake,
    getStatus: (charging) => ({
      t: "status",
      charging,
      wake: wake.getState(),
      camera: camera.videoTrack.readyState === "live" && !camera.videoTrack.muted,
      mic: camera.micTrack.readyState === "live" && !camera.micTrack.muted,
    }),
    stop: () => releaseAll(camera, mix, wake),
  };
};
