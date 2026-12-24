import { create } from "zustand";
import { STATUS_INTERVAL_MS, type StatusMessage } from "../../shared/peerProtocol";
import { RESUME_GRACE_MS, type ErrorCode, type PeerListItem, type Role, type RoomKind, type ServerMessage } from "../../shared/protocol";
import { getClientId } from "./clientId";
import { deviceName } from "./deviceName";
import { getLanguage } from "./i18n";
import {
  createBabyPeer,
  createParentPeer,
  type BabyPeer,
  type BabyTracks,
  type LinkState,
  type ParentPeer,
  type PeerSignals,
  type PeerStatsSummary,
} from "./peer";
import { createSignaling, type ConnectionState, type SignalingClient } from "./signaling";

export type Outcome = "declined" | "expired" | "cancelled";

export interface PendingRequest {
  code: string;
  with: string;
  role: Role;
  receivedAt: number;
}

interface ConnectState {
  role: Role | null;
  connection: ConnectionState;
  room: RoomKind | null;
  peers: PeerListItem[];
  names: Record<string, string>;
  pending: PendingRequest | null;
  partners: string[];
  links: Record<string, LinkState>;
  streams: Record<string, MediaStream>;
  peerStatus: Record<string, StatusMessage>;
  outcome: Outcome | null;
  error: ErrorCode | null;
  qrToken: string | null;
  setLocalMedia: (tracks: BabyTracks | null) => void;
  setStatusProvider: (provider: (() => StatusMessage) | null) => void;
  getPeerStats: () => Promise<Record<string, PeerStatsSummary>>;
  dropSignaling: () => void;
  join: (role: Role, qrToken?: string) => void;
  leave: () => void;
  connectTo: (babyId: string) => void;
  accept: (parentId: string) => void;
  decline: (parentId: string) => void;
  cancel: (babyId: string) => void;
  end: (partnerId: string) => void;
  clearOutcome: () => void;
  clearError: () => void;
}

let client: SignalingClient | null = null;
let unsubscribe: Array<() => void> = [];
const babyPeers = new Map<string, BabyPeer>();
const parentPeers = new Map<string, ParentPeer>();
const peerCleanups = new Map<string, Array<() => void>>();
const lostTimers = new Map<string, number>();
const suspects = new Set<string>();
let localTracks: BabyTracks | null = null;
let statusProvider: (() => StatusMessage) | null = null;
let statusTimer: number | undefined;

const initialSession = {
  connection: "closed" as ConnectionState,
  room: null,
  peers: [] as PeerListItem[],
  names: {} as Record<string, string>,
  pending: null,
  partners: [] as string[],
  links: {} as Record<string, LinkState>,
  streams: {} as Record<string, MediaStream>,
  peerStatus: {} as Record<string, StatusMessage>,
  outcome: null,
  error: null,
  qrToken: null,
};

const clearLostTimer = (id: string): void => {
  window.clearTimeout(lostTimers.get(id));
  lostTimers.delete(id);
};

const stopStatusTimerIfIdle = (): void => {
  if (babyPeers.size > 0) return;
  window.clearInterval(statusTimer);
  statusTimer = undefined;
};

const closePeer = (id: string): void => {
  babyPeers.get(id)?.close();
  parentPeers.get(id)?.close();
  babyPeers.delete(id);
  parentPeers.delete(id);
  peerCleanups.get(id)?.forEach((off) => off());
  peerCleanups.delete(id);
  suspects.delete(id);
  stopStatusTimerIfIdle();
};

const closeAllPeers = (): void => {
  [...babyPeers.keys(), ...parentPeers.keys()].forEach(closePeer);
  lostTimers.forEach((timer) => window.clearTimeout(timer));
  lostTimers.clear();
};

const teardown = (): void => {
  unsubscribe.forEach((off) => off());
  unsubscribe = [];
  closeAllPeers();
  client?.close();
  client = null;
};

const omit = <T>(record: Record<string, T>, key: string): Record<string, T> => {
  const rest = { ...record };
  delete rest[key];
  return rest;
};

