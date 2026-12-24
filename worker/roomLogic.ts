import type {
  ClientMessage,
  ErrorCode,
  Lang,
  PeerListItem,
  Role,
  RoomKind,
  ServerMessage,
} from "../shared/protocol";

export const CODE_TTL_MS = 60_000;
export const RESUME_GRACE_MS = 30_000;
export const MAX_PARENTS_PER_BABY = 3;
export const MAX_SOCKETS = 10;
export const MESSAGES_PER_MINUTE = 30;
export const CONNECTS_PER_MINUTE = 5;
const RATE_WINDOW_MS = 60_000;

export interface PendingCode {
  code: string;
  parentId: string;
  expiresAt: number;
}

export interface PeerState {
  id: string;
  role: Role;
  name: string;
  lang: Lang;
  visible: boolean;
  sessionWith: string[];
  pending: PendingCode | null;
}

export interface GraceEntry {
  peer: PeerState;
  until: number;
}

export interface RateState {
  windowStart: number;
  count: number;
  connectWindowStart: number;
  connectCount: number;
}

export interface RoomState {
  peers: Record<string, PeerState>;
  grace: Record<string, GraceEntry>;
  rate: Record<string, RateState>;
}

export interface Outgoing {
  to: string;
  message: ServerMessage;
}

export interface LogicResult {
  state: RoomState;
  out: Outgoing[];
}

interface Draft {
  s: RoomState;
  out: Outgoing[];
  dirty: boolean;
  now: number;
  makeCode: () => string;
}

type HelloMessage = Extract<ClientMessage, { t: "hello" }>;

export const emptyRoomState = (): RoomState => ({ peers: {}, grace: {}, rate: {} });

export const randomCode = (): string => {
  const limit = 4_294_960_000;
  const buffer = new Uint32Array(1);
  do {
    crypto.getRandomValues(buffer);
  } while ((buffer[0] ?? limit) >= limit);
  return String((buffer[0] ?? 0) % 10_000).padStart(4, "0");
};

const send = (draft: Draft, to: string, message: ServerMessage): void => {
  draft.out.push({ to, message });
};

const sendError = (draft: Draft, to: string, code: ErrorCode): void => send(draft, to, { t: "error", code });

const pruneDangling = (draft: Draft): void => {
  const { s } = draft;
  const known = (id: string): boolean => s.peers[id] !== undefined || s.grace[id] !== undefined;
  for (const peer of Object.values(s.peers)) {
    const kept = peer.sessionWith.filter(known);
    if (kept.length !== peer.sessionWith.length) {
      peer.sessionWith = kept;
      draft.dirty = true;
    }
    if (peer.pending && !known(peer.pending.parentId)) {
      send(draft, peer.id, { t: "cancelled", with: peer.pending.parentId });
      peer.pending = null;
      draft.dirty = true;
    }
  }
};

const open = (state: RoomState, now: number, makeCode: () => string = randomCode): Draft => {
  const draft: Draft = { s: structuredClone(state), out: [], dirty: false, now, makeCode };
  pruneDangling(draft);
  return draft;
};

const isBusy = (peer: PeerState): boolean =>
  peer.role === "baby" && (peer.sessionWith.length >= MAX_PARENTS_PER_BABY || peer.pending !== null);

export const peerList = (state: RoomState, forId: string): PeerListItem[] =>
  Object.values(state.peers)
    .filter((peer) => peer.id !== forId)
    .map((peer) => ({ id: peer.id, role: peer.role, name: peer.name, busy: isBusy(peer) }));

const broadcastPeers = (draft: Draft): void => {
  for (const id of Object.keys(draft.s.peers)) {
    send(draft, id, { t: "peers", list: peerList(draft.s, id) });
  }
};

const finish = (draft: Draft): LogicResult => {
  if (draft.dirty) broadcastPeers(draft);
  return { state: draft.s, out: draft.out };
};

const findPeer = (s: RoomState, id: string): PeerState | undefined => s.peers[id] ?? s.grace[id]?.peer;

const unlink = (s: RoomState, a: string, b: string): void => {
  for (const [from, to] of [
    [a, b],
    [b, a],
  ] as const) {
    const peer = findPeer(s, from);
    if (peer) peer.sessionWith = peer.sessionWith.filter((id) => id !== to);
  }
};

