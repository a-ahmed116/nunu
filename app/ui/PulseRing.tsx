import type { ReactNode } from "react";
import styles from "./PulseRing.module.css";

interface PulseRingProps {
  children?: ReactNode;
}

export const PulseRing = ({ children }: PulseRingProps) => (
  <div className={styles.ring}>
    <span className={styles.wave} />
    <span className={styles.wave} />
    <div className={styles.core}>{children}</div>
  </div>
);
