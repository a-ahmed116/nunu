import type { ReactNode } from "react";
import type { StatusTileState } from "./StatusTile";
import { TopBar } from "./TopBar";
import styles from "./Screen.module.css";

interface ScreenProps {
  status: StatusTileState;
  footer?: ReactNode;
  children: ReactNode;
}

export const Screen = ({ status, footer, children }: ScreenProps) => (
  <div className={styles.screen}>
    <TopBar status={status} />
    <main className={styles.main}>{children}</main>
    {footer ? <footer className={styles.footer}>{footer}</footer> : null}
  </div>
);
