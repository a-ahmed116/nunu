import { startBabySession } from "./babySession";
import { useConnectStore } from "./connectStore";
import { fakeTrack } from "../test-utils/fakeDevice";

vi.mock("./media", async (importOriginal) => ({
  ...(await importOriginal<typeof import("./media")>()),
  openCamera: async () => (await import("../test-utils/fakeDevice")).fakeCameraSession(),
  stopMedia: () => undefined,
}));
vi.mock("./audio", () => ({
  setAudioSessionType: () => undefined,
  unlockAudio: async () => ({}),
  createBabyMix: async () => ({ outputTrack: fakeTrack("audio"), context: {}, playBuffer: () => undefined, close: () => undefined }),
}));
vi.mock("./wake", () => ({
  isWakeLockSupported: () => true,
  holdScreenAwake: async () => ({
    getState: () => "refused",
    subscribe: () => () => undefined,
    release: async () => undefined,
  }),
}));

describe("startBabySession", () => {
  beforeEach(() => {
    vi.stubGlobal("MediaStream", class {});
  });

  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
  });

  it("starts when the wake lock is refused and reports it as a warning in the status", async () => {
    vi.useFakeTimers();
    const session = await startBabySession("environment");
    expect(session.getStatus("charging")).toMatchObject({ wake: "refused", faults: [] });
    vi.advanceTimersByTime(5000);
    expect(session.getStatus("charging")).toMatchObject({ wake: "refused", faults: ["wake"] });
    await session.stop();
  });

  it("reports a new fault to the parents as ctl and room alert", async () => {
    const reportFault = vi.fn();
    const original = useConnectStore.getState().reportFault;
    useConnectStore.setState({ reportFault });
    const session = await startBabySession("environment");
    window.dispatchEvent(new Event("pagehide"));
    expect(reportFault).toHaveBeenCalledWith("screen_off");
    expect(session.getStatus("charging").faults).toContain("screen_off");
    await session.stop();
    useConnectStore.setState({ reportFault: original });
  });
});
