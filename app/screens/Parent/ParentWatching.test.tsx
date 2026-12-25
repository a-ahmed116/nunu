import { act, fireEvent, render, screen } from "@testing-library/react";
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

  it("sends the light level from the slider and brightens the video", async () => {
    renderWatching();
    act(() => receive(status("off")));
    await userEvent.click(screen.getByRole("button", { name: "Light" }));
    expect(screen.getByText("Off")).toBeInTheDocument();

    fireEvent.change(screen.getByRole("slider", { name: "Light" }), { target: { value: "60" } });
    expect(sent).toContainEqual({ t: "light", level: 0.6 });
    expect(screen.getByText("Raising camera exposure")).toBeInTheDocument();
    expect(screen.getByLabelText("Live video from the baby phone")).toHaveStyle({ filter: "brightness(2.5)" });
    expect(screen.getByRole("button", { name: "Light" })).toHaveAttribute("aria-pressed", "true");

    await userEvent.click(screen.getByLabelText("Live video from the baby phone"));
    expect(screen.queryByRole("slider")).toBeNull();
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
