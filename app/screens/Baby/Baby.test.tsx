import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { initLanguage, setLanguage } from "../../core/i18n";
import { createFakeSignaling, type FakeSignaling } from "../../test-utils/fakeSignaling";
import { Baby } from "./Baby";

let fake: FakeSignaling;

vi.mock("../../core/signaling", () => ({ createSignaling: () => fake.client }));
vi.mock("../../core/offline", () => ({
  getOfflineState: () => "ready",
  subscribeOffline: () => () => undefined,
}));

const PARENT = "00000000-0000-4000-8000-0000000000a1";

const startBaby = async () => {
  render(
    <MemoryRouter initialEntries={["/baby"]}>
      <Baby />
    </MemoryRouter>,
  );
  await userEvent.click(screen.getByRole("button", { name: "Start" }));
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
  });

  afterEach(() => {
    act(() => useConnectStore.getState().leave());
  });

  it("waits for a parent phone after Start", async () => {
    await startBaby();
    expect(screen.getByRole("heading", { name: "Waiting for a parent phone" })).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Show QR code" })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Accept" })).toBeNull();
  });

  it("shows the request with the code and accepts it", async () => {
    await startBaby();
    requestCode();
    expect(screen.getByRole("heading", { name: "A parent phone wants to connect" })).toBeInTheDocument();
    expect(screen.getByText("Parent phone (Android)")).toBeInTheDocument();
    expect(screen.getByText("0427")).toHaveAttribute("dir", "ltr");
    expect(screen.getByText(/This code expires in/)).toBeInTheDocument();

    await userEvent.click(screen.getByRole("button", { name: "Accept" }));
    expect(fake.sent).toContainEqual({ t: "accept", from: PARENT });

    act(() => fake.emit({ t: "accepted", with: PARENT }));
    expect(screen.getByRole("heading", { name: "Connected" })).toBeInTheDocument();
    expect(screen.getByText("Parent phone (Android)")).toBeInTheDocument();
    expect(screen.queryByText("0427")).toBeNull();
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
