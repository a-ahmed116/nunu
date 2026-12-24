import { useI18n } from "../core/useI18n";
import { useTheme } from "../core/useTheme";
import { Button } from "./Button";
import { StatusTile, type StatusTileState } from "./StatusTile";
import styles from "./TopBar.module.css";

interface TopBarProps {
  status: StatusTileState;
}

export const TopBar = ({ status }: TopBarProps) => {
  const { lang, t, setLanguage } = useI18n();
  const { theme, setTheme } = useTheme();
  const targetLanguage = lang === "ar" ? "en" : "ar";

  return (
    <header className={styles.topBar}>
      <div className={styles.brand}>
        <span className={styles.wordmark}>{t("app.name")}</span>
        <StatusTile state={status} />
      </div>
      <div className={styles.actions}>
        <Button onClick={() => setTheme(theme === "dark" ? "light" : "dark")}>
          {theme === "dark" ? t("theme.toLight") : t("theme.toDark")}
        </Button>
        <Button lang={targetLanguage} onClick={() => setLanguage(targetLanguage)}>
          {t("lang.switch")}
        </Button>
      </div>
    </header>
  );
};
