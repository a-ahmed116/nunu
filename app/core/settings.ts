import type { Sensitivity } from "../../shared/peerProtocol";
import { getLanguage, setLanguage, subscribe as subscribeLanguage, type Language } from "./i18n";
import { getTheme, setTheme, subscribe as subscribeTheme, type Theme } from "./theme";

export interface Settings {
  language: Language;
  theme: Theme;
  cry: Sensitivity;
  move: Sensitivity;
}

const STORAGE_KEY = "nunu.settings";
const DEFAULT_SENSITIVITY: Sensitivity = "medium";
const listeners = new Set<() => void>();

const isSensitivity = (value: unknown): value is Sensitivity => value === "low" || value === "medium" || value === "high";

const readStoredSensitivity = (): { cry: Sensitivity; move: Sensitivity } => {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    const value: unknown = raw === null ? null : JSON.parse(raw);
    if (typeof value !== "object" || value === null) return { cry: DEFAULT_SENSITIVITY, move: DEFAULT_SENSITIVITY };
    const stored = value as Record<string, unknown>;
    return {
      cry: isSensitivity(stored.cry) ? stored.cry : DEFAULT_SENSITIVITY,
      move: isSensitivity(stored.move) ? stored.move : DEFAULT_SENSITIVITY,
    };
  } catch {
    return { cry: DEFAULT_SENSITIVITY, move: DEFAULT_SENSITIVITY };
  }
};

let sensitivity = readStoredSensitivity();
let cached: Settings | null = null;

const persist = (): void => {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(sensitivity));
  } catch {
    return;
  }
};

export const getSettings = (): Settings => {
  const language = getLanguage();
  const theme = getTheme();
  if (!cached || cached.language !== language || cached.theme !== theme || cached.cry !== sensitivity.cry || cached.move !== sensitivity.move) {
    cached = { language, theme, cry: sensitivity.cry, move: sensitivity.move };
  }
  return cached;
};

export const reloadSettings = (): void => {
  sensitivity = readStoredSensitivity();
  listeners.forEach((listener) => listener());
};

const update = (next: { cry: Sensitivity; move: Sensitivity }): void => {
  if (next.cry === sensitivity.cry && next.move === sensitivity.move) return;
  sensitivity = next;
  persist();
  listeners.forEach((listener) => listener());
};

export const setCrySensitivity = (cry: Sensitivity): void => update({ ...sensitivity, cry });

export const setMoveSensitivity = (move: Sensitivity): void => update({ ...sensitivity, move });

export { setLanguage, setTheme };

export const subscribeSettings = (listener: () => void): (() => void) => {
  listeners.add(listener);
  const offLanguage = subscribeLanguage(listener);
  const offTheme = subscribeTheme(listener);
  return () => {
    listeners.delete(listener);
    offLanguage();
    offTheme();
  };
};
