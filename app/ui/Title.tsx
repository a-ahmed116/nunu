import type { ReactNode } from "react";
import styles from "./Title.module.css";

interface TitleProps {
  children: ReactNode;
}

export const Title = ({ children }: TitleProps) => <h1 className={styles.title}>{children}</h1>;
