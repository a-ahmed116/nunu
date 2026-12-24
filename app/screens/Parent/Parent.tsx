import { useCallback, useEffect, useState } from "react";
import { useNavigate, useSearchParams } from "react-router";
import { useConnectStore } from "../../core/connectStore";
import { readQrTokenFromUrl } from "../../core/qr";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { Button, CodeDisplay, ConnectionNotice, Screen, StatusTile, Tile, connectionTileState } from "../../ui";
import styles from "./Parent.module.css";
import { ParentNearby } from "./ParentNearby";
import { ParentScanner } from "./ParentScanner";

export const Parent = () => {
  const { t, tf } = useI18n();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const [qrToken, setQrToken] = useState<string | null>(() => readQrTokenFromUrl(searchParams.toString()));
  const [scanning, setScanning] = useState(false);
  const join = useConnectStore((state) => state.join);
  const leave = useConnectStore((state) => state.leave);
  const connection = useConnectStore((state) => state.connection);
  const peers = useConnectStore((state) => state.peers);
  const names = useConnectStore((state) => state.names);
  const pending = useConnectStore((state) => state.pending);
  const partners = useConnectStore((state) => state.partners);
  const outcome = useConnectStore((state) => state.outcome);
  const connectTo = useConnectStore((state) => state.connectTo);
  const cancel = useConnectStore((state) => state.cancel);
  const end = useConnectStore((state) => state.end);
  const clearOutcome = useConnectStore((state) => state.clearOutcome);

  useEffect(() => {
    join("parent", qrToken ?? undefined);
    return () => leave();
  }, [qrToken, join, leave]);

  const handleScanned = useCallback((token: string) => {
    setScanning(false);
    setQrToken(token);
  }, []);

  const status = connectionTileState(connection);

  if (scanning) {
    return (
      <Screen status={status}>
        <ParentScanner onToken={handleScanned} onCancel={() => setScanning(false)} />
      </Screen>
    );
  }

  if (pending) {
    return (
      <Screen status={status}>
        <ConnectionNotice />
        <h1 className={styles.title}>{t("parent.codeTitle")}</h1>
        <Tile tone="secondary" className={styles.codeTile}>
          <CodeDisplay code={pending.code} />
          <p className={styles.codeLine}>{t("parent.codeWaiting")}</p>
        </Tile>
        <Button className={styles.isolated} onClick={() => cancel(pending.with)}>
          {t("common.cancel")}
        </Button>
      </Screen>
    );
  }

  if (partners.length > 0) {
    const babyName = names[partners[0] ?? ""] ?? t("names.baby");
    return (
      <Screen status={status}>
        <ConnectionNotice />
        <Tile tone="primary" className={styles.dominant}>
          <h1 className={styles.heading}>{tf("parent.connectedTo", { name: babyName })}</h1>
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

  if (outcome) {
    return (
      <Screen status={status}>
        <ConnectionNotice />
        <Tile tone="secondary" className={styles.dominant}>
          <h1 className={styles.heading}>{t(`parent.outcome.${outcome}`)}</h1>
        </Tile>
        <Button variant="primary" large block onClick={clearOutcome}>
          {t("common.tryAgain")}
        </Button>
      </Screen>
    );
  }

  return (
    <Screen status={status}>
      <ConnectionNotice />
      <ParentNearby
        babies={peers.filter((peer) => peer.role === "baby")}
        onConnect={connectTo}
        onUseQr={() => setScanning(true)}
      />
      <Button variant="text" className={styles.isolated} onClick={() => navigate(ROUTES.HOME)}>
        {t("common.back")}
      </Button>
    </Screen>
  );
};
