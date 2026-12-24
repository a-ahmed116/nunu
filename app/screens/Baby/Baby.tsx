import { useEffect } from "react";
import { useNavigate } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { deviceName } from "../../core/deviceName";
import { ROUTES } from "../../core/routes";
import { useCountdown } from "../../core/useCountdown";
import { useI18n } from "../../core/useI18n";
import { Button, CodeDisplay, ConnectionNotice, Notice, QrCanvas, Screen, StatusTile, Tile, connectionTileState } from "../../ui";
import styles from "./Baby.module.css";
import { BabyReady } from "./BabyReady";
import { BabyRunning } from "./BabyRunning";
import { CameraPreview } from "./CameraPreview";
import { useBabyDevice } from "./useBabyDevice";
import { useBabyQr } from "./useBabyQr";

export const Baby = () => {
  const { t, tf } = useI18n();
  const navigate = useNavigate();
  const device = useBabyDevice();
  const { started } = device;
  const join = useConnectStore((state) => state.join);
  const leave = useConnectStore((state) => state.leave);
  const connection = useConnectStore((state) => state.connection);
  const pending = useConnectStore((state) => state.pending);
  const partners = useConnectStore((state) => state.partners);
  const names = useConnectStore((state) => state.names);
  const outcome = useConnectStore((state) => state.outcome);
  const accept = useConnectStore((state) => state.accept);
  const decline = useConnectStore((state) => state.decline);
  const end = useConnectStore((state) => state.end);
  const qr = useBabyQr();
  const secondsLeft = useCountdown(pending?.receivedAt ?? null);

  useEffect(() => {
    if (!started) return;
    join("baby");
    return () => leave();
  }, [started, join, leave]);

  const status = connectionTileState(connection);

  if (!started) return <BabyReady device={device} onBack={() => navigate(ROUTES.HOME)} />;

  if (pending) {
    const parentName = names[pending.with] ?? t("names.parent");
    return (
      <Screen status={status}>
        <h1 className={styles.title}>{t("baby.requestTitle")}</h1>
        <Tile tone="secondary" className={styles.requestTile}>
          <p className={styles.parentName}>{parentName}</p>
          <CodeDisplay code={pending.code} />
          <p className={styles.countdown}>{tf("baby.expiresIn", { n: secondsLeft })}</p>
        </Tile>
        <Button variant="primary" large block className={styles.accept} onClick={() => accept(pending.with)}>
          {t("common.accept")}
        </Button>
        <Button variant="text" className={styles.isolated} onClick={() => decline(pending.with)}>
          {t("common.decline")}
        </Button>
      </Screen>
    );
  }

  if (partners.length > 0) {
    return (
      <BabyRunning
        preview={device.preview}
        parentCount={partners.length}
        charging={device.charging}
        wakeState={device.wakeState}
        onEnd={() => {
          partners.forEach((id) => end(id));
          navigate(ROUTES.HOME);
        }}
      />
    );
  }

  return (
    <Screen status={status}>
      <ConnectionNotice />
      {qr.failed ? <Notice>{t("baby.qrFailed")}</Notice> : null}
      {outcome === "expired" || outcome === "cancelled" ? <Notice>{t(`baby.outcome.${outcome}`)}</Notice> : null}
      {qr.visible && qr.url ? (
        <Tile tone="light" className={styles.qrTile}>
          <QrCanvas url={qr.url} />
          <p className={styles.qrHint}>{t("baby.qrHint")}</p>
        </Tile>
      ) : (
        <Tile tone="primary" className={styles.dominant}>
          <CameraPreview stream={device.preview} className={styles.preview} />
          <h1 className={styles.heading}>{t("baby.waiting")}</h1>
          <p className={styles.name}>
            {t("baby.thisPhone")}: <bdi>{deviceName("baby")}</bdi>
          </p>
          <div className={styles.statusRow}>
            <StatusTile state={status} />
            <span>{t(`status.${status}`)}</span>
          </div>
        </Tile>
      )}
      <Button onClick={qr.toggle}>{qr.visible ? t("baby.hideQr") : t("baby.showQr")}</Button>
    </Screen>
  );
};
