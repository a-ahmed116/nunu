import { useCallback, useEffect, useRef, useState, type CSSProperties } from "react";
import type { ChargingState } from "../../../shared/peerProtocol";
import { useI18n } from "../../core/useI18n";
import type { WakeState } from "../../core/wake";
import { Button, StatusTile } from "../../ui";
import { CameraPreview } from "./CameraPreview";
import styles from "./BabyRunning.module.css";
import { useMovingDot } from "./useMovingDot";

export const PREVIEW_MS = 10_000;

interface BabyRunningProps {
  preview: MediaStream | null;
  parentCount: number;
  charging: ChargingState;
  wakeState: WakeState;
  onEnd: () => void;
}

export const BabyRunning = ({ preview, parentCount, charging, wakeState, onEnd }: BabyRunningProps) => {
  const { t } = useI18n();
  const dot = useMovingDot();
  const [shown, setShown] = useState(false);
  const hideTimer = useRef<number | undefined>(undefined);

  const show = useCallback(() => {
    setShown(true);
    window.clearTimeout(hideTimer.current);
    hideTimer.current = window.setTimeout(() => setShown(false), PREVIEW_MS);
  }, []);

  useEffect(() => () => window.clearTimeout(hideTimer.current), []);

  if (!shown) {
    const position = { "--dot-x": `${dot.x}%`, "--dot-y": `${dot.y}%` } as CSSProperties;
    return (
      <button type="button" className={styles.black} aria-label={t("baby.running.show")} onClick={show}>
        <span className={styles.dot} style={position} />
      </button>
    );
  }

  return <PreviewLayer preview={preview} parentCount={parentCount} charging={charging} wakeState={wakeState} onEnd={onEnd} onTouch={show} />;
};

interface PreviewLayerProps extends BabyRunningProps {
  onTouch: () => void;
}

const PreviewLayer = ({ preview, parentCount, charging, wakeState, onEnd, onTouch }: PreviewLayerProps) => {
  const { t, tp } = useI18n();
  const plugged = charging === "charging";

  return (
    <div className={styles.layer} onPointerDown={onTouch}>
      <CameraPreview stream={preview} className={styles.video} />
      <div className={styles.status}>
        <div className={styles.statusLine}>
          <StatusTile state="live" />
          <span className={styles.statusText}>{tp("baby.running.connected", parentCount)}</span>
        </div>
        <div className={styles.statusLine}>
          <StatusTile state={charging === "unknown" ? "unknown" : plugged ? "ready" : "attention"} />
          <span>{t(`baby.checks.charging.${plugged ? "charging" : charging === "not_charging" ? "notCharging" : "unknown"}`)}</span>
        </div>
        <div className={styles.statusLine}>
          <StatusTile state={wakeState === "held" ? "ready" : "fault"} />
          <span>{t(wakeState === "held" ? "baby.running.screenHeld" : "baby.running.screenNotHeld")}</span>
        </div>
      </div>
      <Button className={styles.end} onClick={onEnd}>
        {t("common.end")}
      </Button>
    </div>
  );
};
