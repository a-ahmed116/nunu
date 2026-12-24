import { initLanguage, setLanguage } from "./i18n";
import { getSettings, reloadSettings, setCrySensitivity, setMoveSensitivity, subscribeSettings } from "./settings";

describe("settings", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
    setLanguage("en");
    reloadSettings();
  });

  it("defaults both sensitivities to medium", () => {
    expect(getSettings()).toMatchObject({ language: "en", cry: "medium", move: "medium" });
  });

  it("persists changes under nunu.settings and notifies subscribers once per change", () => {
    const listener = vi.fn();
    const off = subscribeSettings(listener);
    setCrySensitivity("high");
    setCrySensitivity("high");
    setMoveSensitivity("low");
    expect(listener).toHaveBeenCalledTimes(2);
    expect(JSON.parse(localStorage.getItem("nunu.settings") ?? "{}")).toEqual({ cry: "high", move: "low" });
    off();
    setMoveSensitivity("medium");
    expect(listener).toHaveBeenCalledTimes(2);
  });

  it("notifies on a language change and returns a stable snapshot between changes", () => {
    const listener = vi.fn();
    const off = subscribeSettings(listener);
    const before = getSettings();
    expect(getSettings()).toBe(before);
    setLanguage("ar");
    expect(listener).toHaveBeenCalled();
    expect(getSettings().language).toBe("ar");
    off();
  });

  it.each([
    ["broken json", "{"],
    ["an array", "[]"],
    ["bad values", '{"cry":"max","move":3}'],
  ])("falls back to medium for %s", (_name, raw) => {
    localStorage.setItem("nunu.settings", raw);
    reloadSettings();
    expect(getSettings()).toMatchObject({ cry: "medium", move: "medium" });
  });

  it("keeps a valid stored value and defaults the invalid one", () => {
    localStorage.setItem("nunu.settings", '{"cry":"low","move":"nope"}');
    reloadSettings();
    expect(getSettings()).toMatchObject({ cry: "low", move: "medium" });
  });
});
