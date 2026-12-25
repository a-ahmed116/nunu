import { act, fireEvent, render, screen } from "@testing-library/react";
import { initLanguage, setLanguage } from "../../core/i18n";
import { BabyRunning, DIM_AFTER_MS } from "./BabyRunning";

const renderRunning = (level: number | null = 0.76, screenFlash = false, onStopFlash = () => undefined) =>
  render(
    <BabyRunning
      preview={null}
      parentCount={1}
      battery={{ level, charging: false }}
      wakeState="held"
      lightLevel={0}
      screenFlash={screenFlash}
      onStopFlash={onStopFlash}
      onEnd={() => undefined}
    />,
  );

const advance = (ms: number) => act(() => vi.advanceTimersByTime(ms));

describe("BabyRunning", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    localStorage.clear();
    initLanguage();
    setLanguage("en");
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it("starts awake with the connected pill and the battery, without the old status card", () => {
    renderRunning();
    expect(screen.getByText("Connected to 1 parent phone")).toBeInTheDocument();
    expect(screen.getByRole("img", { name: /76/ })).toBeInTheDocument();
    expect(screen.queryByText("Screen is staying on")).toBeNull();
    expect(screen.queryByText("Screen may turn off")).toBeNull();
    expect(screen.queryByText("Tap to show the camera")).toBeNull();
  });

  it("dims after 30 s without a touch and wakes on a tap", () => {
    renderRunning();
    advance(DIM_AFTER_MS - 1);
    fireEvent.pointerDown(screen.getByLabelText("Camera preview"));
    advance(DIM_AFTER_MS - 1);
    expect(screen.getByRole("button", { name: "End" })).toBeInTheDocument();
    advance(1);
    expect(screen.getByText("Tap to show the camera")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "End" })).toBeNull();
    expect(screen.getByText("Connected to 1 parent phone")).toBeInTheDocument();
    expect(screen.getByText("Battery \u206876\u2069%")).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: "Show the camera preview" }));
    expect(screen.getByRole("button", { name: "End" })).toBeInTheDocument();
    expect(screen.queryByText("Tap to show the camera")).toBeNull();
  });

  it("fills the screen with light while the screen flash is on, and a tap turns it off", () => {
    const onStopFlash = vi.fn();
    renderRunning(0.76, true, onStopFlash);
    advance(DIM_AFTER_MS);
    fireEvent.click(screen.getByRole("button", { name: "Tap to turn off the light" }));
    expect(onStopFlash).toHaveBeenCalledOnce();
  });

  it("leaves the battery out of the dimmed view when it is unknown", () => {
    renderRunning(null);
    advance(DIM_AFTER_MS);
    expect(screen.getByText("Tap to show the camera")).toBeInTheDocument();
    expect(screen.getByText("Connected to 1 parent phone")).toBeInTheDocument();
    expect(screen.queryByText(/Battery/)).toBeNull();
  });
});
