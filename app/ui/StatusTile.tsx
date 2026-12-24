import type { OfflineState } from "../core/offline";
import type { ConnectionState } from "../core/signaling";
import { useI18n } from "../core/useI18n";
import styles from "./StatusTile.module.css";

export type StatusTileState = OfflineState | "live" | "connecting" | "searching" | "offline" | "attention" | "fault" | "unknown";

interface StatusTileProps {
  state: StatusTileState;
}

export const connectionTileState = (connection: ConnectionState): StatusTileState =>
  connection === "open" ? "live" : connection === "connecting" ? "connecting" : "offline";

export const StatusTile = ({ state }: StatusTileProps) => {
  const { t } = useI18n();
  return <span role="img" aria-label={t(`status.${state}`)} className={`${styles.tile} ${styles[state]}`} />;
};
