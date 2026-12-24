import type { ClientMessage, ServerMessage } from "../shared/protocol";
import {
  CODE_TTL_MS,
  RESUME_GRACE_MS,
  emptyRoomState,
  handleClose,
  handleHello,
  handleInvalid,
  handleMessage,
  handleTick,
  nextDeadline,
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

const join = (state: RoomState, id: string, role: "baby" | "parent", now = T0): LogicResult =>
  handleHello(state, { t: "hello", id, role, name: `${role}-${id.slice(-2)}`, lang: "en", visible: true }, "net", now);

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

describe("lost grace memory", () => {
  it("prunes session references to phones that are neither live nor in grace", () => {
    const state = connected();
    const lost: RoomState = { ...state, peers: { [BABY]: state.peers[BABY]! } };
    const tick = handleTick(lost, T0 + 1);
    expect(tick.state.peers[BABY]?.sessionWith).toEqual([]);
  });
});

describe("leaving", () => {
  it("bye removes the phone and tells its partners cleanly", () => {
    const left = send(connected(), PARENT, { t: "bye" });
    expect(messagesTo(left.out, BABY, "peer-left")).toEqual([{ t: "peer-left", id: PARENT, clean: true }]);
    expect(left.state.peers[PARENT]).toBeUndefined();
    expect(left.state.grace[PARENT]).toBeUndefined();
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

  it("an unclean close notifies partners with clean false and keeps the session for 30 s", () => {
    const closed = handleClose(connected(), PARENT, T0 + 100);
    expect(messagesTo(closed.out, BABY, "peer-left")).toEqual([{ t: "peer-left", id: PARENT, clean: false }]);
    expect(closed.state.peers[PARENT]).toBeUndefined();
    expect(closed.state.peers[BABY]?.sessionWith).toEqual([PARENT]);
    expect(nextDeadline(closed.state)).toBe(T0 + 100 + RESUME_GRACE_MS);
    const listForBaby = messagesTo(closed.out, BABY, "peers")[0];
    if (listForBaby?.t !== "peers") throw new Error("expected peers");
    expect(listForBaby.list).toEqual([]);
  });

  it("the same clientId reconnecting within 30 s keeps its session", () => {
    const closed = handleClose(connected(), PARENT, T0 + 100);
    const back = join(closed.state, PARENT, "parent", T0 + 10_000);
    expect(back.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(back.state.grace[PARENT]).toBeUndefined();
    const offer = send(back.state, PARENT, { t: "offer", to: BABY, sdp: "v=0" }, T0 + 10_100);
    expect(messagesTo(offer.out, BABY, "offer")).toHaveLength(1);
  });

  it("a reconnect while the old socket is still live replaces it and keeps the session", () => {
    const again = join(connected(), PARENT, "parent", T0 + 1000);
    expect(again.state.peers[PARENT]?.sessionWith).toEqual([BABY]);
    expect(messagesTo(again.out, BABY, "peer-left")).toEqual([]);
  });

  it("drops the identity after 30 s without a reconnect", () => {
    const closed = handleClose(connected(), PARENT, T0);
    const tick = handleTick(closed.state, T0 + RESUME_GRACE_MS);
    expect(tick.state.grace[PARENT]).toBeUndefined();
    expect(tick.state.peers[BABY]?.sessionWith).toEqual([]);
    const back = join(tick.state, PARENT, "parent", T0 + RESUME_GRACE_MS + 1);
    expect(back.state.peers[PARENT]?.sessionWith).toEqual([]);
  });
});
