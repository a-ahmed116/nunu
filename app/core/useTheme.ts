import { useSyncExternalStore } from "react";
import { getTheme, setTheme, subscribe, type Theme } from "./theme";

interface ThemeState {
  theme: Theme;
  setTheme: (theme: Theme) => void;
}

export const useTheme = (): ThemeState => {
  const theme = useSyncExternalStore(subscribe, getTheme);
  return { theme, setTheme };
};
