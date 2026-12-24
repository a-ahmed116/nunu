import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { initLanguage, setLanguage } from "../../core/i18n";
import { MediaOpenError, openCamera } from "../../core/media";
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
  stopMedia: () => undefined,
  queryCameraPermission: async () => "prompt",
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
  watchCharging: (listener: (state: string) => void) => {
    listener("charging");
    return () => undefined;
  },
}));
vi.mock("../../core/peer", async () => {
  const devices = await import("../../test-utils/fakeDevice");
  return { createBabyPeer: (id: string) => devices.fakeBabyPeer(id), createParentPeer: () => undefined };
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
  await userEvent.click(screen.getByRole("button", { name: "Start" }));
  await screen.findByRole("heading", { name: "Waiting for a parent phone" });
  act(() => fake.emit({ t: "peers", list: [{ id: PARENT, role: "parent", name: "Parent phone (Android)", busy: false }] }));
};

const requestCode = () =>
  act(() => fake.emit({ t: "code", code: "0427", with: PARENT, role: "parent", expiresAt: Date.now() + 60_000 }));

describe("Baby screen", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    fake = createFakeSignaling();
    vi.stubGlobal("MediaStream", FakeMediaStream);
    vi.mocked(openCamera).mockResolvedValue(fakeCameraSession());
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
    vi.unstubAllGlobals();
  });

  it("shows the three set-up checks before Start", () => {
    renderBaby();
    expect(screen.getByRole("heading", { name: "Get the baby phone ready" })).toBeInTheDocument();
    expect(screen.getByText("Charging")).toBeInTheDocument();
    expect(screen.getByText("Plugged in")).toBeInTheDocument();
    expect(screen.getByText("Camera and microphone")).toBeInTheDocument();
    expect(screen.getByText("Tap Start, then Allow")).toBeInTheDocument();
    expect(screen.getByText("Screen stays on")).toBeInTheDocument();
    expect(screen.getByText("Will stay on")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Use front camera" })).toBeInTheDocument();
  });

  it("stays on the checks and shows the fix when the camera is denied", async () => {
    vi.mocked(openCamera).mockRejectedValue(new MediaOpenError("denied"));
    renderBaby();
    await userEvent.click(screen.getByRole("button", { name: "Start" }));
    expect(await screen.findByText("Tap Start again and choose Allow.")).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "Get the baby phone ready" })).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: "Waiting for a parent phone" })).toBeNull();
    expect(fake.sent).toEqual([]);
  });

  it("switches the camera label before Start", async () => {
    renderBaby();
    await userEvent.click(screen.getByRole("button", { name: "Use front camera" }));
    expect(screen.getByRole("button", { name: "Use back camera" })).toBeInTheDocument();
  });

  it("waits for a parent phone after Start", async () => {
    await startBaby();
    expect(screen.getByRole("button", { name: "Show QR code" })).toBeInTheDocument();
    expect(screen.getByLabelText("Camera preview")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Accept" })).toBeNull();
  });

  it("shows the request with the code, accepts it and goes dark", async () => {
    await startBaby();
    requestCode();
    expect(screen.getByRole("heading", { name: "A parent phone wants to connect" })).toBeInTheDocument();
    expect(screen.getByText("Parent phone (Android)")).toBeInTheDocument();
    expect(screen.getByText("0427")).toHaveAttribute("dir", "ltr");
    expect(screen.getByText(/This code expires in/)).toBeInTheDocument();

    await userEvent.click(screen.getByRole("button", { name: "Accept" }));
    expect(fake.sent).toContainEqual({ t: "accept", from: PARENT });

    act(() => fake.emit({ t: "accepted", with: PARENT }));
    expect(screen.queryByText("0427")).toBeNull();
    await userEvent.click(screen.getByRole("button", { name: "Show the camera preview" }));
    expect(screen.getByText("Connected to 1 parent phone")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "End" })).toBeInTheDocument();
  });

  it("declines the request and goes back to waiting", async () => {
    await startBaby();
    requestCode();
    await userEvent.click(screen.getByRole("button", { name: "Decline" }));
    expect(fake.sent).toContainEqual({ t: "decline", from: PARENT });
    expect(screen.getByRole("heading", { name: "Waiting for a parent phone" })).toBeInTheDocument();
    expect(screen.queryByText("0427")).toBeNull();
  });
});

