import { useLocation, useNavigate } from "react-router";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { BackButton, Screen, Title } from "../../ui";
import styles from "./Privacy.module.css";

const SECTIONS = ["video", "server", "phone", "tracking", "watch"] as const;

export const Privacy = () => {
  const { t } = useI18n();
  const navigate = useNavigate();
  const { key } = useLocation();

  return (
    <Screen start={<BackButton onClick={() => key === "default" ? navigate(ROUTES.HOME) : navigate(-1)} />}>
      <div className={styles.page}>
        <div>
          <Title>{t("privacy.title")}</Title>
          <p>{t("privacy.intro")}</p>
        </div>
        {SECTIONS.map((section) => (
          <section key={section}>
            <h2 className={styles.heading}>{t(`privacy.${section}Title`)}</h2>
            <p>{t(`privacy.${section}Body`)}</p>
          </section>
        ))}
      </div>
    </Screen>
  );
};
