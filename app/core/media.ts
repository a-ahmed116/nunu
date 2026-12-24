export type Facing = "environment" | "user";
export type MediaErrorCode = "denied" | "not_found" | "in_use" | "unknown";
export type CameraPermission = "granted" | "denied" | "prompt";

export class MediaOpenError extends Error {
  readonly code: MediaErrorCode;

  constructor(code: MediaErrorCode) {
    super(code);
    this.name = "MediaOpenError";
    this.code = code;
  }
}

export interface CameraSession {
  stream: MediaStream;
  facing: Facing;
  videoTrack: MediaStreamTrack;
  micTrack: MediaStreamTrack;
}

export type TrackEventKind = "ended" | "mute" | "unmute";

export interface TrackEvent {
  source: "video" | "mic";
  kind: TrackEventKind;
}

export interface VideoCapabilities {
  torch: boolean;
  exposureCompensation: { min: number; max: number; step: number } | null;
}

interface ExtendedCapabilities extends MediaTrackCapabilities {
  torch?: boolean;
  exposureCompensation?: { min: number; max: number; step: number };
}

const AUDIO_CONSTRAINTS: MediaTrackConstraints = {
  echoCancellation: false,
  noiseSuppression: false,
  autoGainControl: true,
};

const videoConstraints = (facing: Facing): MediaTrackConstraints => ({
  facingMode: facing,
  width: { ideal: 1280 },
  height: { ideal: 720 },
  frameRate: { ideal: 24, max: 30 },
});

export const mediaErrorCode = (error: unknown): MediaErrorCode => {
  const name = error instanceof DOMException || error instanceof Error ? error.name : "";
  if (name === "NotAllowedError" || name === "SecurityError" || name === "PermissionDeniedError") return "denied";
  if (name === "NotFoundError" || name === "OverconstrainedError" || name === "DevicesNotFoundError") return "not_found";
  if (name === "NotReadableError" || name === "AbortError" || name === "TrackStartError") return "in_use";
  return "unknown";
};

const requireTrack = (tracks: MediaStreamTrack[]): MediaStreamTrack => {
  const track = tracks[0];
  if (!track) throw new MediaOpenError("not_found");
  return track;
};

export const openCamera = async (facing: Facing): Promise<CameraSession> => {
  let stream: MediaStream;
  try {
    stream = await navigator.mediaDevices.getUserMedia({ video: videoConstraints(facing), audio: AUDIO_CONSTRAINTS });
  } catch (error) {
    throw new MediaOpenError(mediaErrorCode(error));
  }
  return {
    stream,
    facing,
    videoTrack: requireTrack(stream.getVideoTracks()),
    micTrack: requireTrack(stream.getAudioTracks()),
  };
};

export const switchCamera = async (session: CameraSession): Promise<CameraSession> => {
  const facing: Facing = session.facing === "environment" ? "user" : "environment";
  let next: MediaStream;
  try {
    next = await navigator.mediaDevices.getUserMedia({ video: videoConstraints(facing) });
  } catch (error) {
    throw new MediaOpenError(mediaErrorCode(error));
  }
  const videoTrack = requireTrack(next.getVideoTracks());
  session.videoTrack.stop();
  session.stream.removeTrack(session.videoTrack);
  session.stream.addTrack(videoTrack);
  return { ...session, facing, videoTrack };
};

export const stopMedia = (session: CameraSession): void => {
  session.stream.getTracks().forEach((track) => track.stop());
};

export const watchTracks = (session: CameraSession, listener: (event: TrackEvent) => void): (() => void) => {
  const sources: Array<[MediaStreamTrack, TrackEvent["source"]]> = [
    [session.videoTrack, "video"],
    [session.micTrack, "mic"],
  ];
  const kinds: TrackEventKind[] = ["ended", "mute", "unmute"];
  const removers = sources.flatMap(([track, source]) =>
    kinds.map((kind) => {
      const handler = (): void => listener({ source, kind });
      track.addEventListener(kind, handler);
      return () => track.removeEventListener(kind, handler);
    }),
  );
  return () => removers.forEach((remove) => remove());
};

export const getVideoCapabilities = (track: MediaStreamTrack): VideoCapabilities => {
  const capabilities: ExtendedCapabilities = typeof track.getCapabilities === "function" ? track.getCapabilities() : {};
  return {
    torch: capabilities.torch === true,
    exposureCompensation: capabilities.exposureCompensation ?? null,
  };
};

export const queryCameraPermission = async (): Promise<CameraPermission> => {
  try {
    const status = await navigator.permissions.query({ name: "camera" as PermissionName });
    return status.state;
  } catch {
    return "prompt";
  }
};
