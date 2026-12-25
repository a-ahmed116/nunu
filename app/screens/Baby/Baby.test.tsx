import { act, render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { initLanguage, setLanguage } from "../../core/i18n";
import { MediaOpenError, openCamera, queryCameraPermission } from "../../core/media";
import { fakeCameraSession, FakeMediaStream } from "../../test-utils/fakeDevice";
import { createFakeSignaling, type FakeSignaling } from "../../test-utils/fakeSignaling";
import { Baby } from "./Baby";

let fake: FakeSignaling;

vi.mock("../../core/signaling", () => ({ createSignaling: () => fake.client }));
vi.mock("../../core/offline", () => ({
  getOfflineState: () => "ready",
  subscribeOffline: () => () => undefined,
}));
vi.mock("../../core/media", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../../core/media")>()),
  openCamera: vi.fn(),
  queryCameraPermission: vi.fn(),
}));
vi.mock("../../core/audio", async () => ({
  setAudioSessionType: () => undefined,
  unlockAudio: async () => ({}),
  createBabyMix: async () => ({
    outputTrack: (await import("../../test-utils/fakeDevice")).fakeTrack("audio"),
    context: {},
    playBuffer: () => undefined,
    close: () => undefined,
  }),
}));
vi.mock("../../core/wake", () => ({
  isWakeLockSupported: () => true,
  holdScreenAwake: async () => ({
    getState: () => "held",
    subscribe: () => () => undefined,
    release: async () => undefined,
  }),
}));
vi.mock("../../core/battery", () => ({
  UNKNOWN_BATTERY: { level: null, charging: null },
  watchBattery: (listener: (reading: { level: number; charging: boolean }) => void) => {
    listener({ level: 0.76, charging: false });
    return () => undefined;
  },
}));
vi.mock("../../core/peer", async () => {
  const devices = await import("../../test-utils/fakeDevice");
  return {
    createBabyPeer: (id: string) => devices.fakeBabyPeer(id),
    createParentPeer: () => undefined,
  };
});

const PARENT = "00000000-0000-4000-8000-0000000000a1";

const renderBaby = () =>
  render(
    <MemoryRouter initialEntries={["/baby"]}>
      <Baby />
    </MemoryRouter>,
  );

const startBaby = async () => {
  renderBaby();
  await screen.findByRole("heading", { name: "Waiting for a parent phone" });
  act(() =>
    fake.emit({
      t: "peers",
      list: [
        {
          id: PARENT,
          role: "parent",
          name: "Parent phone (Android)",
          busy: false,
          away: false,
        },
      ],
    }),
  );
};

const requestCode = () =>
  act(() =>
    fake.emit({
      t: "code",
      code: "0427",
      with: PARENT,
      role: "parent",
      expiresAt: Date.now() + 60_000,
    }),
  );

describe("Baby screen", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    fake = createFakeSignaling();
    vi.stubGlobal("MediaStream", FakeMediaStream);
    vi.mocked(openCamera).mockReset().mockResolvedValue(fakeCameraSession());
    vi.mocked(queryCameraPermission).mockResolvedValue("granted");
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
    vi.unstubAllGlobals();
  });

  it("waits for a parent phone with the camera and microphone off", async () => {
    await startBaby();
    expect(screen.getByRole("button", { name: "Show QR code" })).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Back" })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Start" })).toBeNull();
    expect(screen.queryByLabelText("Camera preview")).toBeNull();
    expect(screen.queryByRole("button", { name: "Accept" })).toBeNull();
    expect(openCamera).not.toHaveBeenCalled();
  });

  it("asks for permission on arrival and turns the camera straight back off", async () => {
    const session = fakeCameraSession();
    const stops = session.stream.getTracks().map((track) => vi.spyOn(track, "stop"));
    vi.mocked(queryCameraPermission).mockResolvedValue("prompt");
    vi.mocked(openCamera).mockResolvedValue(session);
    await startBaby();
    await waitFor(() => stops.forEach((stop) => expect(stop).toHaveBeenCalled()));
    expect(openCamera).toHaveBeenCalledTimes(1);
    expect(screen.getByRole("heading", { name: "Waiting for a parent phone" })).toBeInTheDocument();
    expect(screen.queryByLabelText("Camera preview")).toBeNull();
  });

  it("shows the fix with Try again when permission is denied on arrival", async () => {
    vi.mocked(queryCameraPermission).mockResolvedValue("denied");
    vi.mocked(openCamera).mockRejectedValue(new MediaOpenError("denied"));
    renderBaby();
    expect(await screen.findByRole("heading", { name: "The camera didn't turn on" })).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: "Try again" }));
    await waitFor(() => expect(openCamera).toHaveBeenCalledTimes(2));
    expect(await screen.findByRole("heading", { name: "The camera didn't turn on" })).toBeInTheDocument();
  });

  it("opens the camera and accepts on its own when a parent connects", async () => {
    await startBaby();
    expect(openCamera).not.toHaveBeenCalled();
    requestCode();
    await waitFor(() => expect(fake.sent).toContainEqual({ t: "accept", from: PARENT }));
    expect(openCamera).toHaveBeenCalledTimes(1);
    expect(screen.queryByRole("button", { name: "Accept" })).toBeNull();

    act(() => fake.emit({ t: "accepted", with: PARENT }));
    expect(screen.getByText("Connected to 1 parent phone")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "End" })).toBeInTheDocument();
  });

  it("declines and shows the fix with Try again when the camera is denied", async () => {
    vi.mocked(openCamera).mockRejectedValue(new MediaOpenError("denied"));
    await startBaby();
    requestCode();
    expect(await screen.findByRole("heading", { name: "The camera didn't turn on" })).toBeInTheDocument();
    expect(fake.sent).toContainEqual({ t: "decline", from: PARENT });
    expect(fake.sent).not.toContainEqual({ t: "accept", from: PARENT });
    await userEvent.click(screen.getByRole("button", { name: "Try again" }));
    expect(screen.getByRole("heading", { name: "Waiting for a parent phone" })).toBeInTheDocument();
  });
});
