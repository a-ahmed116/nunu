import { useI18n } from "../../core/useI18n";
import { useOfflineState } from "../../core/useOfflineState";
import { useTheme } from "../../core/useTheme";
import { StatusTile } from "../../ui";
import styles from "./Home.module.css";

export const Home = () => {
  const { lang, t, setLanguage } = useI18n();
  const { theme, setTheme } = useTheme();
  const offlineState = useOfflineState();
  const targetLanguage = lang === "ar" ? "en" : "ar";

  return (
    <div className={styles.screen}>
      <header className={styles.topBar}>
        <div className={styles.brand}>
          <span className={styles.wordmark}>{t("app.name")}</span>
          <StatusTile state={offlineState} />
        </div>
        <div className={styles.actions}>
          <button
            type="button"
            className={styles.button}
            onClick={() => setTheme(theme === "dark" ? "light" : "dark")}
          >
            {theme === "dark" ? t("theme.toLight") : t("theme.toDark")}
          </button>
          <button
            type="button"
            className={styles.button}
            lang={targetLanguage}
            onClick={() => setLanguage(targetLanguage)}
          >
            {t("lang.switch")}
          </button>
        </div>
      </header>
      <main className={styles.main}>
        <h1 className={styles.title}>{t("home.title")}</h1>
        <p className={styles.subtitle}>{t("home.subtitle")}</p>
        <section className={styles.field}>
          <p className={styles.soon}>{t("home.soon")}</p>
          <p className={styles.soonDetail}>{t("home.soonDetail")}</p>
          <div className={styles.statusRow}>
            <StatusTile state={offlineState} />
            <span role="status" aria-live="polite">
              {t(`offline.${offlineState}`)}
            </span>
          </div>
        </section>
      </main>
      <footer className={styles.footer}>{t("home.notMedical")}</footer>
    </div>
  );
};
