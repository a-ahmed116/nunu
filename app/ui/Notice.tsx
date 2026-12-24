import type { ReactNode } from "react";
import styles from "./Notice.module.css";

interface NoticeProps {
  fault?: boolean;
  children: ReactNode;
}

export const Notice = ({ fault = false, children }: NoticeProps) => (
  <p role="alert" className={`${styles.notice} ${fault ? styles.fault : ""}`}>
    {children}
  </p>
);
