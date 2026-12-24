import { getTheme, initTheme, setTheme } from "./theme";

describe("theme", () => {
  beforeEach(() => {
    localStorage.clear();
    document.head.innerHTML = '<meta name="theme-color" content="#1B1030" />';
    initTheme();
  });

  it("defaults to dark", () => {
    expect(getTheme()).toBe("dark");
    expect(document.documentElement.dataset.theme).toBe("dark");
  });

  it("applies light to the document, theme-color meta and storage", () => {
    setTheme("light");
    expect(document.documentElement.dataset.theme).toBe("light");
    expect(document.querySelector('meta[name="theme-color"]')?.getAttribute("content")).toBe("#F6F1FB");
    expect(localStorage.getItem("nunu.theme")).toBe("light");
  });
});
