import type { ReactNode } from "react";
import styles from "./StatusPill.module.css";

export type PillTone = "live" | "attention" | "fault";

interface StatusPillProps {
  tone: PillTone;
  children: ReactNode;
}

export const StatusPill = ({ tone, children }: StatusPillProps) => (
  <div className={`${styles.pill} ${styles[tone]}`}>
    <span className={styles.dot} />
    <span>{children}</span>
  </div>
);
