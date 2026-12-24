import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router";
import { initLanguage } from "../../core/i18n";
import { Role } from "./Role";

describe("Role", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
  });

  it("links both cards to their screens and switches language to English ltr", async () => {
    render(
      <MemoryRouter>
        <Role />
      </MemoryRouter>,
    );
    expect(screen.getByRole("heading", { level: 1, name: "لأي غرض هذا الهاتف؟" })).toBeInTheDocument();
    expect(screen.getByRole("link", { name: /هاتف الطفل/ })).toHaveAttribute("href", "/baby");

    await userEvent.click(screen.getByRole("button", { name: "English" }));

    expect(screen.getByRole("heading", { level: 1, name: "What is this phone for?" })).toBeInTheDocument();
    expect(screen.getByRole("link", { name: /Parent phone/ })).toHaveAttribute("href", "/parent");
    expect(screen.queryByText("لأي غرض هذا الهاتف؟")).toBeNull();
    expect(document.documentElement.dir).toBe("ltr");
  });
});
