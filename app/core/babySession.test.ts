import { startBabySession } from "./babySession";
import { createBabyMix, unlockAudio } from "./audio";
import { openCamera, stopMedia } from "./media";
import { useConnectStore } from "./connectStore";
import { fakeTrack } from "../test-utils/fakeDevice";
import { parsePeerMessage } from "../../shared/peerProtocol";

vi.mock("./media", async (importOriginal) => ({
  ...(await importOriginal<typeof import("./media")>()),
  openCamera: vi.fn(async () => (await import("../test-utils/fakeDevice")).fakeCameraSession()),
  stopMedia: vi.fn(),
}));
vi.mock("./audio", () => ({
  setAudioSessionType: () => undefined,
  unlockAudio: vi.fn(async () => ({})),
  createBabyMix: vi.fn(async () => ({
    outputTrack: fakeTrack("audio"),
    context: {},
    playBuffer: () => undefined,
    close: () => undefined,
  })),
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
    vi.mocked(openCamera).mockClear();
    vi.mocked(stopMedia).mockClear();
    vi.stubGlobal("MediaStream", class {});
  });

  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
  });

  it("starts when the wake lock is refused and reports it as a warning in the status", async () => {
    vi.useFakeTimers();
    const session = await startBabySession();
    const media = await session.openMedia("environment");
    expect(media.getStatus({ level: 0.5, charging: true })).toMatchObject({ wake: "refused", faults: [] });
    vi.advanceTimersByTime(5000);
    expect(media.getStatus({ level: 0.5, charging: true })).toMatchObject({ wake: "refused", faults: ["wake"] });
    await session.stop();
  });

  it("serializes charging as a string that older parents accept", async () => {
    const session = await startBabySession();
    const media = await session.openMedia("environment");
    const sent = JSON.stringify(media.getStatus({ level: 0.5, charging: false }));
    expect(JSON.parse(sent)).toMatchObject({ charging: "not_charging" });
    expect(parsePeerMessage(sent)).toMatchObject({ charging: "not_charging" });
    await session.stop();
  });

  it("reports a new fault to the parents as ctl and room alert", async () => {
    const reportFault = vi.fn();
    const original = useConnectStore.getState().reportFault;
    useConnectStore.setState({ reportFault });
    const session = await startBabySession();
    const media = await session.openMedia("environment");
    window.dispatchEvent(new Event("pagehide"));
    expect(reportFault).toHaveBeenCalledWith("screen_off");
    expect(media.getStatus({ level: 0.5, charging: true }).faults).toContain("screen_off");
    await session.stop();
    useConnectStore.setState({ reportFault: original });
  });

  it("does not touch the camera or microphone until media is opened, and stops them when closed", async () => {
    const reportFault = vi.fn();
    const original = useConnectStore.getState().reportFault;
    useConnectStore.setState({ reportFault });
    const session = await startBabySession();
    expect(openCamera).not.toHaveBeenCalled();
    expect(session.getMedia()).toBeNull();
    window.dispatchEvent(new Event("pagehide"));
    expect(reportFault).not.toHaveBeenCalled();

    await session.openMedia("environment");
    expect(openCamera).toHaveBeenCalledTimes(1);
    expect(session.getMedia()).not.toBeNull();

    session.closeMedia();
    expect(stopMedia).toHaveBeenCalledTimes(1);
    expect(session.getMedia()).toBeNull();
    window.dispatchEvent(new Event("pagehide"));
    expect(reportFault).not.toHaveBeenCalled();
    await session.stop();
    useConnectStore.setState({ reportFault: original });
  });

  it("opens media with the raw mic track when the audio context cannot run", async () => {
    vi.mocked(unlockAudio).mockResolvedValueOnce(null);
    vi.mocked(createBabyMix).mockRejectedValueOnce(new Error("audio_blocked"));
    const session = await startBabySession();
    const media = await session.openMedia("environment");
    const camera = await vi.mocked(openCamera).mock.results[0]?.value;
    expect(media.tracks.audioTrack).toBe(camera.micTrack);
    session.closeMedia();
    expect(stopMedia).toHaveBeenCalledWith(camera);
    await session.stop();
  });
});
