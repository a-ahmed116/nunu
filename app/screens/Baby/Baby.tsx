import { useEffect, useState } from "react";
import { useNavigate } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { deviceName } from "../../core/deviceName";
import { ROUTES } from "../../core/routes";
import { useCountdown } from "../../core/useCountdown";
import { useI18n } from "../../core/useI18n";
import { useOfflineState } from "../../core/useOfflineState";
import {
  Button,
  CodeDisplay,
  ConnectionNotice,
  Notice,
  QrCanvas,
  Screen,
  StatusTile,
  Tile,
  connectionTileState,
} from "../../ui";
import styles from "./Baby.module.css";
import { useBabyQr } from "./useBabyQr";

export const Baby = () => {
  const { t, tf } = useI18n();
  const navigate = useNavigate();
  const [started, setStarted] = useState(false);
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
  const offlineState = useOfflineState();
  const qr = useBabyQr();
  const secondsLeft = useCountdown(pending?.expiresAt ?? null);

  useEffect(() => {
    if (!started) return;
    join("baby");
    return () => leave();
  }, [started, join, leave]);

  const status = connectionTileState(connection);

  if (!started) {
    return (
      <Screen status={offlineState}>
        <h1 className={styles.title}>{t("baby.title")}</h1>
        <p className={styles.lead}>{t("baby.readyHint")}</p>
        <div className={styles.spacer} />
        <Button variant="primary" large block onClick={() => setStarted(true)}>
          {t("baby.start")}
        </Button>
        <Button variant="text" className={styles.isolated} onClick={() => navigate(ROUTES.HOME)}>
          {t("common.back")}
        </Button>
      </Screen>
    );
  }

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
      <Screen status={status}>
        <ConnectionNotice />
        <Tile tone="primary" className={styles.dominant}>
          <h1 className={styles.heading}>{t("baby.connected")}</h1>
          <ul className={styles.list} aria-label={t("baby.parentPhones")}>
            {partners.map((id) => (
              <li key={id}>{names[id] ?? t("names.parent")}</li>
            ))}
          </ul>
          <div className={styles.statusRow}>
            <StatusTile state={status} />
            <span>{t(`status.${status}`)}</span>
          </div>
        </Tile>
        <Button variant="text" className={styles.isolated} onClick={() => partners.forEach((id) => end(id))}>
          {t("common.end")}
        </Button>
      </Screen>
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