export const useConnectStore = create<ConnectState>((set, get) => {
  const signalsFor = (peerId: string): PeerSignals => ({
    sendOffer: (sdp, restart) => {
      client?.send({ t: "offer", to: peerId, sdp, ...(restart ? { restart: true } : {}) });
    },
    sendAnswer: (sdp) => {
      client?.send({ t: "answer", to: peerId, sdp });
    },
  });

  const publishState = (id: string, peer: BabyPeer | ParentPeer): void => {
    set((state) => ({ links: { ...state.links, [id]: peer.getState() } }));
    peerCleanups.set(id, [
      peer.subscribeState((link) => set((state) => ({ links: { ...state.links, [id]: link } }))),
    ]);
  };

  const startBabyPeer = (id: string): void => {
    if (!localTracks) return;
    closePeer(id);
    const peer = createBabyPeer(id, localTracks, signalsFor(id));
    babyPeers.set(id, peer);
    publishState(id, peer);
    statusTimer ??= window.setInterval(() => {
      const message = statusProvider?.();
      if (message) babyPeers.forEach((candidate) => candidate.sendControl(message));
    }, STATUS_INTERVAL_MS);
  };

  const startParentPeer = (id: string): ParentPeer => {
    closePeer(id);
    const peer = createParentPeer(id, signalsFor(id));
    parentPeers.set(id, peer);
    publishState(id, peer);
    peerCleanups.get(id)?.push(
      peer.subscribeStream((stream) => set((state) => ({ streams: { ...state.streams, [id]: stream } }))),
      peer.subscribeMessage((message) => {
        if (message.t === "status") set((state) => ({ peerStatus: { ...state.peerStatus, [id]: message } }));
      }),
    );
    return peer;
  };

  const forgetPartner = (id: string): void => {
    clearLostTimer(id);
    closePeer(id);
    set((state) => ({
      partners: state.partners.filter((partner) => partner !== id),
      links: omit(state.links, id),
      streams: omit(state.streams, id),
      peerStatus: omit(state.peerStatus, id),
    }));
  };

  const onAccepted = (id: string): void => {
    clearLostTimer(id);
    set((state) => ({
      pending: null,
      outcome: null,
      partners: state.partners.includes(id) ? state.partners : [...state.partners, id],
    }));
    if (get().role !== "baby") return;
    const existing = babyPeers.get(id);
    if (existing && existing.getState() === "live" && !suspects.has(id)) return;
    suspects.delete(id);
    startBabyPeer(id);
  };

  const onPeerLeft = (id: string, clean: boolean): void => {
    if (clean) {
      forgetPartner(id);
      return;
    }
    if (!get().partners.includes(id)) return;
    if (get().role === "baby") suspects.add(id);
    clearLostTimer(id);
    lostTimers.set(id, window.setTimeout(() => forgetPartner(id), RESUME_GRACE_MS));
  };

  const onOffer = (from: string, sdp: string, restart: boolean): void => {
    if (get().role !== "parent") return;
    const existing = parentPeers.get(from);
    const peer = existing && restart ? existing : startParentPeer(from);
    void peer.handleOffer(sdp);
  };

  const handleMessage = (message: ServerMessage): void => {
    switch (message.t) {
      case "welcome":
        set({ room: message.room });
        return;
      case "peers":
        set((state) => ({
          peers: message.list,
          names: { ...state.names, ...Object.fromEntries(message.list.map((peer) => [peer.id, peer.name])) },
        }));
        return;
      case "code":
        set({
          pending: { code: message.code, with: message.with, role: message.role, receivedAt: Date.now() },
          outcome: null,
          error: null,
        });
        return;
      case "accepted":
        onAccepted(message.with);
        return;
      case "declined":
      case "expired":
      case "cancelled":
        set({ pending: null, outcome: message.t });
        return;
      case "offer":
        onOffer(message.from, message.sdp, message.restart === true);
        return;
      case "answer":
        void babyPeers.get(message.from)?.handleAnswer(message.sdp);
        return;
      case "peer-left":
        onPeerLeft(message.id, message.clean);
        return;
      case "error":
        set({ error: message.code });
        return;
      default:
        return;
    }
  };

  return {
    ...initialSession,
    role: null,
    setLocalMedia: (tracks) => {
      localTracks = tracks;
    },
    setStatusProvider: (provider) => {
      statusProvider = provider;
    },
    getPeerStats: async () => {
      const entries = await Promise.all(
        [...babyPeers, ...parentPeers].map(async ([id, peer]) => [id, await peer.getStats()] as const),
      );
      return Object.fromEntries(entries);
    },
    dropSignaling: () => client?.dropConnection(),
    join: (role, qrToken) => {
      teardown();
      const sameRole = get().role === role;
      set({ ...initialSession, role, connection: "connecting", qrToken: qrToken ?? null, names: sameRole ? get().names : {} });
      const next = createSignaling({
        clientId: getClientId(),
        qrToken,
        hello: () => ({ role, name: deviceName(role), lang: getLanguage() }),
      });
      client = next;
      set({ connection: next.getState() });
      unsubscribe = [
        next.subscribe(handleMessage),
        next.subscribeState((connection) => set({ connection })),
      ];
    },
    leave: () => {
      client?.send({ t: "bye" });
      teardown();
      set({ ...initialSession, role: null });
    },
    connectTo: (babyId) => {
      set({ outcome: null, error: null });
      client?.send({ t: "connect", to: babyId });
    },
    accept: (parentId) => {
      client?.send({ t: "accept", from: parentId });
    },
    decline: (parentId) => {
      set({ pending: null });
      client?.send({ t: "decline", from: parentId });
    },
    cancel: (babyId) => {
      set({ pending: null });
      client?.send({ t: "cancel", to: babyId });
    },
    end: (partnerId) => {
      forgetPartner(partnerId);
      client?.send({ t: "end", with: partnerId });
    },
    clearOutcome: () => set({ outcome: null }),
    clearError: () => set({ error: null }),
  };
});
