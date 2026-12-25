import { useEffect, useRef } from "react";
import { useI18n } from "../../core/useI18n";
import styles from "./LightPanel.module.css";

export const LIGHT_SEND_MS = 200;

interface LightPanelProps {
  level: number;
  exposure: boolean;
  onChange: (level: number) => void;
  onSend: (level: number) => void;
}

const statusKey = (percent: number, exposure: boolean) => {
  if (percent === 0) return "parent.lightOff";
  if (percent >= 75) return "parent.lightNight";
  return percent >= 45 && exposure ? "parent.lightExposure" : "parent.lightBrighten";
};

export const LightPanel = ({ level, exposure, onChange, onSend }: LightPanelProps) => {
  const { t } = useI18n();
  const inputRef = useRef<HTMLInputElement | null>(null);
  const lastSent = useRef(0);
  const percent = Math.round(level * 100);

  useEffect(() => {
    const input = inputRef.current;
    if (!input) return;
    const commit = (): void => onSend(Number(input.value) / 100);
    input.addEventListener("change", commit);
    return () => input.removeEventListener("change", commit);
  }, [onSend]);

  const move = (value: number) => {
    onChange(value);
    const now = Date.now();
    if (now - lastSent.current < LIGHT_SEND_MS) return;
    lastSent.current = now;
    onSend(value);
  };

  return (
    <div className={styles.panel}>
      <p className={styles.label}>{t("parent.light")}</p>
      <input
        ref={inputRef}
        type="range"
        className={styles.slider}
        min={0}
        max={100}
        step={5}
        value={percent}
        aria-label={t("parent.light")}
        onChange={(event) => move(Number(event.target.value) / 100)}
      />
      <p className={styles.status}>{t(statusKey(percent, exposure))}</p>
    </div>
  );
};