const cancelPendingInvolving = (draft: Draft, id: string): void => {
  const { s } = draft;
  for (const baby of Object.values(s.peers)) {
    if (baby.pending?.parentId === id) {
      baby.pending = null;
      send(draft, baby.id, { t: "cancelled", with: id });
      draft.dirty = true;
    }
  }
  const leaving = findPeer(s, id);
  if (leaving?.pending) {
    send(draft, leaving.pending.parentId, { t: "cancelled", with: id });
    leaving.pending = null;
    draft.dirty = true;
  }
};

const dropIdentity = (draft: Draft, id: string): void => {
  const { s } = draft;
  cancelPendingInvolving(draft, id);
  for (const peer of Object.values(s.peers)) {
    peer.sessionWith = peer.sessionWith.filter((other) => other !== id);
  }
  delete s.grace[id];
  delete s.peers[id];
  delete s.rate[id];
  draft.dirty = true;
};

const expireDue = (draft: Draft): void => {
  const { s, now } = draft;
  for (const baby of Object.values(s.peers)) {
    if (baby.pending && baby.pending.expiresAt <= now) {
      const parentId = baby.pending.parentId;
      baby.pending = null;
      send(draft, baby.id, { t: "expired", with: parentId });
      send(draft, parentId, { t: "expired", with: baby.id });
      draft.dirty = true;
    }
  }
  for (const [id, entry] of Object.entries(s.grace)) {
    if (entry.until <= now) dropIdentity(draft, id);
  }
};

const consumeRate = (draft: Draft, id: string, isConnect: boolean): ErrorCode | null => {
  const { now } = draft;
  const rate = draft.s.rate[id] ?? { windowStart: now, count: 0, connectWindowStart: now, connectCount: 0 };
  draft.s.rate[id] = rate;
  if (now - rate.windowStart >= RATE_WINDOW_MS) {
    rate.windowStart = now;
    rate.count = 0;
  }
  rate.count += 1;
  if (rate.count > MESSAGES_PER_MINUTE) return "rate_limited";
  if (!isConnect) return null;
  if (now - rate.connectWindowStart >= RATE_WINDOW_MS) {
    rate.connectWindowStart = now;
    rate.connectCount = 0;
  }
  rate.connectCount += 1;
  return rate.connectCount > CONNECTS_PER_MINUTE ? "rate_limited" : null;
};

export const nextDeadline = (state: RoomState): number | null => {
  const deadlines = [
    ...Object.values(state.peers).flatMap((peer) => (peer.pending ? [peer.pending.expiresAt] : [])),
    ...Object.values(state.grace).map((entry) => entry.until),
  ];
  return deadlines.length > 0 ? Math.min(...deadlines) : null;
};

export const handleHello = (state: RoomState, hello: HelloMessage, kind: RoomKind, now: number): LogicResult => {
  const draft = open(state, now);
  const { s } = draft;
  const previous = findPeer(s, hello.id);
  if (previous && previous.role !== hello.role) dropIdentity(draft, hello.id);
  const resumed = findPeer(s, hello.id);
  delete s.grace[hello.id];
  s.peers[hello.id] = {
    id: hello.id,
    role: hello.role,
    name: hello.name,
    lang: hello.lang,
    visible: hello.visible,
    sessionWith: resumed ? resumed.sessionWith.filter((id) => findPeer(s, id) !== undefined) : [],
    pending: resumed?.pending ?? null,
  };
  send(draft, hello.id, { t: "welcome", id: hello.id, room: kind });
  draft.dirty = true;
  expireDue(draft);
  return finish(draft);
};

const connect = (draft: Draft, sender: PeerState, to: string): void => {
  const { s, now } = draft;
  const baby = s.peers[to];
  if (sender.role !== "parent") return sendError(draft, sender.id, "bad_message");
  if (!baby || baby.role !== "baby") return sendError(draft, sender.id, "unknown_peer");
  if (sender.sessionWith.includes(baby.id)) return sendError(draft, sender.id, "bad_message");
  if (baby.sessionWith.length >= MAX_PARENTS_PER_BABY) return sendError(draft, sender.id, "baby_full");
  const parentBusy = Object.values(s.peers).some((peer) => peer.pending?.parentId === sender.id);
  if (baby.pending || parentBusy) return sendError(draft, sender.id, "pending_code");
  const expiresAt = now + CODE_TTL_MS;
  const code = draft.makeCode();
  baby.pending = { code, parentId: sender.id, expiresAt };
  send(draft, sender.id, { t: "code", code, with: baby.id, role: "baby", expiresAt });
  send(draft, baby.id, { t: "code", code, with: sender.id, role: "parent", expiresAt });
  draft.dirty = true;
};

