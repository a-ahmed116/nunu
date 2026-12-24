import { useEffect, useRef } from "react";
import { renderQr } from "../core/qr";
import { useI18n } from "../core/useI18n";
import styles from "./QrCanvas.module.css";

interface QrCanvasProps {
  url: string;
}

export const QrCanvas = ({ url }: QrCanvasProps) => {
  const { t } = useI18n();
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (canvas) void renderQr(canvas, url);
  }, [url]);

  return <canvas ref={canvasRef} className={styles.qr} data-qr-url={url} role="img" aria-label={t("baby.qrLabel")} />;
};
