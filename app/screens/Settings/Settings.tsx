import { useLocation, useNavigate } from "react-router";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { BackButton, Screen, SettingsGroups, Title } from "../../ui";

export const Settings = () => {
  const { t } = useI18n();
  const navigate = useNavigate();
  const { key } = useLocation();

  return (
    <Screen start={<BackButton onClick={() => key === "default" ? navigate(ROUTES.HOME) : navigate(-1)} />}>
      <Title>{t("settings.title")}</Title>
      <SettingsGroups />
    </Screen>
  );
};
