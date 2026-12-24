import type { ReactNode } from "react";
import styles from "./Tile.module.css";

export type TileTone = "primary" | "secondary" | "light" | "overlay";

export const tileClass = (tone: TileTone, extra?: string): string =>
  [styles.tile, styles[tone], extra].filter(Boolean).join(" ");

interface TileProps {
  tone: TileTone;
  className?: string;
  children: ReactNode;
}

export const Tile = ({ tone, className, children }: TileProps) => (
  <section className={tileClass(tone, className)}>{children}</section>
);
