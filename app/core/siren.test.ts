import { createSiren } from "./siren";

interface FakeNode {
  connect: ReturnType<typeof vi.fn>;
  disconnect: ReturnType<typeof vi.fn>;
  start: ReturnType<typeof vi.fn>;
  stop: ReturnType<typeof vi.fn>;
  type?: string;
  frequency: { value: number };
  gain: { value: number };
}

const created: { oscillators: FakeNode[]; gains: FakeNode[]; compressors: FakeNode[] } = {
  oscillators: [],
  gains: [],
  compressors: [],
};

const makeNode = (): FakeNode => ({
  connect: vi.fn(),
  disconnect: vi.fn(),
  start: vi.fn(),
  stop: vi.fn(),
  frequency: { value: 0 },
  gain: { value: 0 },
});

class FakeAudioContext {
  state = "running";
  destination = {};
  resume = vi.fn(async () => undefined);
  createOscillator = () => {
    const node = makeNode();
    created.oscillators.push(node);
    return node;
  };
  createGain = () => {
    const node = makeNode();
    created.gains.push(node);
    return node;
  };
  createDynamicsCompressor = () => {
    const node = makeNode();
    created.compressors.push(node);
    return node;
  };
}

describe("siren", () => {
  beforeEach(() => {
    created.oscillators = [];
    created.gains = [];
    created.compressors = [];
    vi.stubGlobal("AudioContext", FakeAudioContext);
    Object.defineProperty(navigator, "audioSession", { configurable: true, value: { type: "auto" } });
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    Reflect.deleteProperty(navigator, "audioSession");
  });

  it("starts once with a square sweep through a compressor at gain 0.8 and sets the playback session first", () => {
    const siren = createSiren();
    siren.start();
    siren.start();
    expect(siren.isOn()).toBe(true);
    expect(created.oscillators).toHaveLength(2);
    expect(created.compressors).toHaveLength(1);
    const [tone, sweep] = created.oscillators;
    expect(tone?.type).toBe("square");
    expect(sweep?.frequency.value).toBeCloseTo(1 / 0.6);
    expect(created.gains.map((gain) => gain.gain.value)).toEqual([300, 0.8]);
    expect(tone?.start).toHaveBeenCalledTimes(1);
    expect((navigator as unknown as { audioSession: { type: string } }).audioSession.type).toBe("playback");
    siren.stop();
  });

  it("stops and disconnects everything, and a second stop does nothing", () => {
    const siren = createSiren();
    siren.start();
    siren.stop();
    siren.stop();
    expect(siren.isOn()).toBe(false);
    for (const node of [...created.oscillators, ...created.gains, ...created.compressors]) {
      expect(node.disconnect).toHaveBeenCalledTimes(1);
    }
    created.oscillators.forEach((node) => expect(node.stop).toHaveBeenCalledTimes(1));
  });
});
