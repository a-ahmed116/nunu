import { Link } from "react-router";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { BabyPhoneIllustration, ChevronIcon, LanguagePill, ParentPhoneIllustration, Screen, SettingsLink, Title } from "../../ui";
import styles from "./Role.module.css";

export const Role = () => {
  const { t } = useI18n();

  return (
    <Screen start={<LanguagePill />} end={<SettingsLink />}>
      <Title>{t("role.title")}</Title>
      <div className={styles.cards}>
        <Link to={ROUTES.BABY} className={styles.card}>
          <span className={styles.art}>
            <BabyPhoneIllustration className={styles.illustration} />
          </span>
          <span className={styles.text}>
            <span className={styles.copy}>
              <span className={styles.name}>{t("role.baby")}</span>
              <span className={styles.hint}>{t("role.babyHint")}</span>
            </span>
            <ChevronIcon className={styles.chevron} />
          </span>
        </Link>
        <Link to={ROUTES.PARENT} className={styles.card}>
          <span className={styles.art}>
            <ParentPhoneIllustration className={styles.illustration} />
          </span>
          <span className={styles.text}>
            <span className={styles.copy}>
              <span className={styles.name}>{t("role.parent")}</span>
              <span className={styles.hint}>{t("role.parentHint")}</span>
            </span>
            <ChevronIcon className={styles.chevron} />
          </span>
        </Link>
      </div>
    </Screen>
  );
};
