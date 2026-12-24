import { useI18n } from "../core/useI18n";
import styles from "./LanguagePill.module.css";

export const LanguagePill = () => {
  const { lang, t, setLanguage } = useI18n();
  const target = lang === "ar" ? "en" : "ar";
  return (
    <button type="button" lang={target} className={styles.pill} onClick={() => setLanguage(target)}>
      {t("lang.switch")}
    </button>
  );
};
