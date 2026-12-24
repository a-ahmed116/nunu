import { Link } from "react-router";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { useOfflineState } from "../../core/useOfflineState";
import { CotIcon, PhoneWavesIcon, Screen, tileClass } from "../../ui";
import styles from "./Role.module.css";

export const Role = () => {
  const { t } = useI18n();
  const offlineState = useOfflineState();

  return (
    <Screen status={offlineState} footer={t("role.notMedical")}>
      <h1 className={styles.title}>{t("role.title")}</h1>
      <div className={styles.tiles}>
        <Link to={ROUTES.BABY} className={tileClass("primary", `${styles.tile} ${styles.baby}`)}>
          <CotIcon className={styles.icon} />
          <span className={styles.name}>{t("role.baby")}</span>
          <span className={styles.hint}>{t("role.babyHint")}</span>
        </Link>
        <Link to={ROUTES.PARENT} className={tileClass("secondary", `${styles.tile} ${styles.parent}`)}>
          <PhoneWavesIcon className={styles.icon} />
          <span className={styles.name}>{t("role.parent")}</span>
          <span className={styles.hint}>{t("role.parentHint")}</span>
        </Link>
      </div>
    </Screen>
  );
};
