import { useCallback, useEffect, useState } from "react";
import type { StatusMessage } from "../../../shared/peerProtocol";
import { faultNameKey, faultStepKey, isWarningFault } from "../../../shared/faults";
import { useConnectStore } from "../../core/connectStore";
import type { LinkState } from "../../core/peer";
import { EXPOSURE_LIGHT_LEVEL } from "../../core/nightVision";
import { useI18n } from "../../core/useI18n";
import { useSoundLevel } from "../../core/useSoundLevel";
import { useVideoElement } from "../../core/useVideoElement";
import {
  BatteryChip,
  Button,
  CloseIcon,
  FlashIcon,
  IconButton,
  LevelMeter,
  MoonIcon,
  SettingsGroups,
  SettingsIcon,
  Sheet,
  SpeakerIcon,
  SpeakerOffIcon,
  StatusPill,
  type PillTone,
} from "../../ui";
import overlay from "../../ui/overlay.module.css";
import { NightVideo } from "./NightVideo";
import styles from "./ParentWatching.module.css";
import { useBatteryAlert } from "./useBatteryAlert";

interface ParentWatchingProps {
  link: LinkState;
  stream: MediaStream | null;
  onEnd: () => void;
}

interface Request<T> {
  value: T;
  seen: StatusMessage | undefined;
}

const linkTone: Record<LinkState, PillTone> = {
  connecting: "attention",
  live: "live",
  reconnecting: "attention",
  lost: "fault",
};

export const ParentWatching = ({ link, stream, onEnd }: ParentWatchingProps) => {
  const { t, tf } = useI18n();
  const { videoRef, hasFrames, soundBlocked, enableSound } = useVideoElement(stream, true);
  const level = useSoundLevel(stream);
  const fault = useConnectStore((state) => state.faults[0]);
  const sirenOn = useConnectStore((state) => state.sirenOn);
  const acknowledgeFault = useConnectStore((state) => state.acknowledgeFault);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const closeSettings = useCallback(() => setSettingsOpen(false), []);
  const status = useConnectStore((state) => state.peerStatus[state.partners[0] ?? ""]);
  const sendToBaby = useConnectStore((state) => state.sendToBaby);
  const batteryAlert = useBatteryAlert(status);
  const [nightOn, setNightOn] = useState(false);
  const [torchRequest, setTorchRequest] = useState<Request<boolean> | null>(null);
  const [soundOn, setSoundOn] = useState(true);

  const torchOn = torchRequest && torchRequest.seen === status ? torchRequest.value : status?.torch === "on";
  const audible = soundOn && !soundBlocked;

  useEffect(() => {
    if (!soundOn && videoRef.current) videoRef.current.muted = true;
  }, [soundOn, stream, videoRef]);

  const exposureWanted = nightOn && status?.exposure === true && status.light < EXPOSURE_LIGHT_LEVEL;
  useEffect(() => {
    if (exposureWanted) sendToBaby({ t: "light", level: EXPOSURE_LIGHT_LEVEL });
  }, [exposureWanted, sendToBaby]);

  const toggleNight = () => {
    if (nightOn && status?.exposure) sendToBaby({ t: "light", level: 0 });
    setNightOn(!nightOn);
  };

  const toggleTorch = () => {
    setTorchRequest({ value: !torchOn, seen: status });
    sendToBaby({ t: "torch", on: !torchOn });
  };

  const toggleSound = () => {
    setSoundOn(!audible);
    if (!audible) enableSound();
    else if (videoRef.current) videoRef.current.muted = true;
  };

  const warning = fault !== undefined && isWarningFault(fault);
  const tone: PillTone = fault ? (warning ? "attention" : "fault") : linkTone[link];

  return (
    <div className={styles.watch}>
      <video
        ref={videoRef}
        className={styles.video}
        autoPlay
        playsInline
        aria-label={t("parent.videoLabel")}
      />
      {nightOn ? <NightVideo videoRef={videoRef} /> : null}
      <div className={overlay.fadeTop} />
      <div className={overlay.fadeBottom} />
      <div className={styles.top}>
        <div className={styles.topRow}>
          <IconButton className={styles.round} label={t("common.close")} onClick={onEnd}>
            <CloseIcon />
          </IconButton>
          <StatusPill tone={tone}>{fault ? t(faultNameKey(fault)) : t(`parent.link.${link}`)}</StatusPill>
          <IconButton className={styles.round} label={t("settings.open")} onClick={() => setSettingsOpen(true)}>
            <SettingsIcon />
          </IconButton>
        </div>
        <div className={styles.meterRow}>
          <div className={styles.meter}>
            <LevelMeter level={level} label={t("parent.soundLevel")} />
          </div>
          {status && status.battery !== null ? (
            <BatteryChip level={status.battery} charging={status.charging === "charging"} />
          ) : null}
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
        {batteryAlert !== null && (fault === undefined || warning) ? (
          <div role="status" className={`${styles.faultCard} ${styles.warningCard}`}>
            <p className={styles.faultText}>{tf("battery.alert", { n: batteryAlert })}</p>
          </div>
        ) : null}
      </div>
      <div className={styles.center}>
        {hasFrames ? null : <p className={styles.waitingVideo}>{t("parent.waitingVideo")}</p>}
        {soundBlocked && soundOn ? (
          <Button variant="primary" onClick={enableSound}>
            {t("parent.tapToHear")}
          </Button>
        ) : null}
      </div>
      <div className={styles.bottom}>
        <div className={styles.controls}>
          <IconButton size="large" className={styles.round} label={t("parent.nightMode")} aria-pressed={nightOn} onClick={toggleNight}>
            <MoonIcon />
          </IconButton>
          {status && status.torch !== "unsupported" ? (
            <IconButton size="large" className={styles.round} label={t("parent.flash")} aria-pressed={torchOn} onClick={toggleTorch}>
              <FlashIcon />
            </IconButton>
          ) : null}
          <IconButton size="large" className={styles.round} label={t("parent.sound")} aria-pressed={audible} onClick={toggleSound}>
            {audible ? <SpeakerIcon /> : <SpeakerOffIcon />}
          </IconButton>
        </div>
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
