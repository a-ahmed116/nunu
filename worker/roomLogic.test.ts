import type { ClientMessage, ServerMessage } from "../shared/protocol";
import {
  CODE_TTL_MS,
  RESUME_GRACE_MS,
  STALE_MS,
  emptyRoomState,
  handleClose,
  handleHello,
  handleInvalid,
  handleMessage,
  handleTick,
  isStale,
  nextDeadline,
  notifyBackgroundParents,
  CLAIM_TTL_MS,
  type LogicResult,
  type Outgoing,
  type RoomState,
} from "./roomLogic";

const BABY = "00000000-0000-4000-8000-00000000000b";
const PARENT = "00000000-0000-4000-8000-0000000000a1";
const PARENT_2 = "00000000-0000-4000-8000-0000000000a2";
const PARENT_3 = "00000000-0000-4000-8000-0000000000a3";
const PARENT_4 = "00000000-0000-4000-8000-0000000000a4";
const T0 = 1_000_000;

const join = (state: RoomState, id: string, role: "baby" | "parent", now = T0, resume?: string[], visible = true): LogicResult =>
  handleHello(
    state,
    { t: "hello", id, role, name: `${role}-${id.slice(-2)}`, lang: "en", visible, ...(resume ? { resume } : {}) },
    "net",
    now,
  );

const send = (state: RoomState, from: string, message: ClientMessage, now = T0): LogicResult =>
  handleMessage(state, from, message, now, () => "0427");

const room = (...members: Array<[string, "baby" | "parent"]>): RoomState =>
  members.reduce((state, [id, role]) => join(state, id, role).state, emptyRoomState());

const messagesTo = (out: Outgoing[], to: string, type?: ServerMessage["t"]): ServerMessage[] =>
  out.filter((o) => o.to === to && (!type || o.message.t === type)).map((o) => o.message);

const connected = (): RoomState => {
  const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
  return send(asked.state, BABY, { t: "accept", from: PARENT }).state;
};

describe("peers list", () => {
  it("sends each phone the list minus itself and marks busy babies", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"]);
    const result = join(state, PARENT_2, "parent");
    const forParent2 = messagesTo(result.out, PARENT_2, "peers")[0];
    expect(forParent2).toMatchObject({ t: "peers" });
    if (forParent2?.t !== "peers") throw new Error("expected peers");
    expect(forParent2.list.map((p) => p.id).sort()).toEqual([BABY, PARENT].sort());
    const forBaby = messagesTo(result.out, BABY, "peers")[0];
    if (forBaby?.t !== "peers") throw new Error("expected peers");
    expect(forBaby.list.map((p) => p.id)).not.toContain(BABY);

    const asked = send(state, PARENT, { t: "connect", to: BABY });
    const afterConnect = messagesTo(asked.out, PARENT, "peers")[0];
    if (afterConnect?.t !== "peers") throw new Error("expected peers");
    expect(afterConnect.list.find((p) => p.id === BABY)?.busy).toBe(true);
  });

  it("marks a hidden baby away and re-sends the list to parents when its visibility changes", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"]);
    const hidden = send(state, BABY, { t: "visibility", visible: false });
    const hiddenList = messagesTo(hidden.out, PARENT, "peers")[0];
    if (hiddenList?.t !== "peers") throw new Error("expected peers");
    expect(hiddenList.list.find((p) => p.id === BABY)).toMatchObject({ away: true, busy: false });

    const shown = send(hidden.state, BABY, { t: "visibility", visible: true });
    const shownList = messagesTo(shown.out, PARENT, "peers")[0];
    if (shownList?.t !== "peers") throw new Error("expected peers");
    expect(shownList.list.find((p) => p.id === BABY)?.away).toBe(false);
    expect(send(shown.state, BABY, { t: "visibility", visible: true }).out).toEqual([]);
  });

  it("does not mark a hidden baby away while it is in a session", () => {
    const hidden = send(connected(), BABY, { t: "visibility", visible: false });
    const list = messagesTo(hidden.out, PARENT, "peers")[0];
    if (list?.t !== "peers") throw new Error("expected peers");
    expect(list.list.find((p) => p.id === BABY)?.away).toBe(false);
  });

  it("welcomes the joining phone", () => {
    const result = join(emptyRoomState(), BABY, "baby");
    expect(messagesTo(result.out, BABY, "welcome")).toEqual([{ t: "welcome", id: BABY, room: "net" }]);
  });
});

