import { Link } from "react-router";
import { ROUTES } from "../core/routes";
import { useI18n } from "../core/useI18n";
import { BackIcon, SettingsIcon } from "./icons";
import { IconButton, iconButtonClass } from "./IconButton";

interface BackButtonProps {
  onClick: () => void;
}

export const BackButton = ({ onClick }: BackButtonProps) => {
  const { t } = useI18n();
  return (
    <IconButton label={t("common.back")} onClick={onClick}>
      <BackIcon />
    </IconButton>
  );
};

export const SettingsLink = () => {
  const { t } = useI18n();
  return (
    <Link to={ROUTES.SETTINGS} className={iconButtonClass} aria-label={t("settings.open")} title={t("settings.open")}>
      <SettingsIcon />
    </Link>
  );
};
