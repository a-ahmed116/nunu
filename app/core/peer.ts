import { parsePeerMessage, type PeerMessage } from "../../shared/peerProtocol";

export type LinkState = "connecting" | "live" | "reconnecting" | "lost";

export const GATHER_TIMEOUT_MS = 3000;
export const DISCONNECT_GRACE_MS = 2000;
export const RESTART_RETRY_MS = 5000;
export const LOST_AFTER_MS = 10_000;
const CONTROL_CHANNEL = "ctl";
export const MAX_VIDEO_BITRATE = 4_000_000;
const VIDEO_BITRATE_PARAMS = "x-google-start-bitrate=1500;x-google-min-bitrate=500;x-google-max-bitrate=4000";
const VIDEO_CODEC = /^a=rtpmap:(\d+) (?:VP8|VP9|H264|AV1)\//;
const FMTP = /^a=fmtp:(\d+) /;

const withSectionBitrate = (section: string): string => {
  if (!section.startsWith("m=video")) return section;
  const lines = section.split("\r\n");
  const codecs = new Set(lines.flatMap((line) => VIDEO_CODEC.exec(line)?.[1] ?? []));
  const described = new Set(lines.flatMap((line) => FMTP.exec(line)?.[1] ?? []));
  return lines
    .flatMap((line) => {
      const fmtp = FMTP.exec(line)?.[1];
      if (fmtp && codecs.has(fmtp) && !line.includes("x-google-start-bitrate")) {
        return [`${line};${VIDEO_BITRATE_PARAMS}`];
      }
      const codec = VIDEO_CODEC.exec(line)?.[1];
      return codec && !described.has(codec) ? [line, `a=fmtp:${codec} ${VIDEO_BITRATE_PARAMS}`] : [line];
    })
    .join("\r\n");
};

export const withVideoBitrate = (sdp: string): string =>
  sdp.split(/(?<=\r\n)(?=m=)/).map(withSectionBitrate).join("");

export interface PeerSignals {
  sendOffer: (sdp: string, restart: boolean) => void;
  sendAnswer: (sdp: string) => void;
}

export interface PeerStatsSummary {
  rttMs: number | null;
  framesPerSecond: number | null;
  jitterBufferDelayMs: number | null;
  packetsLost: number;
  localCandidateType: string | null;
  remoteCandidateType: string | null;
}

export interface PeerLink {
  remoteId: string;
  getState: () => LinkState;
  subscribeState: (listener: (state: LinkState) => void) => () => void;
  subscribeMessage: (listener: (message: PeerMessage) => void) => () => void;
  sendControl: (message: PeerMessage) => boolean;
  getStats: () => Promise<PeerStatsSummary>;
  close: () => void;
}

export interface BabyPeer extends PeerLink {
  handleAnswer: (sdp: string) => Promise<void>;
  replaceVideoTrack: (track: MediaStreamTrack) => Promise<void>;
}

export interface ParentPeer extends PeerLink {
  handleOffer: (sdp: string) => Promise<void>;
  getRemoteStream: () => MediaStream | null;
  subscribeStream: (listener: (stream: MediaStream) => void) => () => void;
}