describe("connection flow", () => {
  it("connect creates one code for both, accept links the pair and notifies both", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    expect(messagesTo(asked.out, PARENT, "code")).toEqual([
      { t: "code", code: "0427", with: BABY, role: "baby", expiresAt: T0 + CODE_TTL_MS },
    ]);
    expect(messagesTo(asked.out, BABY, "code")).toEqual([
      { t: "code", code: "0427", with: PARENT, role: "parent", expiresAt: T0 + CODE_TTL_MS },
    ]);
    const accepted = send(asked.state, BABY, { t: "accept", from: PARENT }, T0 + 5000);
    expect(messagesTo(accepted.out, PARENT, "accepted")).toEqual([{ t: "accepted", with: BABY }]);
    expect(messagesTo(accepted.out, BABY, "accepted")).toEqual([{ t: "accepted", with: PARENT }]);
    expect(accepted.state.peers[BABY]?.sessionWith).toEqual([PARENT]);
    expect(accepted.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(accepted.state.peers[BABY]?.pending).toBeNull();
  });

  it("decline clears the code and tells the parent", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    const declined = send(asked.state, BABY, { t: "decline", from: PARENT });
    expect(messagesTo(declined.out, PARENT, "declined")).toEqual([{ t: "declined", with: BABY }]);
    expect(declined.state.peers[BABY]?.pending).toBeNull();
    expect(declined.state.peers[BABY]?.sessionWith).toEqual([]);
  });

  it("declines a connect to an away baby at once without a pending request", () => {
    const state = join(room([PARENT, "parent"]), BABY, "baby", T0, undefined, false).state;
    const asked = send(state, PARENT, { t: "connect", to: BABY });
    expect(messagesTo(asked.out, PARENT)).toEqual([{ t: "declined", with: BABY, reason: "away" }]);
    expect(messagesTo(asked.out, BABY)).toEqual([]);
    expect(asked.state.peers[BABY]?.pending).toBeNull();
  });

  it("cancel withdraws the request", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    const cancelled = send(asked.state, PARENT, { t: "cancel", to: BABY });
    expect(messagesTo(cancelled.out, BABY, "cancelled")).toEqual([{ t: "cancelled", with: PARENT }]);
    expect(cancelled.state.peers[BABY]?.pending).toBeNull();
  });

  it("accept only works for the pending code of that parent", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"]);
    const asked = send(state, PARENT, { t: "connect", to: BABY });
    const wrong = send(asked.state, BABY, { t: "accept", from: PARENT_2 });
    expect(messagesTo(wrong.out, BABY, "error")).toEqual([{ t: "error", code: "unknown_peer" }]);
    expect(wrong.state.peers[BABY]?.sessionWith).toEqual([]);
  });

  it("expires lazily on the next message and tells both phones", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    const late = send(asked.state, BABY, { t: "accept", from: PARENT }, T0 + CODE_TTL_MS + 1);
    expect(messagesTo(late.out, BABY, "expired")).toEqual([{ t: "expired", with: PARENT }]);
    expect(messagesTo(late.out, PARENT, "expired")).toEqual([{ t: "expired", with: BABY }]);
    expect(messagesTo(late.out, PARENT, "accepted")).toEqual([]);
    expect(late.state.peers[BABY]?.sessionWith).toEqual([]);
  });

  it("expires on a tick for an idle room and exposes the deadline", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    expect(nextDeadline(asked.state)).toBe(T0 + CODE_TTL_MS);
    expect(handleTick(asked.state, T0 + 10).out).toEqual([]);
    const tick = handleTick(asked.state, T0 + CODE_TTL_MS);
    expect(messagesTo(tick.out, BABY, "expired")).toHaveLength(1);
    expect(messagesTo(tick.out, PARENT, "expired")).toHaveLength(1);
    expect(nextDeadline(tick.state)).toBeNull();
  });

  it("allows one pending code per baby", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"]);
    const first = send(state, PARENT, { t: "connect", to: BABY });
    const second = send(first.state, PARENT_2, { t: "connect", to: BABY });
    expect(messagesTo(second.out, PARENT_2, "error")).toEqual([{ t: "error", code: "pending_code" }]);
    expect(second.state.peers[BABY]?.pending?.parentId).toBe(PARENT);
  });

  it("refuses a fourth parent with baby_full", () => {
    let state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"], [PARENT_3, "parent"], [PARENT_4, "parent"]);
    for (const parent of [PARENT, PARENT_2, PARENT_3]) {
      const asked = send(state, parent, { t: "connect", to: BABY });
      state = send(asked.state, BABY, { t: "accept", from: parent }).state;
    }
    const fourth = send(state, PARENT_4, { t: "connect", to: BABY });
    expect(messagesTo(fourth.out, PARENT_4, "error")).toEqual([{ t: "error", code: "baby_full" }]);
    const refreshed = join(state, PARENT_4, "parent");
    const peers = messagesTo(refreshed.out, PARENT_4, "peers")[0];
    if (peers?.t !== "peers") throw new Error("expected peers");
    expect(peers.list.find((p) => p.id === BABY)?.busy).toBe(true);
  });

  it("rejects unknown targets and non-parent connects", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"]);
    const unknown = send(state, PARENT, { t: "connect", to: PARENT_2 });
    expect(messagesTo(unknown.out, PARENT, "error")).toEqual([{ t: "error", code: "unknown_peer" }]);
    const babyConnect = send(state, BABY, { t: "connect", to: PARENT });
    expect(messagesTo(babyConnect.out, BABY, "error")).toEqual([{ t: "error", code: "bad_message" }]);
  });
});

