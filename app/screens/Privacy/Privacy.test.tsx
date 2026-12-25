import { act, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { App } from "../../App";
import { initLanguage, setLanguage } from "../../core/i18n";
import { reloadSettings } from "../../core/settings";
import { initTheme } from "../../core/theme";

describe("Privacy", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    initTheme();
    reloadSettings();
  });

  it("opens from the settings row and reads in Arabic and English", async () => {
    window.history.pushState({}, "", "/settings");
    render(<App />);

    await userEvent.click(screen.getByRole("link", { name: "الخصوصية" }));
    expect(window.location.pathname).toBe("/privacy");
    expect(document.documentElement.dir).toBe("rtl");
    expect(screen.getByRole("heading", { level: 1, name: "الخصوصية" })).toBeInTheDocument();
    expect(screen.getByRole("heading", { level: 2, name: "من يمكنه المشاهدة" })).toBeInTheDocument();

    act(() => setLanguage("en"));
    expect(screen.getByRole("heading", { level: 1, name: "Privacy" })).toBeInTheDocument();
    expect(screen.getByRole("heading", { level: 2, name: "Who can watch" })).toBeInTheDocument();
    expect(screen.queryByRole("heading", { name: "من يمكنه المشاهدة" })).toBeNull();
  });
});
