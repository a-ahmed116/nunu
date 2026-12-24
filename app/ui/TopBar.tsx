import type { ReactNode } from "react";
import styles from "./TopBar.module.css";

interface TopBarProps {
  start?: ReactNode;
  end?: ReactNode;
}

export const TopBar = ({ start, end }: TopBarProps) => (
  <header className={styles.topBar}>
    <div className={styles.slot}>{start}</div>
    <div className={styles.slot}>{end}</div>
  </header>
);
