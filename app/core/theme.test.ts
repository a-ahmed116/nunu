import { getTheme, initTheme, setTheme } from "./theme";

describe("theme", () => {
  beforeEach(() => {
    localStorage.clear();
    document.head.innerHTML = '<meta name="theme-color" content="#0E1A33" />';
    initTheme();
  });

  it("defaults to dark", () => {
    expect(getTheme()).toBe("dark");
    expect(document.documentElement.dataset.theme).toBe("dark");
  });

  it("applies light to the document, theme-color meta and storage", () => {
    setTheme("light");
    expect(document.documentElement.dataset.theme).toBe("light");
    expect(document.querySelector('meta[name="theme-color"]')?.getAttribute("content")).toBe("#F2F4F1");
    expect(localStorage.getItem("nunu.theme")).toBe("light");
  });
});
