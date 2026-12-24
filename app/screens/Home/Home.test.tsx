import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { initLanguage } from "../../core/i18n";
import { Home } from "./Home";

vi.mock("../../core/offline", () => ({
  getOfflineState: () => "ready",
  subscribeOffline: () => () => undefined,
}));

describe("Home", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
  });

  it("renders Arabic by default and switches to English ltr", async () => {
    render(<Home />);
    const arabicTitle = "هاتفان يصبحان جهاز مراقبة للطفل";
    expect(screen.getByRole("heading", { level: 1, name: arabicTitle })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent("جاهز للفتح دون إنترنت");

    await userEvent.click(screen.getByRole("button", { name: "English" }));

    expect(screen.getByRole("heading", { level: 1, name: "Two phones become a baby monitor" })).toBeInTheDocument();
    expect(screen.queryByText(arabicTitle)).toBeNull();
    expect(document.documentElement.dir).toBe("ltr");
    expect(screen.getByRole("button", { name: "العربية" })).toHaveAttribute("lang", "ar");
  });
});
