import type { ChargingState } from "../../../shared/peerProtocol";
import type { DeviceKind } from "../../core/deviceName";
import { useI18n } from "../../core/useI18n";
import { useOfflineState } from "../../core/useOfflineState";
import { Button, CheckRow, Screen, Tile, type StatusTileState } from "../../ui";
import styles from "./Baby.module.css";
import type { BabyDevice } from "./useBabyDevice";

interface BabyReadyProps {
  device: BabyDevice;
  onBack: () => void;
}

const chargingRow = (charging: ChargingState): { state: StatusTileState; key: string } => {
  if (charging === "charging") return { state: "ready", key: "charging" };
  if (charging === "not_charging") return { state: "attention", key: "notCharging" };
  return { state: "unknown", key: "unknown" };
};

const deniedKey = (platform: DeviceKind): string => (platform === "android" ? "deniedAndroid" : "deniedIphone");

const cameraRow = (device: BabyDevice): { state: StatusTileState; key: string } => {
  const { failure, permission, platform } = device;
  if (failure?.row === "camera") {
    if (failure.code === "denied") return { state: "fault", key: deniedKey(platform) };
    if (failure.code === "not_found") return { state: "fault", key: "notFound" };
    if (failure.code === "in_use") return { state: "fault", key: "inUse" };
    return { state: "fault", key: "unknown" };
  }
  if (permission === "granted") return { state: "ready", key: "allowed" };
  if (permission === "denied") return { state: "fault", key: deniedKey(platform) };
  return { state: "unknown", key: "prompt" };
};

export const BabyReady = ({ device, onBack }: BabyReadyProps) => {
  const { t } = useI18n();
  const offlineState = useOfflineState();
  const charging = chargingRow(device.charging);
  const camera = cameraRow(device);
  const screenFault = device.failure?.row === "screen" || !device.wakeSupported;

  return (
    <Screen status={offlineState}>
      <h1 className={styles.title}>{t("baby.setupTitle")}</h1>
      <Tile tone="secondary" className={styles.checksTile}>
        <ul className={styles.checks}>
          <CheckRow
            state={charging.state}
            label={t("baby.checks.charging.label")}
            detail={t(`baby.checks.charging.${charging.key}`)}
          />
          <CheckRow
            state={camera.state}
            label={t("baby.checks.camera.label")}
            detail={t(`baby.checks.camera.${camera.key}`)}
          />
          <CheckRow
            state={screenFault ? "fault" : "ready"}
            label={t("baby.checks.screen.label")}
            detail={t(screenFault ? "baby.checks.screen.fault" : "baby.checks.screen.ok")}
          />
        </ul>
      </Tile>
      <Button variant="text" className={styles.centered} onClick={device.toggleFacing}>
        {t(device.facing === "environment" ? "baby.useFront" : "baby.useBack")}
      </Button>
      <div className={styles.spacer} />
      <Button variant="primary" large block disabled={device.starting} onClick={() => void device.start()}>
        {t(device.starting ? "baby.starting" : "baby.start")}
      </Button>
      <Button variant="text" className={styles.isolated} onClick={onBack}>
        {t("common.back")}
      </Button>
    </Screen>
  );
};
