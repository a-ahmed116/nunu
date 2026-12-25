import { useCallback, useEffect, useState } from "react";
import type { StatusMessage } from "../../../shared/peerProtocol";
import { faultNameKey, faultStepKey, isWarningFault } from "../../../shared/faults";
import { useConnectStore } from "../../core/connectStore";
import type { LinkState } from "../../core/peer";
import { useI18n } from "../../core/useI18n";
import { useSoundLevel } from "../../core/useSoundLevel";
import { useVideoElement } from "../../core/useVideoElement";
import {
  BatteryChip,
  BulbIcon,
  Button,
  CloseIcon,
  FlashIcon,
  IconButton,
  LevelMeter,
  SettingsGroups,
  SettingsIcon,
  Sheet,
  SpeakerIcon,
  SpeakerOffIcon,
  StatusPill,
  type PillTone,
} from "../../ui";
import overlay from "../../ui/overlay.module.css";
import { LightPanel } from "./LightPanel";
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

const videoBrightness = (level: number): number => 1 + 1.5 * Math.min(level / 0.4, 1);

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
  const [lightOpen, setLightOpen] = useState(false);
  const [lightRequest, setLightRequest] = useState<Request<number> | null>(null);
  const [torchRequest, setTorchRequest] = useState<Request<boolean> | null>(null);
  const [soundOn, setSoundOn] = useState(true);

  const lightLevel = lightRequest && (lightOpen || lightRequest.seen === status) ? lightRequest.value : (status?.light ?? 0);
  const torchOn = torchRequest && torchRequest.seen === status ? torchRequest.value : status?.torch === "on";
  const audible = soundOn && !soundBlocked;

  useEffect(() => {
    if (!soundOn && videoRef.current) videoRef.current.muted = true;
  }, [soundOn, stream, videoRef]);

  const toggleLight = () => {
    if (!lightOpen) setLightRequest({ value: lightLevel, seen: status });
    setLightOpen(!lightOpen);
  };

  const changeLight = useCallback(
    (value: number) => setLightRequest({ value, seen: status }),
    [status],
  );

  const sendLight = useCallback((level: number) => sendToBaby({ t: "light", level }), [sendToBaby]);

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
        style={lightLevel > 0 ? { filter: `brightness(${videoBrightness(lightLevel)})` } : undefined}
        autoPlay
        playsInline
        aria-label={t("parent.videoLabel")}
        onClick={() => setLightOpen(false)}
      />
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
        {lightOpen ? (
          <LightPanel level={lightLevel} exposure={status?.exposure === true} onChange={changeLight} onSend={sendLight} />
        ) : null}
        <div className={styles.controls}>
          <IconButton size="large" className={styles.round} label={t("parent.light")} aria-pressed={lightLevel > 0} onClick={toggleLight}>
            <BulbIcon />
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
