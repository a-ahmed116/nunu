import { faultNameKey, isWarningFault } from "../../../shared/faults";
import { useConnectStore } from "../../core/connectStore";
import type { LinkState } from "../../core/peer";
import { useI18n } from "../../core/useI18n";
import { useSoundLevel } from "../../core/useSoundLevel";
import { useVideoElement } from "../../core/useVideoElement";
import { Button, LevelMeter, StatusTile, Tile, type StatusTileState } from "../../ui";
import styles from "./ParentWatching.module.css";

interface ParentWatchingProps {
  babyName: string;
  link: LinkState;
  stream: MediaStream | null;
  onEnd: () => void;
}

const tileState: Record<LinkState, StatusTileState> = {
  connecting: "connecting",
  live: "live",
  reconnecting: "connecting",
  lost: "fault",
};

export const ParentWatching = ({ babyName, link, stream, onEnd }: ParentWatchingProps) => {
  const { t } = useI18n();
  const { videoRef, hasFrames, soundBlocked, enableSound } = useVideoElement(stream, true);
  const level = useSoundLevel(stream);
  const fault = useConnectStore((state) => state.faults[0]);
  const sirenOn = useConnectStore((state) => state.sirenOn);
  const acknowledgeFault = useConnectStore((state) => state.acknowledgeFault);

  return (
    <div className={styles.watch}>
      <video ref={videoRef} className={styles.video} autoPlay playsInline aria-label={t("parent.videoLabel")} />
      <Tile tone="overlay" className={styles.top}>
        <div className={styles.statusLine}>
          <StatusTile state={fault ? (isWarningFault(fault) ? "attention" : "fault") : tileState[link]} />
          <span className={styles.statusText}>{fault ? t(faultNameKey(fault)) : t(`parent.link.${link}`)}</span>
          <bdi className={styles.babyName}>{babyName}</bdi>
        </div>
        <LevelMeter level={level} label={t("parent.soundLevel")} />
        {sirenOn ? <Button onClick={acknowledgeFault}>{t("parent.stopSiren")}</Button> : null}
      </Tile>
      <div className={styles.center}>
        {hasFrames ? null : (
          <Tile tone="overlay">
            <p className={styles.centerText}>{t("parent.waitingVideo")}</p>
          </Tile>
        )}
        {soundBlocked ? (
          <Button variant="primary" large onClick={enableSound}>
            {t("parent.tapToHear")}
          </Button>
        ) : null}
      </div>
      <Tile tone="overlay" className={styles.bottom}>
        <Button className={styles.end} onClick={onEnd}>
          {t("common.end")}
        </Button>
      </Tile>
    </div>
  );
};
