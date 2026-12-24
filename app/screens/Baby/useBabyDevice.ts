import { useCallback, useEffect, useRef, useState } from "react";
import type { ChargingState } from "../../../shared/peerProtocol";
import { watchCharging } from "../../core/battery";
import { BabyStartError, startBabySession, type BabySession, type StartFailureRow } from "../../core/babySession";
import { useConnectStore } from "../../core/connectStore";
import { currentDevice, type DeviceKind } from "../../core/deviceName";
import { isWakeLockSupported, type WakeState } from "../../core/wake";
import { queryCameraPermission, type CameraPermission, type Facing, type MediaErrorCode } from "../../core/media";

export interface BabyFailure {
  row: StartFailureRow;
  code: MediaErrorCode | "wake";
}

export interface BabyDevice {
  started: boolean;
  starting: boolean;
  facing: Facing;
  charging: ChargingState;
  permission: CameraPermission;
  wakeSupported: boolean;
  wakeState: WakeState;
  failure: BabyFailure | null;
  preview: MediaStream | null;
  platform: DeviceKind;
  toggleFacing: () => void;
  start: () => Promise<void>;
  stop: () => void;
}

export const useBabyDevice = (): BabyDevice => {
  const setLocalMedia = useConnectStore((state) => state.setLocalMedia);
  const setStatusProvider = useConnectStore((state) => state.setStatusProvider);
  const [started, setStarted] = useState(false);
  const [starting, setStarting] = useState(false);
  const [facing, setFacing] = useState<Facing>("environment");
  const [charging, setCharging] = useState<ChargingState>("unknown");
  const [permission, setPermission] = useState<CameraPermission>("prompt");
  const [wakeState, setWakeState] = useState<WakeState>("refused");
  const [failure, setFailure] = useState<BabyFailure | null>(null);
  const [preview, setPreview] = useState<MediaStream | null>(null);
  const sessionRef = useRef<BabySession | null>(null);
  const chargingRef = useRef<ChargingState>("unknown");
  const unwatchWakeRef = useRef<() => void>(() => undefined);

  useEffect(
    () =>
      watchCharging((next) => {
        chargingRef.current = next;
        setCharging(next);
      }),
    [],
  );

  useEffect(() => {
    let cancelled = false;
    void queryCameraPermission().then((next) => {
      if (!cancelled) setPermission(next);
    });
    return () => {
      cancelled = true;
    };
  }, []);

  const stop = useCallback(() => {
    unwatchWakeRef.current();
    const session = sessionRef.current;
    sessionRef.current = null;
    setLocalMedia(null);
    setStatusProvider(null);
    void session?.stop();
  }, [setLocalMedia, setStatusProvider]);

  useEffect(() => stop, [stop]);

  const start = useCallback(async () => {
    setFailure(null);
    setStarting(true);
    try {
      const session = await startBabySession(facing);
      sessionRef.current = session;
      setLocalMedia(session.tracks);
      setStatusProvider(() => session.getStatus(chargingRef.current));
      setWakeState(session.wake.getState());
      unwatchWakeRef.current = session.wake.subscribe(setWakeState);
      setPreview(session.preview);
      setStarted(true);
    } catch (error) {
      setFailure(error instanceof BabyStartError ? { row: error.row, code: error.code } : { row: "camera", code: "unknown" });
    } finally {
      setStarting(false);
    }
  }, [facing, setLocalMedia, setStatusProvider]);

  const toggleFacing = useCallback(() => setFacing((current) => (current === "environment" ? "user" : "environment")), []);

  return {
    started,
    starting,
    facing,
    charging,
    permission,
    wakeSupported: isWakeLockSupported(),
    wakeState,
    failure,
    preview,
    platform: currentDevice(),
    toggleFacing,
    start,
    stop,
  };
};
