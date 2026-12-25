import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { PeerMessage, StatusMessage, TorchState } from "../../../shared/peerProtocol";
import { useConnectStore } from "../../core/connectStore";
import { initLanguage, setLanguage } from "../../core/i18n";
import { createFakeSignaling, type FakeSignaling } from "../../test-utils/fakeSignaling";
import { ParentWatching } from "./ParentWatching";

let fake: FakeSignaling;
const sent: PeerMessage[] = [];
let receive: (message: PeerMessage) => void = () => undefined;

const chime = vi.fn();

vi.mock("../../core/audio", async (importOriginal) => ({
  ...(await importOriginal<typeof import("../../core/audio")>()),
  playBatteryChime: () => chime(),
}));
vi.mock("../../core/signaling", () => ({ createSignaling: () => fake.client }));
vi.mock("../../core/siren", () => ({ siren: { start: () => undefined, stop: () => undefined, isOn: () => false } }));
vi.mock("../../core/peer", async () => {
  const devices = await import("../../test-utils/fakeDevice");
  return {
    createBabyPeer: () => undefined,
    createParentPeer: (id: string) => ({
      ...devices.fakeParentPeer(id),
      subscribeMessage: (listener: (message: PeerMessage) => void) => {
        receive = listener;
        return () => undefined;
      },
      sendControl: (message: PeerMessage) => {
        sent.push(message);
        return true;
      },
    }),
  };
});

const BABY = "00000000-0000-4000-8000-0000000000b1";

const status = (torch: TorchState): StatusMessage => ({
  t: "status",
  battery: 0.76,
  charging: "not_charging",
  wake: "held",
  camera: true,
  mic: true,
  faults: [],
  light: 0,
  torch,
  exposure: true,
});

const renderWatching = () => {
  useConnectStore.getState().join("parent");
  act(() => {
    fake.emit({ t: "accepted", with: BABY });
    fake.emit({ t: "offer", from: BABY, sdp: "offer" });
  });
  render(<ParentWatching link="live" stream={null} onEnd={() => undefined} />);
};

describe("ParentWatching controls", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    fake = createFakeSignaling();
    sent.length = 0;
    chime.mockClear();
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
  });

  it("shows Flash only when the baby phone has a torch and toggles it", async () => {
    renderWatching();
    act(() => receive(status("unsupported")));
    expect(screen.queryByRole("button", { name: "Flash" })).toBeNull();

    act(() => receive(status("off")));
    const flash = screen.getByRole("button", { name: "Flash" });
    expect(flash).toHaveAttribute("aria-pressed", "false");
    await userEvent.click(flash);
    expect(sent).toContainEqual({ t: "torch", on: true });
    expect(flash).toHaveAttribute("aria-pressed", "true");
    act(() => receive(status("off")));
    expect(flash).toHaveAttribute("aria-pressed", "false");
  });

  it("turns night mode on and off with one button and raises the baby camera's exposure", async () => {
    renderWatching();
    act(() => receive(status("off")));
    const night = screen.getByRole("button", { name: "Night mode" });
    expect(screen.queryByTestId("night-video")).toBeNull();

    await userEvent.click(night);
    expect(night).toHaveAttribute("aria-pressed", "true");
    expect(screen.getByTestId("night-video")).toBeInTheDocument();
    expect(screen.queryByRole("slider")).toBeNull();
    expect(sent).toContainEqual({ t: "light", level: 0.7 });

    await userEvent.click(night);
    expect(night).toHaveAttribute("aria-pressed", "false");
    expect(screen.queryByTestId("night-video")).toBeNull();
    expect(sent).toContainEqual({ t: "light", level: 0 });
  });

  it("only brightens the video when the baby camera has no exposure control", async () => {
    renderWatching();
    act(() => receive({ ...status("off"), exposure: false }));
    await userEvent.click(screen.getByRole("button", { name: "Night mode" }));
    await userEvent.click(screen.getByRole("button", { name: "Night mode" }));
    expect(sent.filter((message) => message.t === "light")).toEqual([]);
  });

  it("shows the baby phone battery and hides it when unknown", () => {
    renderWatching();
    act(() => receive({ ...status("off"), battery: null }));
    expect(screen.queryByRole("img", { name: /battery/ })).toBeNull();

    act(() => receive(status("off")));
    expect(screen.getByRole("img", { name: /^Baby phone battery \W?76\W?%$/ })).toHaveTextContent("76");

    act(() => receive({ ...status("off"), charging: "charging" }));
    expect(screen.getByRole("img", { name: /charging$/ })).toBeInTheDocument();
  });

  it("alerts once with a chime at 20% and hides the card after 15 s", () => {
    vi.useFakeTimers();
    renderWatching();
    act(() => receive({ ...status("off"), battery: 0.15 }));
    expect(screen.getByText(/Baby phone battery at/)).toHaveTextContent("20");
    expect(chime).toHaveBeenCalledTimes(1);

    act(() => receive({ ...status("off"), battery: 0.14 }));
    expect(chime).toHaveBeenCalledTimes(1);
    act(() => vi.advanceTimersByTime(15_000));
    expect(screen.queryByText(/Baby phone battery at/)).toBeNull();
    vi.useRealTimers();
  });
});
