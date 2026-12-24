import ar from "../locales/ar.json";
import en from "../locales/en.json";
import { getLanguage, initLanguage, pluralCategory, setLanguage, t, tf, tp } from "./i18n";

const flattenKeys = (node: object, prefix = ""): string[] =>
  Object.entries(node).flatMap(([key, value]) =>
    typeof value === "string" ? [`${prefix}${key}`] : flattenKeys(value as object, `${prefix}${key}.`),
  );

describe("i18n", () => {
  beforeEach(() => {
    localStorage.clear();
    initLanguage();
  });

  it("defaults to Arabic with rtl direction", () => {
    expect(getLanguage()).toBe("ar");
    expect(document.documentElement.lang).toBe("ar");
    expect(document.documentElement.dir).toBe("rtl");
    expect(t("role.title")).toBe("لأي غرض هذا الهاتف؟");
  });

  it("switches to English, sets ltr, persists and updates the title", () => {
    setLanguage("en");
    expect(document.documentElement.lang).toBe("en");
    expect(document.documentElement.dir).toBe("ltr");
    expect(localStorage.getItem("nunu.lang")).toBe("en");
    expect(t("role.title")).toBe("What is this phone for?");
    expect(document.title).toBe("Nunu");
  });

  it("falls back to Arabic for an invalid stored value", () => {
    localStorage.setItem("nunu.lang", "fr");
    initLanguage();
    expect(getLanguage()).toBe("ar");
  });

  it("fills placeholders with bidi-isolated values", () => {
    setLanguage("en");
    expect(tf("baby.running.connected.other", { n: 42 })).toBe("Connected to \u206842\u2069 parent phones");
  });

  it("picks Arabic plural forms for 1, 2 and 3 and English for 1 and 2", () => {
    expect(pluralCategory(1, "ar")).toBe("one");
    expect(pluralCategory(2, "ar")).toBe("two");
    expect(pluralCategory(3, "ar")).toBe("few");
    expect(pluralCategory(1, "en")).toBe("one");
    expect(pluralCategory(2, "en")).toBe("other");
  });

  it("resolves plural strings in both languages", () => {
    setLanguage("ar");
    expect(tp("baby.running.connected", 1)).toBe("متصل بهاتف والدين واحد");
    expect(tp("baby.running.connected", 2)).toBe("متصل بهاتفي والدين");
    expect(tp("baby.running.connected", 3)).toBe("متصل بـ \u20683\u2069 هواتف والدين");
    setLanguage("en");
    expect(tp("baby.running.connected", 1)).toBe("Connected to 1 parent phone");
    expect(tp("baby.running.connected", 2)).toBe("Connected to \u20682\u2069 parent phones");
  });

  it("returns the key when it is missing everywhere", () => {
    expect(t("missing.key")).toBe("missing.key");
  });

  it("keeps ar and en dictionaries on identical key sets", () => {
    expect(flattenKeys(en).sort()).toEqual(flattenKeys(ar).sort());
  });
});
