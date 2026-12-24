import { createWatchdog } from "./watchdog";

const setup = () => {
  let clock = 1_000_000;
  const dog = createWatchdog({ now: () => clock });
  const advance = (ms: number): void => {
    clock += ms;
    dog.tick();
  };
  dog.start();
  dog.setLink("live");
  return { dog, advance };
};

describe("watchdog", () => {
  it("reports lost after exactly 10 s without a status, not 9", () => {
    const { dog, advance } = setup();
    advance(9000);
    expect(dog.getSnapshot()).toEqual({ faults: [], sirenNeeded: false });
    advance(1000);
    expect(dog.getSnapshot()).toEqual({ faults: ["lost"], sirenNeeded: true });
  });

  it("keeps a healthy session quiet while statuses arrive", () => {
    const { dog, advance } = setup();
    for (let i = 0; i < 10; i += 1) {
      advance(2000);
      dog.receiveStatus([]);
    }
    expect(dog.getSnapshot()).toEqual({ faults: [], sirenNeeded: false });
  });

  it("reports lost when the link is not live for 10 s even if statuses arrive", () => {
    const { dog, advance } = setup();
    dog.setLink("reconnecting");
    for (let i = 0; i < 4; i += 1) {
      advance(2000);
      dog.receiveStatus([]);
    }
    expect(dog.getSnapshot().faults).toEqual([]);
    advance(2000);
    dog.receiveStatus([]);
    expect(dog.getSnapshot()).toEqual({ faults: ["lost"], sirenNeeded: true });
  });

  it("reports a camera fault immediately from status or from a fault message", () => {
    const { dog } = setup();
    dog.receiveFault("camera");
    expect(dog.getSnapshot()).toEqual({ faults: ["camera"], sirenNeeded: true });
    const other = setup();
    other.dog.receiveStatus(["mic"]);
    expect(other.dog.getSnapshot()).toEqual({ faults: ["mic"], sirenNeeded: true });
  });

  it("treats the wake fault as a warning without a siren", () => {
    const { dog } = setup();
    dog.receiveStatus(["wake"]);
    expect(dog.getSnapshot()).toEqual({ faults: ["wake"], sirenNeeded: false });
  });

  it("keeps the siren until acknowledged even after the fault clears", () => {
    const { dog, advance } = setup();
    dog.receiveFault("unplugged");
    advance(2000);
    dog.receiveStatus([]);
    expect(dog.getSnapshot()).toEqual({ faults: [], sirenNeeded: true });
    dog.acknowledge();
    expect(dog.getSnapshot()).toEqual({ faults: [], sirenNeeded: false });
  });

  it("stays quiet for a persisting fault after acknowledge and restarts for a new one", () => {
    const { dog } = setup();
    dog.receiveStatus(["camera"]);
    dog.acknowledge();
    dog.receiveStatus(["camera"]);
    expect(dog.getSnapshot()).toEqual({ faults: ["camera"], sirenNeeded: false });
    dog.receiveStatus(["camera", "mic"]);
    expect(dog.getSnapshot()).toEqual({ faults: ["camera", "mic"], sirenNeeded: true });
  });

  it("restarts the siren when the same fault comes back after clearing", () => {
    const { dog } = setup();
    dog.receiveStatus(["screen_off"]);
    dog.acknowledge();
    dog.receiveStatus([]);
    dog.receiveStatus(["screen_off"]);
    expect(dog.getSnapshot().sirenNeeded).toBe(true);
  });

  it("clears lost when the baby phone is heard again and the link is live", () => {
    const { dog, advance } = setup();
    advance(10_000);
    expect(dog.getSnapshot().faults).toEqual(["lost"]);
    dog.receiveStatus([]);
    expect(dog.getSnapshot().faults).toEqual([]);
  });

  it("raises nothing after a clean end", () => {
    const { dog, advance } = setup();
    dog.stop();
    advance(60_000);
    expect(dog.getSnapshot()).toEqual({ faults: [], sirenNeeded: false });
  });

  it("notifies subscribers only when the snapshot changes", () => {
    const { dog } = setup();
    const seen: string[][] = [];
    dog.subscribe((snapshot) => seen.push(snapshot.faults));
    dog.receiveStatus(["camera"]);
    dog.receiveStatus(["camera"]);
    dog.receiveStatus([]);
    expect(seen).toEqual([["camera"], []]);
  });
});