describe("signalling relay", () => {
  it("relays offer and answer only inside a session", () => {
    const state = connected();
    const offer = send(state, PARENT, { t: "offer", to: BABY, sdp: "v=0", restart: true });
    expect(messagesTo(offer.out, BABY, "offer")).toEqual([{ t: "offer", from: PARENT, sdp: "v=0", restart: true }]);
    const answer = send(state, BABY, { t: "answer", to: PARENT, sdp: "v=1" });
    expect(messagesTo(answer.out, PARENT, "answer")).toEqual([{ t: "answer", from: BABY, sdp: "v=1" }]);

    const stranger = join(state, PARENT_2, "parent").state;
    const dropped = send(stranger, PARENT_2, { t: "offer", to: BABY, sdp: "v=0" });
    expect(messagesTo(dropped.out, BABY)).toEqual([]);
  });

  it("drops messages that are not valid for the sender", () => {
    const state = room([BABY, "baby"], [PARENT, "parent"]);
    const result = send(state, PARENT, { t: "alert", kind: "cry" });
    expect(result.out).toEqual([]);
    expect(send(state, PARENT_2, { t: "bye" }).out).toEqual([]);
  });

  it("answers invalid input with an error", () => {
    const state = room([BABY, "baby"]);
    expect(handleInvalid(state, BABY, "bad_message", T0).out).toEqual([
      { to: BABY, message: { t: "error", code: "bad_message" } },
    ]);
  });
});

describe("rate limiting", () => {
  it("drops messages over 30 a minute and recovers in the next minute", () => {
    let state = room([BABY, "baby"]);
    let last: LogicResult = { state, out: [] };
    for (let i = 0; i < 31; i += 1) {
      last = send(state, BABY, { t: "visibility", visible: true });
      state = last.state;
    }
    expect(messagesTo(last.out, BABY, "error")).toEqual([{ t: "error", code: "rate_limited" }]);
    const later = send(state, BABY, { t: "visibility", visible: false }, T0 + 61_000);
    expect(messagesTo(later.out, BABY, "error")).toEqual([]);
    expect(later.state.peers[BABY]?.visible).toBe(false);
  });

  it("limits connect requests to 5 a minute", () => {
    let state = room([BABY, "baby"], [PARENT, "parent"]);
    let result: LogicResult = { state, out: [] };
    for (let i = 0; i < 6; i += 1) {
      const asked = send(state, PARENT, { t: "connect", to: BABY });
      state = send(asked.state, BABY, { t: "decline", from: PARENT }).state;
      result = asked;
    }
    expect(messagesTo(result.out, PARENT, "error")).toEqual([{ t: "error", code: "rate_limited" }]);
  });
});

describe("lost memory", () => {
  it("prunes session references to phones that are neither live nor remembered as lost", () => {
    const state = connected();
    const orphaned: RoomState = { ...state, peers: { [BABY]: state.peers[BABY]! } };
    const tick = handleTick(orphaned, T0 + 1);
    expect(tick.state.peers[BABY]?.sessionWith).toEqual([]);
  });
});

