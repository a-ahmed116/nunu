import { useSyncExternalStore } from "react";
import {
  getSettings,
  setCrySensitivity,
  setLanguage,
  setMoveSensitivity,
  setTheme,
  subscribeSettings,
  type Settings,
} from "./settings";

interface SettingsState extends Settings {
  setLanguage: typeof setLanguage;
  setTheme: typeof setTheme;
  setCrySensitivity: typeof setCrySensitivity;
  setMoveSensitivity: typeof setMoveSensitivity;
}

export const useSettings = (): SettingsState => {
  const settings = useSyncExternalStore(subscribeSettings, getSettings);
  return { ...settings, setLanguage, setTheme, setCrySensitivity, setMoveSensitivity };
};
