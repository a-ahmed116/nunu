import { PING_INTERVAL_MS, PROBE_TIMEOUT_MS, createSignaling } from "./signaling";

class FakeSocket extends EventTarget {
  static readonly OPEN = 1;
  static instances: FakeSocket[] = [];
  readyState = 0;
  closedWith: number | undefined;
  sent: string[] = [];
  answersPings = true;

  constructor() {
    super();
    FakeSocket.instances.push(this);
  }

  open(): void {
    this.readyState = FakeSocket.OPEN;
    this.dispatchEvent(new Event("open"));
  }

  send(payload: string): void {
    this.sent.push(payload);
    if (payload === "ping" && this.answersPings) this.dispatchEvent(new MessageEvent("message", { data: "pong" }));
  }

  close(code: number): void {
    this.readyState = 3;
    this.closedWith = code;
  }
}

const connect = async () => {
  const client = createSignaling({
    clientId: "11111111-1111-4111-8111-111111111111",
    hello: () => ({ role: "parent", name: "Phone", lang: "en" }),
  });
  await vi.advanceTimersByTimeAsync(0);
  const socket = FakeSocket.instances[0]!;
  socket.open();
  return { client, socket };
};

describe("signaling watchdog", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.stubGlobal("WebSocket", FakeSocket);
    FakeSocket.instances = [];
  });

  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
  });

  it("keeps a socket that answers its pings", async () => {
    const { client, socket } = await connect();
    await vi.advanceTimersByTimeAsync(PING_INTERVAL_MS * 10);
    expect(socket.closedWith).toBeUndefined();
    expect(FakeSocket.instances).toHaveLength(1);
    client.close();
  });

  it("replaces a socket that stopped answering and says hello again", async () => {
    const { client, socket } = await connect();
    socket.answersPings = false;
    await vi.advanceTimersByTimeAsync(PING_INTERVAL_MS * 2);
    expect(socket.closedWith).toBeUndefined();
    await vi.advanceTimersByTimeAsync(PING_INTERVAL_MS);
    expect(socket.closedWith).toBe(4003);
    expect(FakeSocket.instances).toHaveLength(2);
    FakeSocket.instances[1]!.open();
    expect(FakeSocket.instances[1]!.sent[0]).toContain('"t":"hello"');
    client.close();
  });

  it("reports the page as hidden on pagehide and visible again on pageshow", async () => {
    const { client, socket } = await connect();
    socket.sent = [];
    window.dispatchEvent(new Event("pagehide"));
    window.dispatchEvent(new Event("pageshow"));
    expect(socket.sent.filter((payload) => payload !== "ping")).toEqual([
      '{"t":"visibility","visible":false}',
      '{"t":"visibility","visible":true}',
    ]);
    client.close();
  });

  it.each([
    ["coming back online", () => window.dispatchEvent(new Event("online"))],
    ["becoming visible", () => document.dispatchEvent(new Event("visibilitychange"))],
  ])("reconnects when no pong follows %s within 3 s", async (_case, resume) => {
    const { client, socket } = await connect();
    socket.answersPings = false;
    resume();
    await vi.advanceTimersByTimeAsync(PROBE_TIMEOUT_MS - 1);
    expect(socket.closedWith).toBeUndefined();
    await vi.advanceTimersByTimeAsync(1);
    expect(socket.closedWith).toBe(4003);
    expect(FakeSocket.instances).toHaveLength(2);
    client.close();
  });
});
