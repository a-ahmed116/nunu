import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { initLanguage } from "../../core/i18n";
import { getSettings, reloadSettings } from "../../core/settings";
import { initTheme } from "../../core/theme";
import { Settings } from "./Settings";

describe("Settings", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    initTheme();
    reloadSettings();
  });

  it("changes sensitivity and theme and keeps them", async () => {
    render(
      <MemoryRouter initialEntries={["/settings"]}>
        <Settings />
      </MemoryRouter>,
    );
    expect(screen.getByRole("heading", { level: 1, name: "الإعدادات" })).toBeInTheDocument();

    const cry = screen.getByRole("group", { name: "حساسية البكاء" });
    await userEvent.click(within(cry).getByRole("radio", { name: "منخفضة" }));
    expect(getSettings().cry).toBe("low");
    expect(getSettings().move).toBe("medium");
    expect(JSON.parse(localStorage.getItem("nunu.settings") ?? "{}")).toEqual({ cry: "low", move: "medium" });

    await userEvent.click(screen.getByRole("radio", { name: "فاتح" }));
    expect(document.documentElement.dataset.theme).toBe("light");

    await userEvent.click(screen.getByRole("radio", { name: "English" }));
    expect(screen.getByRole("heading", { level: 1, name: "Settings" })).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: "الإعدادات" })).toBeNull();
  });
});
