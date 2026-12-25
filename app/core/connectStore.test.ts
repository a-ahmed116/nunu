import { act } from "@testing-library/react";
import type { FaultKind } from "../../shared/faults";
import type { PeerMessage } from "../../shared/peerProtocol";
import { createFakeSignaling, type FakeSignaling } from "../test-utils/fakeSignaling";
import { fakeTrack } from "../test-utils/fakeDevice";
import { useConnectStore } from "./connectStore";
import { initLanguage, setLanguage } from "./i18n";
import { reloadSettings, setCrySensitivity } from "./settings";

let fake: FakeSignaling;
let helloDetails: () => { resume?: string[] };
const sirenCalls: string[] = [];

vi.mock("./signaling", () => ({
  createSignaling: (options: { hello: () => { resume?: string[] } }) => {
    helloDetails = options.hello;
    return fake.client;
  },
}));
vi.mock("./siren", () => ({
  siren: { start: () => sirenCalls.push("start"), stop: () => sirenCalls.push("stop"), isOn: () => false },
}));

interface Harness {
  sent: PeerMessage[];
  emit: (message: PeerMessage) => void;
}

const harnesses: Record<string, Harness> = {};

vi.mock("./peer", async () => {
  const devices = await import("../test-utils/fakeDevice");
  const build = <T extends object>(id: string, base: T): T => {
    const listeners = new Set<(message: PeerMessage) => void>();
    const harness: Harness = { sent: [], emit: (message) => listeners.forEach((listener) => listener(message)) };
    harnesses[id] = harness;
    return {
      ...base,
      subscribeMessage: (listener: (message: PeerMessage) => void) => {
        listeners.add(listener);
        return () => listeners.delete(listener);
      },
      sendControl: (message: PeerMessage) => {
        harness.sent.push(message);
        return true;
      },
    };
  };
  return {
    createBabyPeer: (id: string) => build(id, devices.fakeBabyPeer(id)),
    createParentPeer: (id: string) => build(id, devices.fakeParentPeer(id)),
  };
});

const BABY = "00000000-0000-4000-8000-0000000000b1";
const PARENT = "00000000-0000-4000-8000-0000000000a1";

const status = (faults: FaultKind[] = []): PeerMessage => ({
  t: "status",
  battery: 0.8,
  charging: "charging",
  wake: "held",
  camera: true,
  mic: true,
  faults,
  light: 0,
  torch: "unsupported",
  exposure: false,
});

describe("connect store safety wiring", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    reloadSettings();
    fake = createFakeSignaling();
    sirenCalls.length = 0;
    Object.keys(harnesses).forEach((key) => delete harnesses[key]);
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
  });

  it("claims its partners in every hello and syncs settings to the baby on the first status and on change", () => {
    act(() => useConnectStore.getState().join("parent"));
    expect(helloDetails().resume).toEqual([]);
    act(() => fake.emit({ t: "accepted", with: BABY }));
    expect(helloDetails().resume).toEqual([BABY]);
    act(() => fake.emit({ t: "offer", from: BABY, sdp: "sdp" }));
    act(() => harnesses[BABY]?.emit(status()));
    expect(harnesses[BABY]?.sent).toEqual([{ t: "settings", cry: "medium", move: "medium", lang: "en" }]);
    act(() => setCrySensitivity("high"));
    expect(harnesses[BABY]?.sent.at(-1)).toEqual({ t: "settings", cry: "high", move: "medium", lang: "en" });
    act(() => setLanguage("ar"));
    expect(harnesses[BABY]?.sent.at(-1)).toEqual({ t: "settings", cry: "high", move: "medium", lang: "ar" });
  });

  it("starts the siren from a status fault, keeps it after recovery and stops it on acknowledge", () => {
    act(() => useConnectStore.getState().join("parent"));
    act(() => fake.emit({ t: "accepted", with: BABY }));
    act(() => fake.emit({ t: "offer", from: BABY, sdp: "sdp" }));
    act(() => harnesses[BABY]?.emit(status(["camera"])));
    expect(useConnectStore.getState().faults).toEqual(["camera"]);
    expect(useConnectStore.getState().sirenOn).toBe(true);
    expect(sirenCalls.at(-1)).toBe("start");
    act(() => harnesses[BABY]?.emit(status()));
    expect(useConnectStore.getState().faults).toEqual([]);
    expect(useConnectStore.getState().sirenOn).toBe(true);
    act(() => useConnectStore.getState().acknowledgeFault());
    expect(useConnectStore.getState().sirenOn).toBe(false);
    expect(sirenCalls.at(-1)).toBe("stop");
  });

  it("takes a fault from a room alert, keeps the partner after an unclean drop, and ends quietly on a clean one", () => {
    act(() => useConnectStore.getState().join("parent"));
    act(() => fake.emit({ t: "accepted", with: BABY }));
    act(() => fake.emit({ t: "alert", from: BABY, kind: "fault", fault: "screen_off", at: 1 }));
    expect(useConnectStore.getState().faults).toEqual(["screen_off"]);
    act(() => fake.emit({ t: "peer-left", id: BABY, clean: false }));
    expect(useConnectStore.getState().partners).toEqual([BABY]);
    expect(useConnectStore.getState().sirenOn).toBe(true);
    act(() => fake.emit({ t: "peer-left", id: BABY, clean: true }));
    expect(useConnectStore.getState().partners).toEqual([]);
    expect(useConnectStore.getState().sirenOn).toBe(false);
    expect(useConnectStore.getState().faults).toEqual([]);
  });

  it("stores the latest settings per parent on the baby and reports faults over ctl and the room", () => {
    act(() => {
      useConnectStore.getState().join("baby");
      useConnectStore.getState().setLocalMedia({ videoTrack: fakeTrack("video"), audioTrack: fakeTrack("audio") });
    });
    act(() => fake.emit({ t: "accepted", with: PARENT }));
    act(() => harnesses[PARENT]?.emit({ t: "settings", cry: "low", move: "high", lang: "ar" }));
    expect(useConnectStore.getState().parentSettings[PARENT]).toEqual({ t: "settings", cry: "low", move: "high", lang: "ar" });
    act(() => useConnectStore.getState().reportFault("screen_off"));
    expect(harnesses[PARENT]?.sent).toContainEqual({ t: "fault", kind: "screen_off" });
    expect(fake.sent).toContainEqual({ t: "alert", kind: "fault", fault: "screen_off" });
    act(() => useConnectStore.getState().reportFault("wake"));
    expect(fake.sent.filter((message) => message.t === "alert")).toHaveLength(1);
  });
});
