import { useSyncExternalStore } from "react";
import { getLanguage, setLanguage, subscribe, t, type Language } from "./i18n";

interface I18n {
  lang: Language;
  t: (key: string) => string;
  setLanguage: (language: Language) => void;
}

export const useI18n = (): I18n => {
  const lang = useSyncExternalStore(subscribe, getLanguage);
  return { lang, t, setLanguage };
};
