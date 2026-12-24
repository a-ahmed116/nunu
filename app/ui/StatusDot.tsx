import { useI18n } from "../core/useI18n";
import styles from "./StatusDot.module.css";

export type StatusState = "ready" | "live" | "connecting" | "attention" | "fault" | "unknown";

interface StatusDotProps {
  state: StatusState;
}

export const StatusDot = ({ state }: StatusDotProps) => {
  const { t } = useI18n();
  return <span role="img" aria-label={t(`status.${state}`)} className={`${styles.dot} ${styles[state]}`} />;
};
