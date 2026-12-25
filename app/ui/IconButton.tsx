import type { ButtonHTMLAttributes, ReactNode, Ref } from "react";
import styles from "./IconButton.module.css";

interface IconButtonProps extends Omit<ButtonHTMLAttributes<HTMLButtonElement>, "aria-label" | "title"> {
  label: string;
  size?: "medium" | "large";
  ref?: Ref<HTMLButtonElement>;
  children: ReactNode;
}

export const iconButtonClass = styles.button;

export const IconButton = ({ label, size = "medium", className, type = "button", children, ...rest }: IconButtonProps) => (
  <button type={type} aria-label={label} title={label} className={[styles.button, size === "large" && styles.large, className].filter(Boolean).join(" ")} {...rest}>
    {children}
  </button>
);