const pendingFor = (draft: Draft, baby: PeerState, parentId: string): PendingCode | null => {
  if (baby.role !== "baby" || baby.pending?.parentId !== parentId) {
    sendError(draft, baby.id, "unknown_peer");
    return null;
  }
  return baby.pending;
};

const accept = (draft: Draft, baby: PeerState, parentId: string): void => {
  const parent = draft.s.peers[parentId];
  if (!pendingFor(draft, baby, parentId)) return;
  if (!parent) return sendError(draft, baby.id, "unknown_peer");
  baby.pending = null;
  if (!baby.sessionWith.includes(parentId)) baby.sessionWith.push(parentId);
  if (!parent.sessionWith.includes(baby.id)) parent.sessionWith.push(baby.id);
  send(draft, baby.id, { t: "accepted", with: parentId });
  send(draft, parentId, { t: "accepted", with: baby.id });
  draft.dirty = true;
};

const decline = (draft: Draft, baby: PeerState, parentId: string): void => {
  if (!pendingFor(draft, baby, parentId)) return;
  baby.pending = null;
  send(draft, parentId, { t: "declined", with: baby.id });
  draft.dirty = true;
};

const cancel = (draft: Draft, parent: PeerState, babyId: string): void => {
  const baby = draft.s.peers[babyId];
  if (!baby || baby.pending?.parentId !== parent.id) return sendError(draft, parent.id, "unknown_peer");
  baby.pending = null;
  send(draft, babyId, { t: "cancelled", with: parent.id });
  draft.dirty = true;
};

const relay = (draft: Draft, sender: PeerState, to: string, message: ServerMessage): void => {
  if (sender.sessionWith.includes(to) && draft.s.peers[to]) send(draft, to, message);
};

const endSession = (draft: Draft, sender: PeerState, other: string): void => {
  if (!sender.sessionWith.includes(other)) return;
  unlink(draft.s, sender.id, other);
  send(draft, other, { t: "peer-left", id: sender.id, clean: true });
  draft.dirty = true;
};

const leaveCleanly = (draft: Draft, sender: PeerState): void => {
  for (const partner of sender.sessionWith) {
    send(draft, partner, { t: "peer-left", id: sender.id, clean: true });
  }
  dropIdentity(draft, sender.id);
};

export const handleMessage = (
  state: RoomState,
  fromId: string,
  message: ClientMessage,
  now: number,
  makeCode?: () => string,
): LogicResult => {
  const draft = open(state, now, makeCode);
  expireDue(draft);
  const sender = draft.s.peers[fromId];
  if (!sender) return finish(draft);
  const limited = consumeRate(draft, fromId, message.t === "connect");
  if (limited) {
    sendError(draft, fromId, limited);
    return finish(draft);
  }
  switch (message.t) {
    case "connect":
      connect(draft, sender, message.to);
      break;
    case "accept":
      accept(draft, sender, message.from);
      break;
    case "decline":
      decline(draft, sender, message.from);
      break;
    case "cancel":
      cancel(draft, sender, message.to);
      break;
    case "offer":
      relay(draft, sender, message.to, {
        t: "offer",
        from: fromId,
        sdp: message.sdp,
        ...(message.restart === undefined ? {} : { restart: message.restart }),
      });
      break;
    case "answer":
      relay(draft, sender, message.to, { t: "answer", from: fromId, sdp: message.sdp });
      break;
    case "visibility":
      sender.visible = message.visible;
      break;
    case "end":
      endSession(draft, sender, message.with);
      break;
    case "bye":
      leaveCleanly(draft, sender);
      break;
    default:
      break;
  }
  return finish(draft);
};

export const handleInvalid = (state: RoomState, fromId: string, code: ErrorCode, now: number): LogicResult => {
  const draft = open(state, now);
  expireDue(draft);
  if (draft.s.peers[fromId]) sendError(draft, fromId, consumeRate(draft, fromId, false) ?? code);
  return finish(draft);
};

export const handleClose = (state: RoomState, id: string, now: number): LogicResult => {
  const draft = open(state, now);
  expireDue(draft);
  const peer = draft.s.peers[id];
  if (!peer) return finish(draft);
  delete draft.s.peers[id];
  draft.s.grace[id] = { peer, until: now + RESUME_GRACE_MS };
  for (const partner of peer.sessionWith) {
    send(draft, partner, { t: "peer-left", id, clean: false });
  }
  draft.dirty = true;
  return finish(draft);
};

export const handleTick = (state: RoomState, now: number): LogicResult => {
  const draft = open(state, now);
  expireDue(draft);
  return finish(draft);
};
