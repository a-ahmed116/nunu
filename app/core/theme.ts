export type Theme = "dark" | "light";

const STORAGE_KEY = "nunu.theme";
const DEFAULT_THEME: Theme = "dark";
const GROUND_COLORS: Record<Theme, string> = { dark: "#1B1030", light: "#F6F1FB" };
const listeners = new Set<() => void>();

const isTheme = (value: unknown): value is Theme => value === "dark" || value === "light";

const readStoredTheme = (): Theme => {
  try {
    const stored = localStorage.getItem(STORAGE_KEY);
    return isTheme(stored) ? stored : DEFAULT_THEME;
  } catch {
    return DEFAULT_THEME;
  }
};

const applyToDocument = (theme: Theme): void => {
  document.documentElement.dataset.theme = theme;
  document.querySelector('meta[name="theme-color"]')?.setAttribute("content", GROUND_COLORS[theme]);
};

let currentTheme: Theme = readStoredTheme();

const persist = (value: string): void => {
  try {
    localStorage.setItem(STORAGE_KEY, value);
  } catch {
    return;
  }
};

export const getTheme = (): Theme => currentTheme;

export const setTheme = (theme: Theme): void => {
  currentTheme = theme;
  persist(theme);
  applyToDocument(theme);
  listeners.forEach((listener) => listener());
};

export const subscribe = (listener: () => void): (() => void) => {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
};

export const initTheme = (): void => {
  currentTheme = readStoredTheme();
  applyToDocument(currentTheme);
};
