import ar from "../locales/ar.json";
import en from "../locales/en.json";

export type Language = "ar" | "en";

type Dictionary = { [key: string]: string | Dictionary };

const STORAGE_KEY = "nunu.lang";
const DEFAULT_LANGUAGE: Language = "ar";
const dictionaries: Record<Language, Dictionary> = { ar, en };
const listeners = new Set<() => void>();

const isLanguage = (value: unknown): value is Language => value === "ar" || value === "en";

const readStoredLanguage = (): Language => {
  try {
    const stored = localStorage.getItem(STORAGE_KEY);
    return isLanguage(stored) ? stored : DEFAULT_LANGUAGE;
  } catch {
    return DEFAULT_LANGUAGE;
  }
};

const lookup = (dictionary: Dictionary, key: string): string | undefined => {
  let node: string | Dictionary | undefined = dictionary;
  for (const part of key.split(".")) {
    if (node === undefined || typeof node === "string") return undefined;
    node = node[part];
  }
  return typeof node === "string" ? node : undefined;
};

const applyToDocument = (language: Language): void => {
  document.documentElement.lang = language;
  document.documentElement.dir = language === "ar" ? "rtl" : "ltr";
  document.title = t("app.name");
};

let currentLanguage: Language = readStoredLanguage();

const persist = (value: string): void => {
  try {
    localStorage.setItem(STORAGE_KEY, value);
  } catch {
    return;
  }
};

export const getLanguage = (): Language => currentLanguage;

export const setLanguage = (language: Language): void => {
  currentLanguage = language;
  persist(language);
  applyToDocument(language);
  listeners.forEach((listener) => listener());
};

export const subscribe = (listener: () => void): (() => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const t = (key: string): string =>
  lookup(dictionaries[currentLanguage], key) ?? lookup(dictionaries[DEFAULT_LANGUAGE], key) ?? key;

export const initLanguage = (): void => {
  currentLanguage = readStoredLanguage();
  applyToDocument(currentLanguage);
};

const ISOLATE_START = "\u2068";
const ISOLATE_END = "\u2069";

export const tf = (key: string, params: Record<string, string | number>): string =>
  t(key).replace(/\{(\w+)\}/g, (match, name: string) => {
    const value = params[name];
    return value === undefined ? match : `${ISOLATE_START}${value}${ISOLATE_END}`;
  });

export type PluralCategory = "one" | "two" | "few" | "other";

export const pluralCategory = (count: number, language: Language = currentLanguage): PluralCategory => {
  if (count === 1) return "one";
  if (language === "ar" && count === 2) return "two";
  if (language === "ar" && count >= 3 && count <= 10) return "few";
  return "other";
};

export const tp = (key: string, count: number): string => {
  const specific = `${key}.${pluralCategory(count)}`;
  const resolved = lookup(dictionaries[currentLanguage], specific) === undefined ? `${key}.other` : specific;
  return tf(resolved, { n: count });
};
