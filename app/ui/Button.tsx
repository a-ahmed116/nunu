import type { ButtonHTMLAttributes } from "react";
import styles from "./Button.module.css";

type Variant = "primary" | "secondary" | "text" | "light";

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  compact?: boolean;
  block?: boolean;
}

export const Button = ({ variant = "secondary", compact = false, block = false, className, type = "button", ...rest }: ButtonProps) => {
  const classes = [styles.button, styles[variant], compact ? styles.compact : "", block ? styles.block : "", className].filter(Boolean).join(" ");
  return <button type={type} className={classes} {...rest} />;
};