export interface BabyTracks {
  videoTrack: MediaStreamTrack;
  audioTrack: MediaStreamTrack;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null;

const numberOrNull = (value: unknown): number | null => (typeof value === "number" && Number.isFinite(value) ? value : null);

const stringOrNull = (value: unknown): string | null => (typeof value === "string" ? value : null);

const hasCandidates = (pc: RTCPeerConnection): boolean => /a=candidate:/.test(pc.localDescription?.sdp ?? "");

const waitForGathering = (pc: RTCPeerConnection): Promise<void> =>
  new Promise((resolve) => {
    const ready = (): boolean => pc.iceGatheringState === "complete" && hasCandidates(pc);
    if (ready()) {
      resolve();
      return;
    }
    const finish = (): void => {
      window.clearTimeout(timer);
      pc.removeEventListener("icegatheringstatechange", check);
      resolve();
    };
    const check = (): void => {
      if (ready()) finish();
    };
    const timer = window.setTimeout(finish, GATHER_TIMEOUT_MS);
    pc.addEventListener("icegatheringstatechange", check);
  });

const localSdp = (pc: RTCPeerConnection): string => pc.localDescription?.sdp ?? "";

const tuneVideoSender = async (pc: RTCPeerConnection): Promise<void> => {
  const sender = pc.getSenders().find((candidate) => candidate.track?.kind === "video");
  const parameters = sender?.getParameters?.();
  if (!sender || !parameters?.encodings?.length) return;
  parameters.encodings.forEach((encoding) => {
    encoding.maxBitrate = MAX_VIDEO_BITRATE;
  });
  parameters.degradationPreference = "maintain-resolution";
  await sender.setParameters(parameters).catch(() => undefined);
};

const summarizeStats = (report: RTCStatsReport): PeerStatsSummary => {
  const byId = new Map<string, Record<string, unknown>>();
  report.forEach((stat: unknown) => {
    if (isRecord(stat) && typeof stat.id === "string") byId.set(stat.id, stat);
  });
  const all = [...byId.values()];
  const transport = all.find((stat) => stat.type === "transport" && typeof stat.selectedCandidatePairId === "string");
  const selectedId = transport ? stringOrNull(transport.selectedCandidatePairId) : null;
  const pair =
    (selectedId ? byId.get(selectedId) : undefined) ??
    all.find((stat) => stat.type === "candidate-pair" && stat.state === "succeeded" && stat.nominated === true);
  const candidateType = (idKey: string): string | null => {
    const id = pair ? stringOrNull(pair[idKey]) : null;
    return id ? stringOrNull(byId.get(id)?.candidateType) : null;
  };
  const inbound = all.find((stat) => stat.type === "inbound-rtp" && stat.kind === "video");
  const rtt = pair ? numberOrNull(pair.currentRoundTripTime) : null;
  const delay = inbound ? numberOrNull(inbound.jitterBufferDelay) : null;
  const emitted = inbound ? numberOrNull(inbound.jitterBufferEmittedCount) : null;
  const packetsLost = all
    .filter((stat) => stat.type === "inbound-rtp")
    .reduce((sum, stat) => sum + (numberOrNull(stat.packetsLost) ?? 0), 0);
  return {
    rttMs: rtt === null ? null : rtt * 1000,
    framesPerSecond: inbound ? numberOrNull(inbound.framesPerSecond) : null,
    jitterBufferDelayMs: delay !== null && emitted !== null && emitted > 0 ? (delay / emitted) * 1000 : null,
    packetsLost,
    localCandidateType: candidateType("localCandidateId"),
    remoteCandidateType: candidateType("remoteCandidateId"),
  };
};

interface LinkHooks {
  onUnhealthy: () => void;
  onHealthy: () => void;
}

interface Link {
  core: PeerLink;
  attachChannel: (channel: RTCDataChannel) => void;
}

const createLink = (remoteId: string, pc: RTCPeerConnection, hooks: LinkHooks): Link => {
  const stateListeners = new Set<(state: LinkState) => void>();
  const messageListeners = new Set<(message: PeerMessage) => void>();
  let state: LinkState = "connecting";
  let channel: RTCDataChannel | null = null;
  let graceTimer: number | undefined;
  let lostTimer: number | undefined;
  let closed = false;

  const setState = (next: LinkState): void => {
    if (closed || state === next) return;
    state = next;
    stateListeners.forEach((listener) => listener(next));
  };

  const markHealthy = (): void => {
    window.clearTimeout(graceTimer);
    window.clearTimeout(lostTimer);
    lostTimer = undefined;
    setState("live");
    hooks.onHealthy();
  };

  const markUnhealthy = (): void => {
    if (closed) return;
    if (state !== "lost") setState("reconnecting");
    if (lostTimer === undefined) lostTimer = window.setTimeout(() => setState("lost"), LOST_AFTER_MS);
    hooks.onUnhealthy();
  };

  const onIceState = (): void => {
    switch (pc.iceConnectionState) {
      case "connected":
      case "completed":
        markHealthy();
        break;
      case "disconnected":
        window.clearTimeout(graceTimer);
        graceTimer = window.setTimeout(() => {
          if (pc.iceConnectionState === "disconnected") markUnhealthy();
        }, DISCONNECT_GRACE_MS);
        break;
      case "failed":
        window.clearTimeout(graceTimer);
        markUnhealthy();
        break;
      default:
        break;
    }
  };
  pc.addEventListener("iceconnectionstatechange", onIceState);

  const attachChannel = (next: RTCDataChannel): void => {
    channel = next;
    next.addEventListener("message", (event: MessageEvent<unknown>) => {
      const message = parsePeerMessage(event.data);
      if (message) messageListeners.forEach((listener) => listener(message));
    });
  };

  const core: PeerLink = {
    remoteId,
    getState: () => state,
    subscribeState: (listener) => {
      stateListeners.add(listener);
      return () => stateListeners.delete(listener);
    },
    subscribeMessage: (listener) => {
      messageListeners.add(listener);
      return () => messageListeners.delete(listener);
    },
    sendControl: (message) => {
      if (channel?.readyState !== "open") return false;
      channel.send(JSON.stringify(message));
      return true;
    },
    getStats: async () => summarizeStats(await pc.getStats()),
    close: () => {
      if (closed) return;
      closed = true;
      window.clearTimeout(graceTimer);
      window.clearTimeout(lostTimer);
      pc.removeEventListener("iceconnectionstatechange", onIceState);
      channel?.close();
      pc.close();
      stateListeners.clear();
      messageListeners.clear();
    },
  };

  return { core, attachChannel };
};

const newConnection = (): RTCPeerConnection => new RTCPeerConnection({ iceServers: [] });

export const createBabyPeer = (remoteId: string, tracks: BabyTracks, signals: PeerSignals): BabyPeer => {
  const pc = newConnection();
  let restartTimer: number | undefined;
  let stopped = false;

  const sendLocalOffer = async (restart: boolean): Promise<void> => {
    const offer = await pc.createOffer(restart ? { iceRestart: true } : undefined);
    await pc.setLocalDescription({ type: "offer", sdp: withVideoBitrate(offer.sdp ?? "") });
    await waitForGathering(pc);
    if (!stopped) signals.sendOffer(localSdp(pc), restart);
  };

  const attemptRestart = (): void => {
    void sendLocalOffer(true).catch(() => undefined);
  };

  const link = createLink(remoteId, pc, {
    onUnhealthy: () => {
      if (restartTimer !== undefined) return;
      attemptRestart();
      restartTimer = window.setInterval(attemptRestart, RESTART_RETRY_MS);
    },
    onHealthy: () => {
      window.clearInterval(restartTimer);
      restartTimer = undefined;
    },
  });

  const stream = new MediaStream([tracks.videoTrack, tracks.audioTrack]);
  pc.addTrack(tracks.videoTrack, stream);
  pc.addTrack(tracks.audioTrack, stream);
  link.attachChannel(pc.createDataChannel(CONTROL_CHANNEL, { ordered: true }));
  void sendLocalOffer(false).catch(() => undefined);

  return {
    ...link.core,
    handleAnswer: async (sdp) => {
      if (pc.signalingState !== "have-local-offer") return;
      await pc.setRemoteDescription({ type: "answer", sdp });
      await tuneVideoSender(pc);
    },
    replaceVideoTrack: async (track) => {
      const sender = pc.getSenders().find((candidate) => candidate.track?.kind === "video");
      await sender?.replaceTrack(track);
    },
    close: () => {
      stopped = true;
      window.clearInterval(restartTimer);
      link.core.close();
    },
  };
};

export const createParentPeer = (remoteId: string, signals: PeerSignals): ParentPeer => {
  const pc = newConnection();
  const streamListeners = new Set<(stream: MediaStream) => void>();
  let remote: MediaStream | null = null;
  let queue: Promise<void> = Promise.resolve();

  const link = createLink(remoteId, pc, { onUnhealthy: () => undefined, onHealthy: () => undefined });

  pc.addEventListener("track", (event: RTCTrackEvent) => {
    const incoming = event.streams[0];
    if (incoming) {
      remote = incoming;
    } else {
      remote ??= new MediaStream();
      remote.addTrack(event.track);
    }
    const stream = remote;
    streamListeners.forEach((listener) => listener(stream));
  });

  pc.addEventListener("datachannel", (event: RTCDataChannelEvent) => {
    if (event.channel.label === CONTROL_CHANNEL) link.attachChannel(event.channel);
  });

  const answerOffer = async (sdp: string): Promise<void> => {
    await pc.setRemoteDescription({ type: "offer", sdp });
    const answer = await pc.createAnswer();
    await pc.setLocalDescription({ type: "answer", sdp: withVideoBitrate(answer.sdp ?? "") });
    await waitForGathering(pc);
    signals.sendAnswer(localSdp(pc));
  };

  return {
    ...link.core,
    handleOffer: (sdp) => {
      queue = queue.then(() => answerOffer(sdp)).catch(() => undefined);
      return queue;
    },
    getRemoteStream: () => remote,
    subscribeStream: (listener) => {
      streamListeners.add(listener);
      return () => streamListeners.delete(listener);
    },
    close: () => {
      streamListeners.clear();
      link.core.close();
    },
  };
};
