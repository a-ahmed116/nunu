import type { ClientMessage, ServerMessage } from "../../shared/protocol";
import type { ConnectionState, SignalingClient } from "../core/signaling";

export interface FakeSignaling {
  client: SignalingClient;
  sent: ClientMessage[];
  emit: (message: ServerMessage) => void;
  setConnection: (state: ConnectionState) => void;
}

export const createFakeSignaling = (): FakeSignaling => {
  const messageListeners = new Set<(message: ServerMessage) => void>();
  const stateListeners = new Set<(state: ConnectionState) => void>();
  const sent: ClientMessage[] = [];
  let state: ConnectionState = "open";

  const client: SignalingClient = {
    send: (message) => {
      sent.push(message);
      return true;
    },
    subscribe: (listener) => {
      messageListeners.add(listener);
      return () => messageListeners.delete(listener);
    },
    subscribeState: (listener) => {
      stateListeners.add(listener);
      return () => stateListeners.delete(listener);
    },
    getState: () => state,
    dropConnection: () => undefined,
    close: () => undefined,
  };

  return {
    client,
    sent,
    emit: (message) => messageListeners.forEach((listener) => listener(message)),
    setConnection: (next) => {
      state = next;
      stateListeners.forEach((listener) => listener(next));
    },
  };
};
