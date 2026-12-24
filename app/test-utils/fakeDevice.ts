import type { CameraSession } from "../core/media";
import type { BabyPeer, LinkState, ParentPeer } from "../core/peer";

export const fakeTrack = (kind: "video" | "audio"): MediaStreamTrack =>
  ({
    kind,
    readyState: "live",
    muted: false,
    stop: () => undefined,
    addEventListener: () => undefined,
    removeEventListener: () => undefined,
  }) as unknown as MediaStreamTrack;

export class FakeMediaStream {
  private readonly tracks: MediaStreamTrack[];

  constructor(tracks: MediaStreamTrack[] = []) {
    this.tracks = tracks;
  }

  getTracks(): MediaStreamTrack[] {
    return this.tracks;
  }

  getAudioTracks(): MediaStreamTrack[] {
    return this.tracks.filter((track) => track.kind === "audio");
  }

  getVideoTracks(): MediaStreamTrack[] {
    return this.tracks.filter((track) => track.kind === "video");
  }
}

export const fakeCameraSession = (): CameraSession => {
  const videoTrack = fakeTrack("video");
  const micTrack = fakeTrack("audio");
  return {
    stream: new FakeMediaStream([videoTrack, micTrack]) as unknown as MediaStream,
    facing: "environment",
    videoTrack,
    micTrack,
  };
};

export const fakePeerBase = (remoteId: string, state: LinkState = "connecting") => ({
  remoteId,
  getState: () => state,
  subscribeState: () => () => undefined,
  subscribeMessage: () => () => undefined,
  sendControl: () => true,
  getStats: async () => ({
    rttMs: null,
    framesPerSecond: null,
    jitterBufferDelayMs: null,
    packetsLost: 0,
    localCandidateType: null,
    remoteCandidateType: null,
  }),
  close: () => undefined,
});

export const fakeBabyPeer = (remoteId: string): BabyPeer => ({
  ...fakePeerBase(remoteId),
  handleAnswer: async () => undefined,
  replaceVideoTrack: async () => undefined,
});

export const fakeParentPeer = (remoteId: string): ParentPeer => ({
  ...fakePeerBase(remoteId),
  handleOffer: async () => undefined,
  getRemoteStream: () => null,
  subscribeStream: () => () => undefined,
});
