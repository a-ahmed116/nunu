import ar from "../locales/ar.json";
import en from "../locales/en.json";
import { getLanguage, initLanguage, setLanguage, t, tf } from "./i18n";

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
    expect(tf("baby.expiresIn", { n: 42 })).toBe("This code expires in \u206842\u2069 s");
  });

  it("returns the key when it is missing everywhere", () => {
    expect(t("missing.key")).toBe("missing.key");
  });

  it("keeps ar and en dictionaries on identical key sets", () => {
    expect(flattenKeys(en).sort()).toEqual(flattenKeys(ar).sort());
  });
});
