import type { ReactNode } from "react";
import { Link } from "react-router";
import type { Sensitivity } from "../../shared/peerProtocol";
import type { Language } from "../core/i18n";
import { ROUTES } from "../core/routes";
import { useI18n } from "../core/useI18n";
import { useSettings } from "../core/useSettings";
import type { Theme } from "../core/theme";
import { Card } from "./Card";
import { ChevronIcon } from "./icons";
import { SegmentedControl } from "./SegmentedControl";
import styles from "./SettingsGroups.module.css";

interface GroupProps {
  className?: string;
  children: ReactNode;
}

const PlainGroup = ({ className, children }: GroupProps) => <div className={className}>{children}</div>;

const SENSITIVITIES: Sensitivity[] = ["low", "medium", "high"];
const LANGUAGES: Language[] = ["ar", "en"];
const THEMES: Theme[] = ["dark", "light"];

interface SettingsGroupsProps {
  plain?: boolean;
}

export const SettingsGroups = ({ plain = false }: SettingsGroupsProps) => {
  const { t } = useI18n();
  const settings = useSettings();
  const Group = plain ? PlainGroup : Card;
  const levels = SENSITIVITIES.map((value) => ({ value, label: t(`settings.levels.${value}`) }));

  return (
    <div className={styles.groups}>
      <Group className={styles.card}>
        <SegmentedControl
          legend={t("settings.language")}
          value={settings.language}
          options={LANGUAGES.map((value) => ({ value, label: t(`settings.languages.${value}`), lang: value }))}
          onChange={settings.setLanguage}
        />
        <SegmentedControl
          legend={t("settings.theme")}
          value={settings.theme}
          options={THEMES.map((value) => ({ value, label: t(`theme.${value}`) }))}
          onChange={settings.setTheme}
        />
      </Group>
      <Group className={styles.card}>
        <SegmentedControl legend={t("settings.cry")} value={settings.cry} options={levels} onChange={settings.setCrySensitivity} />
        <SegmentedControl legend={t("settings.move")} value={settings.move} options={levels} onChange={settings.setMoveSensitivity} />
      </Group>
      {plain ? null : (
        <Link to={ROUTES.PRIVACY} className={styles.row}>
          {t("privacy.title")}
          <ChevronIcon className={styles.chevron} />
        </Link>
      )}
    </div>
  );
};
