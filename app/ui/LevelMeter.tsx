import type { CSSProperties } from "react";
import styles from "./LevelMeter.module.css";

interface LevelMeterProps {
  level: number;
  label: string;
}

const PERCENT = 100;

export const LevelMeter = ({ level, label }: LevelMeterProps) => {
  const value = Math.round(Math.min(1, Math.max(0, level)) * PERCENT);
  const fill = { "--level": `${value}%` } as CSSProperties;
  return (
    <div role="meter" aria-label={label} aria-valuemin={0} aria-valuemax={PERCENT} aria-valuenow={value} className={styles.meter} style={fill}>
      <span className={styles.fill} />
    </div>
  );
};
