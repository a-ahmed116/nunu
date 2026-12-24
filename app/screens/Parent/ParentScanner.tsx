import { useI18n } from "../../core/useI18n";
import { Button, Notice, Tile } from "../../ui";
import styles from "./Parent.module.css";
import { useQrScanner } from "./useQrScanner";

interface ParentScannerProps {
  onToken: (token: string) => void;
  onCancel: () => void;
}

export const ParentScanner = ({ onToken, onCancel }: ParentScannerProps) => {
  const { t } = useI18n();
  const { videoRef, problem } = useQrScanner(true, onToken);

  return (
    <>
      <Tile tone="secondary" className={styles.scanTile}>
        <video ref={videoRef} className={styles.video} playsInline muted aria-label={t("scanner.preview")} />
        <p className={styles.scanLine}>{t("scanner.title")}</p>
      </Tile>
      {problem ? <Notice>{t(`scanner.${problem}`)}</Notice> : null}
      <Button onClick={onCancel}>{t("common.cancel")}</Button>
    </>
  );
};
