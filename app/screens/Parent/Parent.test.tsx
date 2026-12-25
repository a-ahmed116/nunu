import { act, render, screen, waitFor, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { initLanguage, setLanguage } from "../../core/i18n";
import { createFakeSignaling, type FakeSignaling } from "../../test-utils/fakeSignaling";
import { CONNECT_TIMEOUT_MS, Parent } from "./Parent";

let fake: FakeSignaling;

vi.mock("../../core/signaling", () => ({ createSignaling: () => fake.client }));
vi.mock("../../core/audio", () => ({
  setAudioSessionType: () => undefined,
  playTestTone: async () => true,
}));

const BABY_ONE = "00000000-0000-4000-8000-0000000000b1";
const BABY_TWO = "00000000-0000-4000-8000-0000000000b2";

const renderParent = (path = "/parent") =>
  render(
    <MemoryRouter initialEntries={[path]}>
      <Parent />
    </MemoryRouter>,
  );

describe("Parent screen", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    fake = createFakeSignaling();
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
  });

  it("shows the empty state while no baby phone is listed", () => {
    renderParent();
    act(() => fake.emit({ t: "peers", list: [] }));
    expect(screen.getByRole("heading", { name: "Baby phones nearby" })).toBeInTheDocument();
    expect(screen.getByText("Open Nunu on the baby phone and choose Baby phone")).toBeInTheDocument();
    expect(screen.getByText("Searching…")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Use QR code" })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Connect" })).toBeNull();
  });

  it("lists baby phones, disables busy ones and shows Connecting after Connect", async () => {
    renderParent();
    act(() =>
      fake.emit({
        t: "peers",
        list: [
          {
            id: BABY_ONE,
            role: "baby",
            name: "Baby phone (iPhone)",
            busy: false,
            away: false,
          },
          {
            id: BABY_TWO,
            role: "baby",
            name: "Baby phone (Android)",
            busy: true,
            away: false,
          },
          {
            id: "00000000-0000-4000-8000-0000000000a9",
            role: "parent",
            name: "Parent phone",
            busy: false,
            away: false,
          },
        ],
      }),
    );
    expect(screen.queryByText("Open Nunu on the baby phone and choose Baby phone")).toBeNull();
    const rows = screen.getAllByRole("listitem");
    expect(rows).toHaveLength(2);
    expect(within(rows[0]!).getByText("Baby phone (iPhone)")).toBeInTheDocument();
    expect(within(rows[0]!).queryByText("Busy")).toBeNull();
    expect(within(rows[1]!).getByText("Busy")).toBeInTheDocument();
    expect(within(rows[1]!).getByRole("button", { name: "Connect" })).toBeDisabled();

    await userEvent.click(within(rows[0]!).getByRole("button", { name: "Connect" }));
    expect(fake.sent).toContainEqual({ t: "connect", to: BABY_ONE });

    act(() =>
      fake.emit({
        t: "code",
        code: "0427",
        with: BABY_ONE,
        role: "baby",
        expiresAt: Date.now() + 60_000,
      }),
    );
    expect(screen.getByRole("heading", { name: "Connecting…" })).toBeInTheDocument();
    expect(screen.queryByText("0427")).toBeNull();

    act(() => fake.emit({ t: "declined", with: BABY_ONE }));
    expect(screen.getByText("The baby phone declined.")).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: "Try again" }));
    expect(screen.getByRole("heading", { name: "Baby phones nearby" })).toBeInTheDocument();
  });

  it("says the baby phone can't be reached when it does not connect within 15 s", async () => {
    renderParent();
    act(() =>
      fake.emit({
        t: "peers",
        list: [
          {
            id: BABY_ONE,
            role: "baby",
            name: "Baby phone (iPhone)",
            busy: false,
            away: false,
          },
        ],
      }),
    );
    await userEvent.click(screen.getByRole("button", { name: "Connect" }));
    act(() =>
      fake.emit({
        t: "code",
        code: "0427",
        with: BABY_ONE,
        role: "baby",
        expiresAt: Date.now() + 60_000,
      }),
    );
    expect(screen.getByRole("heading", { name: "Connecting…" })).toBeInTheDocument();

    await waitFor(() => expect(screen.getByText(/Can't reach the baby phone/)).toBeInTheDocument(), {
      timeout: 16_000,
    });
    expect(fake.sent).toContainEqual({ t: "cancel", to: BABY_ONE });
    await userEvent.click(screen.getByRole("button", { name: "Try again" }));
    expect(screen.getByRole("heading", { name: "Baby phones nearby" })).toBeInTheDocument();
  }, 20_000);

  it("offers no Connect for an away baby until it is back and keeps its decline on screen", async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    const user = userEvent.setup({ advanceTimers: vi.advanceTimersByTime });
    const baby = { id: BABY_ONE, role: "baby" as const, name: "Baby phone (Android)", busy: false };
    renderParent();
    act(() => fake.emit({ t: "peers", list: [{ ...baby, away: true }] }));
    expect(screen.getByText("Nunu is not open on this phone")).toBeInTheDocument();
    expect(screen.queryByText("Ready")).toBeNull();
    expect(screen.queryByRole("button", { name: "Connect" })).toBeNull();

    act(() => fake.emit({ t: "peers", list: [{ ...baby, away: false }] }));
    expect(screen.getByText("Ready")).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Connect" }));
    act(() => fake.emit({ t: "declined", with: BABY_ONE, reason: "away" }));
    act(() => vi.advanceTimersByTime(CONNECT_TIMEOUT_MS));
    expect(screen.getByRole("heading", { name: "Nunu is not open on this phone" })).toBeInTheDocument();
    vi.useRealTimers();
  });

  it("tells the parent when the signaling server cannot be reached", () => {
    renderParent();
    act(() => fake.setConnection("closed"));
    expect(screen.getByRole("alert")).toHaveTextContent("Can't reach Nunu. Check the internet connection.");
  });
});
