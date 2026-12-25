import { useCallback, useEffect, useRef, useState, type CSSProperties } from "react";
import type { BatteryReading } from "../../core/battery";
import { nightLightOpacity } from "../../core/babyLight";
import { useI18n } from "../../core/useI18n";
import type { WakeState } from "../../core/wake";
import { BatteryChip, Button, StatusPill } from "../../ui";
import chip from "../../ui/Chip.module.css";
import overlay from "../../ui/overlay.module.css";
import { CameraPreview } from "./CameraPreview";
import styles from "./BabyRunning.module.css";
import { useMovingDot } from "./useMovingDot";

export const DIM_AFTER_MS = 30_000;

interface BabyRunningProps {
  preview: MediaStream | null;
  parentCount: number;
  battery: BatteryReading;
  wakeState: WakeState;
  lightLevel: number;
  onEnd: () => void;
}

export const BabyRunning = ({ preview, parentCount, battery, wakeState, lightLevel, onEnd }: BabyRunningProps) => {
  const { t, tp } = useI18n();
  const dot = useMovingDot();
  const [awake, setAwake] = useState(true);
  const dimTimer = useRef<number | undefined>(undefined);

  const restartDimTimer = useCallback(() => {
    window.clearTimeout(dimTimer.current);
    dimTimer.current = window.setTimeout(() => setAwake(false), DIM_AFTER_MS);
  }, []);

  const wake = useCallback(() => {
    setAwake(true);
    restartDimTimer();
  }, [restartDimTimer]);

  useEffect(() => {
    restartDimTimer();
    return () => window.clearTimeout(dimTimer.current);
  }, [restartDimTimer]);

  if (!awake) {
    const position = { "--dot-x": `${dot.x}%`, "--dot-y": `${dot.y}%` } as CSSProperties;
    return (
      <button type="button" className={styles.black} aria-label={t("baby.running.show")} onClick={wake}>
        <span className={styles.nightLight} style={{ opacity: nightLightOpacity(lightLevel) }} data-testid="night-light" />
        <span className={styles.floating} style={position}>
          <span className={styles.floatingLine}>
            <span className={styles.liveDot} />
            <span>{tp("baby.running.connected", parentCount)}</span>
          </span>
          <span>{t("baby.running.tapToShow")}</span>
        </span>
      </button>
    );
  }

  return (
    <div className={styles.layer} onPointerDown={restartDimTimer}>
      <CameraPreview stream={preview} className={styles.video} />
      <div className={overlay.fadeTop} />
      <div className={overlay.fadeBottom} />
      <div className={styles.top}>
        <StatusPill tone="live">{tp("baby.running.connected", parentCount)}</StatusPill>
        <div className={styles.chips}>
          {battery.level === null ? null : <BatteryChip level={battery.level} charging={battery.charging === true} />}
          {wakeState === "held" ? null : <span className={chip.warning}>{t("baby.running.screenNotHeld")}</span>}
        </div>
      </div>
      <Button className={styles.end} onClick={onEnd}>
        {t("common.end")}
      </Button>
    </div>
  );
};
