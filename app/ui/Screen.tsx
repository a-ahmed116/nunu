import type { ReactNode } from "react";
import { TopBar } from "./TopBar";
import styles from "./Screen.module.css";

interface ScreenProps {
  start?: ReactNode;
  end?: ReactNode;
  children: ReactNode;
}

export const Screen = ({ start, end, children }: ScreenProps) => (
  <div className={styles.screen}>
    <TopBar start={start} end={end} />
    <main className={styles.main}>{children}</main>
  </div>
);
