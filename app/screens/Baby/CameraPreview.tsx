import { useI18n } from "../../core/useI18n";
import { useVideoElement } from "../../core/useVideoElement";

interface CameraPreviewProps {
  stream: MediaStream | null;
  className?: string;
}

export const CameraPreview = ({ stream, className }: CameraPreviewProps) => {
  const { t } = useI18n();
  const { videoRef } = useVideoElement(stream, false);
  return <video ref={videoRef} className={className} autoPlay muted playsInline aria-label={t("baby.previewLabel")} />;
};
