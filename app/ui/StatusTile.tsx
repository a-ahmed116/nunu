import type { OfflineState } from "../core/offline";
import { useI18n } from "../core/useI18n";
import styles from "./StatusTile.module.css";

interface StatusTileProps {
  state: OfflineState;
}

export const StatusTile = ({ state }: StatusTileProps) => {
  const { t } = useI18n();
  return <span role="img" aria-label={t(`status.${state}`)} className={`${styles.tile} ${styles[state]}`} />;
};
