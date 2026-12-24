import { useSyncExternalStore } from "react";
import { getLanguage, setLanguage, subscribe, t, tf, tp, type Language } from "./i18n";

interface I18n {
  lang: Language;
  t: (key: string) => string;
  tf: (key: string, params: Record<string, string | number>) => string;
  tp: (key: string, count: number) => string;
  setLanguage: (language: Language) => void;
}

export const useI18n = (): I18n => {
  const lang = useSyncExternalStore(subscribe, getLanguage);
  return { lang, t, tf, tp, setLanguage };
};
