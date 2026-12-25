import { DurableObject } from "cloudflare:workers";
import {
  MAX_MESSAGE_BYTES,
  parseClientMessage,
  type ErrorCode,
  type RoomKind,
  type ServerMessage,
} from "../shared/protocol";
import {
  MAX_SOCKETS,
  emptyRoomState,
  handleClose,
  handleHello,
  handleInvalid,
  handleMessage,
  handleTick,
  isStale,
  STALE_MS,
  nextDeadline,
  type LogicResult,
  type PeerState,
  type RateState,
  type RoomState,
} from "./roomLogic";

const ROOM_KIND_HEADER = "x-nunu-room-kind";
const CLOSE_ROOM_FULL = 4001;
const CLOSE_REPLACED = 4000;
const CLOSE_STALE = 4004;

interface SocketAttachment {
  kind: RoomKind;
  peer: PeerState | null;
  connectedAt: number;
}

interface Registry {
  state: RoomState;
  sockets: Map<string, WebSocket>;
  kinds: Map<string, RoomKind>;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

const readAttachment = (socket: WebSocket): SocketAttachment | null => {
  const value: unknown = socket.deserializeAttachment();
  if (!isRecord(value) || (value.kind !== "net" && value.kind !== "qr")) return null;
  const connectedAt = typeof value.connectedAt === "number" ? value.connectedAt : Date.now();
  if (!isRecord(value.peer)) return { kind: value.kind, peer: null, connectedAt };
  const stored = value.peer as unknown as PeerState;
  const lost = isRecord(stored.lost) ? stored.lost : {};
  const claims = isRecord(stored.claims) ? stored.claims : {};
  return { kind: value.kind, peer: { ...stored, lost, claims }, connectedAt };
};

const trySend = (socket: WebSocket, message: ServerMessage): void => {
  try {
    socket.send(JSON.stringify(message));
  } catch {
    return;
  }
};

const tryClose = (socket: WebSocket, code: number, reason: string): void => {
  try {
    socket.close(code, reason);
  } catch {
    return;
  }
};

export class Room extends DurableObject<Env> {
  private rate: Record<string, RateState> = {};

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  async fetch(request: Request): Promise<Response> {
    if (request.headers.get("upgrade")?.toLowerCase() !== "websocket") {
      return new Response("Expected a WebSocket upgrade", { status: 426 });
    }
    const kind: RoomKind = request.headers.get(ROOM_KIND_HEADER) === "qr" ? "qr" : "net";
    const { 0: client, 1: server } = new WebSocketPair();
    this.ctx.acceptWebSocket(server);
    if (this.ctx.getWebSockets().length > MAX_SOCKETS) {
      trySend(server, { t: "error", code: "room_full" });
      tryClose(server, CLOSE_ROOM_FULL, "room_full");
    } else {
      server.serializeAttachment({ kind, peer: null, connectedAt: Date.now() } satisfies SocketAttachment);
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(socket: WebSocket, message: string | ArrayBuffer): Promise<void> {
    await this.sweepStale(socket);
    const attachment = readAttachment(socket);
    if (!attachment) return;
    const now = Date.now();
    const registry = this.load();
    const own = attachment.peer;
    const size = typeof message === "string" ? message.length : message.byteLength;
    const parsed =
      typeof message === "string" && size <= MAX_MESSAGE_BYTES ? parseClientMessage(message) : null;

    if (parsed?.t === "hello") {
      if (own && own.id !== parsed.id) {
        trySend(socket, { t: "error", code: "bad_message" });
        return;
      }
      const result = handleHello(registry.state, parsed, attachment.kind, now);
      for (const [id, other] of registry.sockets) {
        if (id === parsed.id && other !== socket) {
          other.serializeAttachment({ ...attachment, peer: null } satisfies SocketAttachment);
          tryClose(other, CLOSE_REPLACED, "replaced");
        }
      }
      registry.sockets.set(parsed.id, socket);
      registry.kinds.set(parsed.id, attachment.kind);
      await this.apply(registry, result);
      return;
    }

    if (!own) {
      trySend(socket, { t: "error", code: "bad_message" });
      return;
    }

    if (!parsed) {
      const code: ErrorCode = size > MAX_MESSAGE_BYTES ? "too_large" : "bad_message";
      await this.apply(registry, handleInvalid(registry.state, own.id, code, now));
      return;
    }

    await this.apply(registry, handleMessage(registry.state, own.id, parsed, now));
    if (parsed.t === "bye") {
      socket.serializeAttachment({ ...attachment, peer: null } satisfies SocketAttachment);
      tryClose(socket, 1000, "bye");
    }
  }

  async webSocketClose(socket: WebSocket, code: number, reason: string): Promise<void> {
    await this.dropSocket(socket);
    tryClose(socket, code === 1005 || code === 1006 ? 1000 : code, reason);
  }

  async webSocketError(socket: WebSocket): Promise<void> {
    await this.dropSocket(socket);
  }

  async alarm(): Promise<void> {
    await this.sweepStale();
    const registry = this.load();
    await this.apply(registry, handleTick(registry.state, Date.now()));
  }

  private async sweepStale(sender?: WebSocket): Promise<void> {
    const now = Date.now();
    for (const socket of this.ctx.getWebSockets()) {
      const attachment = readAttachment(socket);
      if (socket === sender || !attachment?.peer) continue;
      const pingedAt = this.ctx.getWebSocketAutoResponseTimestamp(socket)?.getTime() ?? null;
      if (!isStale(pingedAt, attachment.connectedAt, now)) continue;
      await this.dropSocket(socket);
      tryClose(socket, CLOSE_STALE, "stale");
    }
  }

  private async dropSocket(socket: WebSocket): Promise<void> {
    const attachment = readAttachment(socket);
    if (!attachment?.peer) return;
    const registry = this.load();
    registry.state.peers[attachment.peer.id] ??= attachment.peer;
    const result = handleClose(registry.state, attachment.peer.id, Date.now());
    socket.serializeAttachment({ ...attachment, peer: null } satisfies SocketAttachment);
    registry.sockets.delete(attachment.peer.id);
    await this.apply(registry, result);
  }

  private load(): Registry {
    const state: RoomState = { ...emptyRoomState(), rate: this.rate };
    const sockets = new Map<string, WebSocket>();
    const kinds = new Map<string, RoomKind>();
    for (const socket of this.ctx.getWebSockets()) {
      const attachment = readAttachment(socket);
      if (!attachment?.peer) continue;
      state.peers[attachment.peer.id] = attachment.peer;
      sockets.set(attachment.peer.id, socket);
      kinds.set(attachment.peer.id, attachment.kind);
    }
    return { state, sockets, kinds };
  }

  private async apply(registry: Registry, result: LogicResult): Promise<void> {
    const { sockets, kinds, state: before } = registry;
    this.rate = result.state.rate;
    for (const [id, peer] of Object.entries(result.state.peers)) {
      const socket = sockets.get(id);
      const kind = kinds.get(id);
      if (!socket || !kind) continue;
      if (JSON.stringify(before.peers[id]) !== JSON.stringify(peer)) {
        const connectedAt = readAttachment(socket)?.connectedAt ?? Date.now();
        socket.serializeAttachment({ kind, peer, connectedAt } satisfies SocketAttachment);
      }
    }
    for (const { to, message } of result.out) {
      const socket = sockets.get(to);
      if (socket) trySend(socket, message);
    }
    const sweepAt = Object.keys(result.state.peers).length > 0 ? Date.now() + STALE_MS : null;
    const deadlines = [nextDeadline(result.state), sweepAt].filter((deadline) => deadline !== null);
    await this.scheduleAlarm(deadlines.length > 0 ? Math.min(...deadlines) : null);
  }

  private async scheduleAlarm(deadline: number | null): Promise<void> {
    if (deadline === null) return;
    const current = await this.ctx.storage.getAlarm();
    if (current === null || current > deadline || current <= Date.now()) {
      await this.ctx.storage.setAlarm(Math.max(deadline, Date.now() + 1));
    }
  }
}
