import { create } from "zustand";
import type { ErrorCode, PeerListItem, Role, RoomKind, ServerMessage } from "../../shared/protocol";
import { getClientId } from "./clientId";
import { deviceName } from "./deviceName";
import { getLanguage } from "./i18n";
import { createSignaling, type ConnectionState, type SignalingClient } from "./signaling";

export type Outcome = "declined" | "expired" | "cancelled";

export interface PendingRequest {
  code: string;
  with: string;
  role: Role;
  expiresAt: number;
}

interface ConnectState {
  role: Role | null;
  connection: ConnectionState;
  room: RoomKind | null;
  peers: PeerListItem[];
  names: Record<string, string>;
  pending: PendingRequest | null;
  partners: string[];
  outcome: Outcome | null;
  error: ErrorCode | null;
  qrToken: string | null;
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

const initialSession = {
  connection: "closed" as ConnectionState,
  room: null,
  peers: [] as PeerListItem[],
  names: {} as Record<string, string>,
  pending: null,
  partners: [] as string[],
  outcome: null,
  error: null,
  qrToken: null,
};

const teardown = (): void => {
  unsubscribe.forEach((off) => off());
  unsubscribe = [];
  client?.close();
  client = null;
};

export const useConnectStore = create<ConnectState>((set, get) => {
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
        set({ pending: { code: message.code, with: message.with, role: message.role, expiresAt: message.expiresAt }, outcome: null, error: null });
        return;
      case "accepted":
        set((state) => ({
          pending: null,
          outcome: null,
          partners: state.partners.includes(message.with) ? state.partners : [...state.partners, message.with],
        }));
        return;
      case "declined":
      case "expired":
      case "cancelled":
        set({ pending: null, outcome: message.t });
        return;
      case "peer-left":
        set((state) => ({ partners: state.partners.filter((id) => id !== message.id) }));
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
      set((state) => ({ partners: state.partners.filter((id) => id !== partnerId) }));
      client?.send({ t: "end", with: partnerId });
    },
    clearOutcome: () => set({ outcome: null }),
    clearError: () => set({ error: null }),
  };
});
