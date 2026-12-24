import styles from "./LevelMeter.module.css";

export const LEVEL_SEGMENTS = 12;

interface LevelMeterProps {
  level: number;
  label: string;
}

const SEGMENT_INDEXES = Array.from({ length: LEVEL_SEGMENTS }, (_, index) => index);

export const LevelMeter = ({ level, label }: LevelMeterProps) => {
  const lit = Math.round(Math.min(1, Math.max(0, level)) * LEVEL_SEGMENTS);
  return (
    <div role="meter" aria-label={label} aria-valuemin={0} aria-valuemax={LEVEL_SEGMENTS} aria-valuenow={lit} className={styles.meter}>
      {SEGMENT_INDEXES.map((index) => (
        <span key={index} className={index < lit ? styles.lit : styles.segment} />
      ))}
    </div>
  );
};
