import {
  parseServerMessage,
  type ClientMessage,
  type Lang,
  type Role,
  type ServerMessage,
} from "../../shared/protocol";
import { qrIdFromToken, requestQrToken } from "./qr";

export type ConnectionState = "connecting" | "open" | "closed";

export interface HelloDetails {
  role: Role;
  name: string;
  lang: Lang;
  resume?: string[];
}

export interface SignalingOptions {
  clientId: string;
  hello: () => HelloDetails;
  qrToken?: string;
}

export interface SignalingClient {
  send: (message: ClientMessage) => boolean;
  subscribe: (listener: (message: ServerMessage) => void) => () => void;
  subscribeState: (listener: (state: ConnectionState) => void) => () => void;
  getState: () => ConnectionState;
  dropConnection: () => void;
  close: () => void;
}

export const PING_INTERVAL_MS = 5000;
export const RECONNECT_MIN_MS = 500;
export const RECONNECT_MAX_MS = 5000;
const CLOSE_ROOM_FULL = 4001;
const CLOSE_DEBUG_DROP = 4002;
const CLOSE_DEAD = 4003;
export const PONG_LIMIT_MS = 12_000;
export const PROBE_TIMEOUT_MS = 3000;

const socketUrl = (qrToken: string | undefined): string => {
  const protocol = location.protocol === "https:" ? "wss:" : "ws:";
  const query = qrToken ? `?qr=${encodeURIComponent(qrToken)}` : "";
  return `${protocol}//${location.host}/api/ws${query}`;
};

export const createSignaling = (options: SignalingOptions): SignalingClient => {
  const messageListeners = new Set<(message: ServerMessage) => void>();
  const stateListeners = new Set<(state: ConnectionState) => void>();
  let socket: WebSocket | null = null;
  let state: ConnectionState = "connecting";
  let stopped = false;
  let pingTimer: number | undefined;
  let retryTimer: number | undefined;
  let retryDelay = RECONNECT_MIN_MS;
  let qrToken = options.qrToken;
  let attempts = 0;
  let lastPongAt = 0;
  let pongCount = 0;
  let probeTimer: number | undefined;

  const setState = (next: ConnectionState): void => {
    if (state === next) return;
    state = next;
    stateListeners.forEach((listener) => listener(next));
  };

  const sendRaw = (payload: string): boolean => {
    if (!socket || socket.readyState !== WebSocket.OPEN) return false;
    socket.send(payload);
    return true;
  };

  const send = (message: ClientMessage): boolean => sendRaw(JSON.stringify(message));

  const sendHello = (): void => {
    const { resume, ...details } = options.hello();
    send({
      t: "hello",
      id: options.clientId,
      ...details,
      visible: document.visibilityState === "visible",
      ...(resume && resume.length > 0 ? { resume } : {}),
    });
  };

  const onVisibility = (): void => {
    send({ t: "visibility", visible: document.visibilityState === "visible" });
    if (document.visibilityState === "visible") probe();
  };

  const onPageHide = (): void => {
    send({ t: "visibility", visible: false });
  };

  const forceReconnect = (): void => {
    const dead = socket;
    socket = null;
    window.clearInterval(pingTimer);
    window.clearTimeout(probeTimer);
    window.clearTimeout(retryTimer);
    dead?.close(CLOSE_DEAD, "dead");
    setState("closed");
    retryDelay = RECONNECT_MIN_MS;
    void open();
  };

  const probe = (): void => {
    const probed = socket;
    const pongsBefore = pongCount;
    if (!sendRaw("ping")) return;
    window.clearTimeout(probeTimer);
    probeTimer = window.setTimeout(() => {
      if (socket === probed && pongCount === pongsBefore) forceReconnect();
    }, PROBE_TIMEOUT_MS);
  };

  const scheduleRetry = (): void => {
    window.clearTimeout(retryTimer);
    const delay = retryDelay;
    retryDelay = Math.min(retryDelay * 2, RECONNECT_MAX_MS);
    retryTimer = window.setTimeout(() => void open(), delay);
  };

  const refreshToken = async (): Promise<void> => {
    if (!qrToken || attempts === 0) return;
    try {
      qrToken = (await requestQrToken(qrIdFromToken(qrToken))).token;
    } catch {
      return;
    }
  };

  const open = async (): Promise<void> => {
    if (stopped) return;
    setState("connecting");
    await refreshToken();
    if (stopped) return;
    attempts += 1;
    const ws = new WebSocket(socketUrl(qrToken));
    socket = ws;
    ws.addEventListener("open", () => {
      retryDelay = RECONNECT_MIN_MS;
      lastPongAt = Date.now();
      setState("open");
      sendHello();
      window.clearInterval(pingTimer);
      pingTimer = window.setInterval(() => {
        if (Date.now() - lastPongAt > PONG_LIMIT_MS) forceReconnect();
        else sendRaw("ping");
      }, PING_INTERVAL_MS);
    });
    ws.addEventListener("message", (event: MessageEvent<unknown>) => {
      if (event.data === "pong") {
        lastPongAt = Date.now();
        pongCount += 1;
        return;
      }
      if (typeof event.data !== "string") return;
      const message = parseServerMessage(event.data);
      if (message) messageListeners.forEach((listener) => listener(message));
    });
    ws.addEventListener("close", (event) => {
      if (socket !== ws) return;
      window.clearInterval(pingTimer);
      setState("closed");
      if (stopped || event.code === CLOSE_ROOM_FULL) return;
      scheduleRetry();
    });
  };

  document.addEventListener("visibilitychange", onVisibility);
  window.addEventListener("online", probe);
  window.addEventListener("pageshow", onVisibility);
  window.addEventListener("pagehide", onPageHide);
  void open();

  return {
    send,
    getState: () => state,
    dropConnection: () => socket?.close(CLOSE_DEBUG_DROP, "debug"),
    subscribe: (listener) => {
      messageListeners.add(listener);
      return () => messageListeners.delete(listener);
    },
    subscribeState: (listener) => {
      stateListeners.add(listener);
      return () => stateListeners.delete(listener);
    },
    close: () => {
      stopped = true;
      window.clearInterval(pingTimer);
      window.clearTimeout(retryTimer);
      window.clearTimeout(probeTimer);
      document.removeEventListener("visibilitychange", onVisibility);
      window.removeEventListener("online", probe);
      window.removeEventListener("pageshow", onVisibility);
      window.removeEventListener("pagehide", onPageHide);
      setState("closed");
      socket?.close(1000, "closed");
      socket = null;
      messageListeners.clear();
      stateListeners.clear();
    },
  };
};
