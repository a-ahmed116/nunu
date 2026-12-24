import { useCallback, useState } from "react";
import { faultNameKey, faultStepKey, isWarningFault } from "../../../shared/faults";
import { useConnectStore } from "../../core/connectStore";
import type { LinkState } from "../../core/peer";
import { useI18n } from "../../core/useI18n";
import { useSoundLevel } from "../../core/useSoundLevel";
import { useVideoElement } from "../../core/useVideoElement";
import { Button, CloseIcon, IconButton, LevelMeter, SettingsGroups, SettingsIcon, Sheet } from "../../ui";
import styles from "./ParentWatching.module.css";

interface ParentWatchingProps {
  link: LinkState;
  stream: MediaStream | null;
  onEnd: () => void;
}

type PillTone = "live" | "attention" | "fault";

const linkTone: Record<LinkState, PillTone> = {
  connecting: "attention",
  live: "live",
  reconnecting: "attention",
  lost: "fault",
};

export const ParentWatching = ({ link, stream, onEnd }: ParentWatchingProps) => {
  const { t } = useI18n();
  const { videoRef, hasFrames, soundBlocked, enableSound } = useVideoElement(stream, true);
  const level = useSoundLevel(stream);
  const fault = useConnectStore((state) => state.faults[0]);
  const sirenOn = useConnectStore((state) => state.sirenOn);
  const acknowledgeFault = useConnectStore((state) => state.acknowledgeFault);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const closeSettings = useCallback(() => setSettingsOpen(false), []);

  const warning = fault !== undefined && isWarningFault(fault);
  const tone: PillTone = fault ? (warning ? "attention" : "fault") : linkTone[link];

  return (
    <div className={styles.watch}>
      <video ref={videoRef} className={styles.video} autoPlay playsInline aria-label={t("parent.videoLabel")} />
      <div className={styles.fadeTop} />
      <div className={styles.fadeBottom} />
      <div className={styles.top}>
        <div className={styles.topRow}>
          <IconButton className={styles.round} label={t("common.close")} onClick={onEnd}>
            <CloseIcon />
          </IconButton>
          <div className={`${styles.pill} ${styles[tone]}`}>
            <span className={styles.pillDot} />
            <span>{fault ? t(faultNameKey(fault)) : t(`parent.link.${link}`)}</span>
          </div>
          <IconButton className={styles.round} label={t("settings.open")} onClick={() => setSettingsOpen(true)}>
            <SettingsIcon />
          </IconButton>
        </div>
        <div className={styles.meter}>
          <LevelMeter level={level} label={t("parent.soundLevel")} />
        </div>
        {fault ? (
          <div role="alert" className={`${styles.faultCard} ${warning ? styles.warningCard : ""}`}>
            <p className={styles.faultText}>{t(faultStepKey(fault))}</p>
            {sirenOn ? (
              <Button variant="light" onClick={acknowledgeFault}>
                {t("parent.stopSiren")}
              </Button>
            ) : null}
          </div>
        ) : null}
      </div>
      <div className={styles.center}>
        {hasFrames ? null : <p className={styles.waitingVideo}>{t("parent.waitingVideo")}</p>}
        {soundBlocked ? (
          <Button variant="primary" onClick={enableSound}>
            {t("parent.tapToHear")}
          </Button>
        ) : null}
      </div>
      <div className={styles.bottom}>
        <Button variant="primary" className={styles.end} onClick={onEnd}>
          {t("common.end")}
        </Button>
      </div>
      {settingsOpen ? (
        <Sheet title={t("settings.title")} onClose={closeSettings}>
          <SettingsGroups plain />
        </Sheet>
      ) : null}
    </div>
  );
};
