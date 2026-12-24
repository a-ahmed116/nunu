import type { ReactNode } from "react";
import styles from "./Card.module.css";

interface CardProps {
  paper?: boolean;
  className?: string;
  children: ReactNode;
}

export const Card = ({ paper = false, className, children }: CardProps) => (
  <section className={[styles.card, paper ? styles.paper : "", className].filter(Boolean).join(" ")}>{children}</section>
);
