import type { ChargingState } from "../../../shared/peerProtocol";
import type { DeviceKind } from "../../core/deviceName";
import { useI18n } from "../../core/useI18n";
import { BackButton, Button, Card, CheckRow, Screen, Title, type StatusState } from "../../ui";
import styles from "./Baby.module.css";
import type { BabyDevice } from "./useBabyDevice";

interface BabyReadyProps {
  device: BabyDevice;
  onBack: () => void;
}

const chargingRow = (charging: ChargingState): { state: StatusState; key: string } => {
  if (charging === "charging") return { state: "ready", key: "charging" };
  if (charging === "not_charging") return { state: "attention", key: "notCharging" };
  return { state: "unknown", key: "unknown" };
};

const deniedKey = (platform: DeviceKind): string => (platform === "android" ? "deniedAndroid" : "deniedIphone");

const cameraRow = (device: BabyDevice): { state: StatusState; key: string } => {
  const { failure, permission, platform } = device;
  if (failure?.row === "camera") {
    if (failure.code === "denied") return { state: "attention", key: deniedKey(platform) };
    if (failure.code === "not_found") return { state: "attention", key: "notFound" };
    if (failure.code === "in_use") return { state: "attention", key: "inUse" };
    return { state: "attention", key: "unknown" };
  }
  if (permission === "granted") return { state: "ready", key: "allowed" };
  if (permission === "denied") return { state: "attention", key: deniedKey(platform) };
  return { state: "unknown", key: "prompt" };
};

export const BabyReady = ({ device, onBack }: BabyReadyProps) => {
  const { t } = useI18n();
  const charging = chargingRow(device.charging);
  const camera = cameraRow(device);
  const screenFault = device.failure?.row === "screen" || !device.wakeSupported;

  return (
    <Screen start={<BackButton onClick={onBack} />}>
      <Title>{t("baby.setupTitle")}</Title>
      <Card className={styles.checksCard}>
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
            state={screenFault ? "attention" : "ready"}
            label={t("baby.checks.screen.label")}
            detail={t(screenFault ? "baby.checks.screen.fault" : "baby.checks.screen.ok")}
          />
        </ul>
      </Card>
      <Button variant="text" className={styles.centered} onClick={device.toggleFacing}>
        {t(device.facing === "environment" ? "baby.useFront" : "baby.useBack")}
      </Button>
      <div className={styles.spacer} />
      <Button variant="primary" block disabled={device.starting} onClick={() => void device.start()}>
        {t(device.starting ? "baby.starting" : "baby.start")}
      </Button>
    </Screen>
  );
};
