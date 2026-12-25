import { useCallback, useEffect, useRef } from "react";
import { useNavigate } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { deviceName } from "../../core/deviceName";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { BabyPhonePulse, BackButton, Button, Card, ConnectionNotice, Notice, QrCanvas, Screen, Title } from "../../ui";
import styles from "./Baby.module.css";
import { BabyRunning } from "./BabyRunning";
import { useBabyDevice } from "./useBabyDevice";
import { useBabyQr } from "./useBabyQr";

export const Baby = () => {
  const { t } = useI18n();
  const navigate = useNavigate();
  const device = useBabyDevice();
  const join = useConnectStore((state) => state.join);
  const leave = useConnectStore((state) => state.leave);
  const pending = useConnectStore((state) => state.pending);
  const partners = useConnectStore((state) => state.partners);
  const outcome = useConnectStore((state) => state.outcome);
  const lightLevel = useConnectStore((state) => state.lightLevel);
  const screenFlash = useConnectStore((state) => state.screenFlash);
  const stopFlash = useConnectStore((state) => state.stopFlash);
  const accept = useConnectStore((state) => state.accept);
  const decline = useConnectStore((state) => state.decline);
  const end = useConnectStore((state) => state.end);
  const qr = useBabyQr();

  const { preview, acquiring, failure, acquireMedia, releaseMedia, clearFailure } = device;
  const mediaHeld = preview !== null;
  const goHome = useCallback(() => navigate(ROUTES.HOME), [navigate]);

  useEffect(() => {
    join("baby");
    return () => leave();
  }, [join, leave]);

  useEffect(() => {
    if (mediaHeld && !pending && partners.length === 0 && !acquiring) releaseMedia();
  }, [mediaHeld, pending, partners.length, acquiring, releaseMedia]);

  const handledRequest = useRef<number | null>(null);
  const requestKey = pending?.receivedAt ?? null;
  const requester = pending?.with ?? null;

  useEffect(() => {
    if (requestKey === null || requester === null || handledRequest.current === requestKey) return;
    handledRequest.current = requestKey;
    void (async () => {
      const ready = await acquireMedia();
      if (!ready) {
        decline(requester);
        return;
      }
      if (useConnectStore.getState().pending?.with === requester) accept(requester);
    })();
  }, [requestKey, requester, acquireMedia, accept, decline]);

  if (failure) {
    const key =
      failure === "denied"
        ? device.platform === "android"
          ? "deniedAndroid"
          : "deniedIphone"
        : failure === "not_found"
          ? "notFound"
          : failure === "in_use"
            ? "inUse"
            : "unknown";
    return (
      <Screen start={<BackButton onClick={goHome} />}>
        <Title>{t("baby.mediaError.title")}</Title>
        <Notice fault>{t(`baby.mediaError.${key}`)}</Notice>
        <div className={styles.spacer} />
        <Button variant="primary" block onClick={clearFailure}>
          {t("common.tryAgain")}
        </Button>
      </Screen>
    );
  }

  if (partners.length > 0) {
    return (
      <BabyRunning
        preview={preview}
        parentCount={partners.length}
        battery={device.battery}
        wakeState={device.wakeState ?? "refused"}
        lightLevel={lightLevel}
        screenFlash={screenFlash}
        onStopFlash={stopFlash}
        onEnd={() => {
          partners.forEach((id) => end(id));
          goHome();
        }}
      />
    );
  }

  return (
    <Screen start={<BackButton onClick={goHome} />}>
      <ConnectionNotice />
      {qr.failed ? <Notice>{t("baby.qrFailed")}</Notice> : null}
      {outcome === "expired" || outcome === "cancelled" ? <Notice>{t(`baby.outcome.${outcome}`)}</Notice> : null}
      {qr.visible && qr.url ? (
        <div className={styles.center}>
          <Card paper className={styles.qrCard}>
            <QrCanvas url={qr.url} />
            <p className={styles.qrHint}>{t("baby.qrHint")}</p>
          </Card>
        </div>
      ) : (
        <div className={styles.center}>
          <BabyPhonePulse />
          <h1 className={styles.heading}>{t("baby.waiting")}</h1>
          <p className={styles.name}>
            {t("baby.thisPhone")}: <bdi>{deviceName("baby")}</bdi>
          </p>
          {device.wakeState !== null && device.wakeState !== "held" ? (
            <p className={styles.attention}>{t("baby.running.screenNotHeld")}</p>
          ) : null}
        </div>
      )}
      <Button onClick={qr.toggle}>{qr.visible ? t("baby.hideQr") : t("baby.showQr")}</Button>
    </Screen>
  );
};