describe("leaving", () => {
  it("bye removes the phone and tells its partners cleanly", () => {
    const left = send(connected(), PARENT, { t: "bye" });
    expect(messagesTo(left.out, BABY, "peer-left")).toEqual([{ t: "peer-left", id: PARENT, clean: true }]);
    expect(left.state.peers[PARENT]).toBeUndefined();
    expect(left.state.peers[BABY]?.sessionWith).toEqual([]);
  });

  it("bye from a baby with a pending request cancels it for the parent", () => {
    const asked = send(room([BABY, "baby"], [PARENT, "parent"]), PARENT, { t: "connect", to: BABY });
    const left = send(asked.state, BABY, { t: "bye" });
    expect(messagesTo(left.out, PARENT, "cancelled")).toEqual([{ t: "cancelled", with: BABY }]);
  });

  it("end removes only that pair and notifies the other phone", () => {
    const ended = send(connected(), BABY, { t: "end", with: PARENT });
    expect(messagesTo(ended.out, PARENT, "peer-left")).toEqual([{ t: "peer-left", id: BABY, clean: true }]);
    expect(ended.state.peers[BABY]?.sessionWith).toEqual([]);
    expect(ended.state.peers[PARENT]?.sessionWith).toEqual([]);
    expect(ended.state.peers[PARENT]).toBeDefined();
  });

  it("an unclean close notifies partners with clean false and remembers the lost phone on the partner", () => {
    const closed = handleClose(connected(), PARENT, T0 + 100);
    expect(messagesTo(closed.out, BABY, "peer-left")).toEqual([{ t: "peer-left", id: PARENT, clean: false }]);
    expect(closed.state.peers[PARENT]).toBeUndefined();
    expect(closed.state.peers[BABY]?.sessionWith).toEqual([PARENT]);
    expect(closed.state.peers[BABY]?.lost).toEqual({ [PARENT]: T0 + 100 });
    expect(nextDeadline(closed.state)).toBe(T0 + 100 + RESUME_GRACE_MS);
    const listForBaby = messagesTo(closed.out, BABY, "peers")[0];
    if (listForBaby?.t !== "peers") throw new Error("expected peers");
    expect(listForBaby.list).toEqual([]);
  });

  it("the same clientId reconnecting within 30 s restores the pair and tells both sides", () => {
    const closed = handleClose(connected(), PARENT, T0 + 100);
    const back = join(closed.state, PARENT, "parent", T0 + 10_000);
    expect(back.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(back.state.peers[BABY]?.lost).toEqual({});
    expect(messagesTo(back.out, PARENT, "accepted")).toEqual([{ t: "accepted", with: BABY }]);
    expect(messagesTo(back.out, BABY, "accepted")).toEqual([{ t: "accepted", with: PARENT }]);
    const offer = send(back.state, PARENT, { t: "offer", to: BABY, sdp: "v=0" }, T0 + 10_100);
    expect(messagesTo(offer.out, BABY, "offer")).toHaveLength(1);
  });

  it("a baby that drops uncleanly is restored the same way from the parent's memory", () => {
    const closed = handleClose(connected(), BABY, T0 + 100);
    expect(messagesTo(closed.out, PARENT, "peer-left")).toEqual([{ t: "peer-left", id: BABY, clean: false }]);
    const back = join(closed.state, BABY, "baby", T0 + 5000);
    expect(back.state.peers[BABY]?.sessionWith).toEqual([PARENT]);
    expect(messagesTo(back.out, PARENT, "accepted")).toEqual([{ t: "accepted", with: BABY }]);
  });

  it("restores the pair after a simulated hibernation that keeps only attachments", () => {
    const closed = handleClose(connected(), PARENT, T0 + 100);
    const fromAttachments: RoomState = { peers: JSON.parse(JSON.stringify(closed.state.peers)), rate: {} };
    const back = join(fromAttachments, PARENT, "parent", T0 + 20_000);
    expect(back.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(messagesTo(back.out, BABY, "accepted")).toEqual([{ t: "accepted", with: PARENT }]);
  });

  it("does not restore after 30 s and prunes the entry lazily on the next event", () => {
    const closed = handleClose(connected(), PARENT, T0);
    const late = join(closed.state, PARENT, "parent", T0 + RESUME_GRACE_MS + 1);
    expect(late.state.peers[PARENT]?.sessionWith).toEqual([]);
    expect(messagesTo(late.out, PARENT, "accepted")).toEqual([]);
    expect(late.state.peers[BABY]?.sessionWith).toEqual([]);
    expect(late.state.peers[BABY]?.lost).toEqual({});
  });

  it("does not show a baby busy because of a lost parent", () => {
    let state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"], [PARENT_3, "parent"], [PARENT_4, "parent"]);
    for (const parent of [PARENT, PARENT_2, PARENT_3]) {
      const asked = send(state, parent, { t: "connect", to: BABY });
      state = send(asked.state, BABY, { t: "accept", from: parent }).state;
    }
    expect(send(state, PARENT_4, { t: "connect", to: BABY }).out.map((o) => o.message)).toContainEqual({
      t: "error",
      code: "baby_full",
    });
    const closed = handleClose(state, PARENT_3, T0 + 10);
    const list = messagesTo(closed.out, PARENT_4, "peers")[0];
    if (list?.t !== "peers") throw new Error("expected peers");
    expect(list.list.find((p) => p.id === BABY)?.busy).toBe(false);
    const asked = send(closed.state, PARENT_4, { t: "connect", to: BABY }, T0 + 20);
    expect(messagesTo(asked.out, PARENT_4, "code")).toHaveLength(1);
  });

  it("a reconnect while the old socket is still live replaces it and keeps the session", () => {
    const again = join(connected(), PARENT, "parent", T0 + 1000);
    expect(again.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(messagesTo(again.out, BABY, "peer-left")).toEqual([]);
  });

  it("forgets the lost phone on the room alarm after 30 s", () => {
    const closed = handleClose(connected(), PARENT, T0);
    const tick = handleTick(closed.state, T0 + RESUME_GRACE_MS);
    expect(tick.state.peers[BABY]?.sessionWith).toEqual([]);
    expect(tick.state.peers[BABY]?.lost).toEqual({});
    expect(nextDeadline(tick.state)).toBeNull();
    const back = join(tick.state, PARENT, "parent", T0 + RESUME_GRACE_MS + 1);
    expect(back.state.peers[PARENT]?.sessionWith).toEqual([]);
  });

  it("ending a session with a lost partner forgets it", () => {
    const closed = handleClose(connected(), PARENT, T0);
    const ended = send(closed.state, BABY, { t: "end", with: PARENT }, T0 + 1000);
    expect(ended.state.peers[BABY]?.sessionWith).toEqual([]);
    expect(ended.state.peers[BABY]?.lost).toEqual({});
  });
});

describe("mutual resume after a shared drop", () => {
  const hasAccepted = (out: Outgoing[], to: string, partner: string): boolean =>
    messagesTo(out, to, "accepted").some((m) => m.t === "accepted" && m.with === partner);

  it("does nothing for a one-sided claim", () => {
    const first = join(emptyRoomState(), PARENT, "parent", T0, [BABY]);
    expect(first.state.peers[PARENT]?.claims[BABY]).toBe(T0);
    expect(messagesTo(first.out, PARENT, "accepted")).toEqual([]);
    const second = join(first.state, BABY, "baby", T0 + 1000);
    expect(messagesTo(second.out, BABY, "accepted")).toEqual([]);
    expect(second.state.peers[BABY]?.sessionWith).toEqual([]);
    expect(second.state.peers[PARENT]?.sessionWith).toEqual([]);
  });

  it("restores the pair when both sides claimed each other", () => {
    const first = join(emptyRoomState(), PARENT, "parent", T0, [BABY]);
    const second = join(first.state, BABY, "baby", T0 + 5000, [PARENT]);
    expect(hasAccepted(second.out, BABY, PARENT)).toBe(true);
    expect(hasAccepted(second.out, PARENT, BABY)).toBe(true);
    expect(second.state.peers[BABY]?.sessionWith).toEqual([PARENT]);
    expect(second.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(second.state.peers[PARENT]?.claims).toEqual({});
    expect(second.state.peers[BABY]?.claims).toEqual({});
    const relayed = send(second.state, BABY, { t: "alert", kind: "fault", fault: "camera" }, T0 + 6000);
    expect(messagesTo(relayed.out, PARENT, "alert")).toHaveLength(1);
  });

  it("ignores a stale claim", () => {
    const first = join(emptyRoomState(), PARENT, "parent", T0, [BABY]);
    const second = join(first.state, BABY, "baby", T0 + CLAIM_TTL_MS, [PARENT]);
    expect(messagesTo(second.out, BABY, "accepted")).toEqual([]);
    expect(second.state.peers[PARENT]?.sessionWith).toEqual([]);
    expect(second.state.peers[PARENT]?.claims).toEqual({});
  });

  it("never pairs two parents or two babies", () => {
    const first = join(emptyRoomState(), PARENT, "parent", T0, [PARENT_2]);
    const second = join(first.state, PARENT_2, "parent", T0 + 1000, [PARENT]);
    expect(messagesTo(second.out, PARENT_2, "accepted")).toEqual([]);
    expect(second.state.peers[PARENT]?.sessionWith).toEqual([]);
    expect(second.state.peers[PARENT_2]?.sessionWith).toEqual([]);
  });

  it("does not restore a peer that is not in this room", () => {
    const result = join(emptyRoomState(), PARENT, "parent", T0, [BABY]);
    expect(result.state.peers[BABY]).toBeUndefined();
    expect(result.state.peers[PARENT]?.sessionWith).toEqual([]);
  });

  it("does not restore past the parent limit of a baby", () => {
    let state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"], [PARENT_3, "parent"], [PARENT_4, "parent"]);
    for (const parent of [PARENT, PARENT_2, PARENT_3]) {
      state = send(send(state, parent, { t: "connect", to: BABY }).state, BABY, { t: "accept", from: parent }).state;
    }
    const first = join(state, PARENT_4, "parent", T0, [BABY]);
    const second = join(first.state, BABY, "baby", T0 + 1000, [PARENT_4]);
    expect(second.state.peers[BABY]?.sessionWith).not.toContain(PARENT_4);
  });
});

describe("baby alerts", () => {
  it("relays a baby alert to its session parents only", () => {
    const withOutsider = join(connected(), PARENT_2, "parent").state;
    const result = send(withOutsider, BABY, { t: "alert", kind: "fault", fault: "screen_off" }, T0 + 1234);
    expect(messagesTo(result.out, PARENT, "alert")).toEqual([
      { t: "alert", from: BABY, kind: "fault", fault: "screen_off", at: T0 + 1234 },
    ]);
    expect(messagesTo(result.out, PARENT_2, "alert")).toEqual([]);
  });

  it("ignores alerts from a parent", () => {
    const result = send(connected(), PARENT, { t: "alert", kind: "fault", fault: "lost" });
    expect(messagesTo(result.out, BABY, "alert")).toEqual([]);
  });

  it("is limited like every other message", () => {
    let state = connected();
    let last: LogicResult | null = null;
    for (let i = 0; i < 31; i += 1) {
      last = send(state, BABY, { t: "alert", kind: "fault", fault: "camera" });
      state = last.state;
    }
    expect(messagesTo(last?.out ?? [], BABY, "error")).toEqual([{ t: "error", code: "rate_limited" }]);
    expect(messagesTo(last?.out ?? [], PARENT, "alert")).toEqual([]);
  });

  it("lists the hidden and lost parents that a push would reach", () => {
    let state = room([BABY, "baby"], [PARENT, "parent"], [PARENT_2, "parent"], [PARENT_3, "parent"]);
    for (const parent of [PARENT, PARENT_2, PARENT_3]) {
      state = send(send(state, parent, { t: "connect", to: BABY }).state, BABY, { t: "accept", from: parent }).state;
    }
    state = send(state, PARENT_2, { t: "visibility", visible: false }).state;
    state = handleClose(state, PARENT_3, T0 + 1000).state;
    const baby = state.peers[BABY];
    if (!baby) throw new Error("baby missing");
    expect(notifyBackgroundParents(state, baby).sort()).toEqual([PARENT_2, PARENT_3].sort());
  });
});

describe("isStale", () => {
  const start = 100_000;

  it("keeps a socket whose last ping is within the limit, however old the connection", () => {
    expect(isStale(start, 0, start + STALE_MS)).toBe(false);
  });

  it("flags a socket whose last ping is older than the limit", () => {
    expect(isStale(start, 0, start + STALE_MS + 1)).toBe(true);
  });

  it("judges a never-pinged socket by its connect time", () => {
    expect(isStale(null, start, start + STALE_MS)).toBe(false);
    expect(isStale(null, start, start + STALE_MS + 1)).toBe(true);
  });
});
