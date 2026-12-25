import { useEffect, useRef, useState, type RefObject } from "react";
import { startNightVision } from "../../core/nightVision";
import { useI18n } from "../../core/useI18n";
import styles from "./ParentWatching.module.css";

export const NightVideo = ({ videoRef }: { videoRef: RefObject<HTMLVideoElement | null> }) => {
  const { t } = useI18n();
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const [tooDark, setTooDark] = useState(false);

  useEffect(() => {
    if (!videoRef.current || !canvasRef.current) return;
    return startNightVision(videoRef.current, canvasRef.current, setTooDark);
  }, [videoRef]);

  return (
    <>
      <canvas ref={canvasRef} className={styles.night} aria-hidden="true" data-testid="night-video" />
      {tooDark ? (
        <p role="status" className={styles.tooDark}>
          {t("parent.tooDark")}
        </p>
      ) : null}
    </>
  );
};
