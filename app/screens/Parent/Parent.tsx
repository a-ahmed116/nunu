import { useCallback, useEffect, useRef, useState } from "react";
import { useNavigate, useSearchParams } from "react-router";
import { playTestTone, setAudioSessionType } from "../../core/audio";
import { useConnectStore } from "../../core/connectStore";
import { readQrTokenFromUrl } from "../../core/qr";
import { ROUTES } from "../../core/routes";
import { useI18n } from "../../core/useI18n";
import { BabyPhonePulse, BackButton, Button, ConnectionNotice, Notice, Screen } from "../../ui";
import styles from "./Parent.module.css";
import { ParentNearby } from "./ParentNearby";
import { ParentScanner } from "./ParentScanner";
import { ParentWatching } from "./ParentWatching";

export const CONNECT_TIMEOUT_MS = 15_000;

export const Parent = () => {
  const { t } = useI18n();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const [qrToken, setQrToken] = useState<string | null>(() => readQrTokenFromUrl(searchParams.toString()));
  const [scanning, setScanning] = useState(false);
  const [soundBlocked, setSoundBlocked] = useState(false);
  const attemptTimer = useRef<number | undefined>(undefined);
  const [unreachable, setUnreachable] = useState(false);
  const join = useConnectStore((state) => state.join);
  const leave = useConnectStore((state) => state.leave);
  const peers = useConnectStore((state) => state.peers);
  const links = useConnectStore((state) => state.links);
  const streams = useConnectStore((state) => state.streams);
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

  const babyId = partners[0] ?? null;
  const live = babyId !== null && links[babyId] === "live";

  const stopAttemptTimer = useCallback(() => {
    window.clearTimeout(attemptTimer.current);
    attemptTimer.current = undefined;
  }, []);

  useEffect(() => {
    if (live || outcome) stopAttemptTimer();
  }, [live, outcome, stopAttemptTimer]);

  useEffect(() => stopAttemptTimer, [stopAttemptTimer]);

  const dismissOutcome = useCallback(() => {
    setUnreachable(false);
    clearOutcome();
  }, [clearOutcome]);

  const handleScanned = useCallback((token: string) => {
    setScanning(false);
    setQrToken(token);
  }, []);

  const handleConnect = useCallback(
    async (babyId: string) => {
      setSoundBlocked(false);
      setAudioSessionType("playback");
      if (!(await playTestTone())) {
        setSoundBlocked(true);
        return;
      }
      if (useConnectStore.getState().connection !== "open") return;
      setUnreachable(false);
      stopAttemptTimer();
      attemptTimer.current = window.setTimeout(() => {
        attemptTimer.current = undefined;
        const state = useConnectStore.getState();
        state.partners.forEach((id) => state.end(id));
        if (state.pending) state.cancel(state.pending.with);
        setUnreachable(true);
      }, CONNECT_TIMEOUT_MS);
      connectTo(babyId);
    },
    [connectTo, stopAttemptTimer],
  );

  if (scanning) {
    return (
      <Screen start={<BackButton onClick={() => setScanning(false)} />}>
        <ParentScanner onToken={handleScanned} onCancel={() => setScanning(false)} />
      </Screen>
    );
  }

  if (pending) {
    return (
      <Screen
        start={
          <BackButton
            onClick={() => {
              stopAttemptTimer();
              cancel(pending.with);
            }}
          />
        }
      >
        <ConnectionNotice />
        <div className={styles.center}>
          <BabyPhonePulse />
          <h1 className={styles.heading}>{t("parent.link.connecting")}</h1>
        </div>
      </Screen>
    );
  }

  if (partners.length > 0) {
    const id = partners[0] ?? "";
    return (
      <ParentWatching
        link={links[id] ?? "connecting"}
        stream={streams[id] ?? null}
        onEnd={() => {
          stopAttemptTimer();
          partners.forEach((id) => end(id));
        }}
      />
    );
  }

  const shownOutcome = unreachable ? "unreachable" : outcome;
  if (shownOutcome) {
    return (
      <Screen start={<BackButton onClick={dismissOutcome} />}>
        <ConnectionNotice />
        <div className={styles.center}>
          <h1 className={styles.heading}>{t(`parent.outcome.${shownOutcome}`)}</h1>
        </div>
        <Button variant="primary" block onClick={dismissOutcome}>
          {t("common.tryAgain")}
        </Button>
      </Screen>
    );
  }

  return (
    <Screen start={<BackButton onClick={() => navigate(ROUTES.HOME)} />}>
      <ConnectionNotice />
      {soundBlocked ? <Notice>{t("parent.soundBlocked")}</Notice> : null}
      <ParentNearby
        babies={peers.filter((peer) => peer.role === "baby")}
        onConnect={(babyId) => void handleConnect(babyId)}
        onUseQr={() => setScanning(true)}
      />
    </Screen>
  );
};
