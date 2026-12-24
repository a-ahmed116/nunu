import type { ButtonHTMLAttributes } from "react";
import styles from "./Button.module.css";

type Variant = "primary" | "secondary" | "text";

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  large?: boolean;
  block?: boolean;
}

export const Button = ({ variant = "secondary", large = false, block = false, className, type = "button", ...rest }: ButtonProps) => {
  const classes = [
    styles.button,
    variant === "primary" ? styles.primary : variant === "text" ? styles.text : "",
    large ? styles.large : "",
    block ? styles.block : "",
    className,
  ]
    .filter(Boolean)
    .join(" ");
  return <button type={type} className={classes} {...rest} />;
};
