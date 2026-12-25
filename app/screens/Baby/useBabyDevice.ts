import { useCallback, useEffect, useRef, useState } from "react";
import type { ChargingState } from "../../../shared/peerProtocol";
import { watchCharging } from "../../core/battery";
import { BabyStartError, startBabySession, type BabySession } from "../../core/babySession";
import { useConnectStore } from "../../core/connectStore";
import { currentDevice, type DeviceKind } from "../../core/deviceName";
import {
  MediaOpenError,
  openCamera,
  queryCameraPermission,
  stopMedia,
  type MediaErrorCode,
} from "../../core/media";
import type { WakeState } from "../../core/wake";

export interface BabyDevice {
  charging: ChargingState;
  wakeState: WakeState | null;
  failure: MediaErrorCode | null;
  preview: MediaStream | null;
  acquiring: boolean;
  platform: DeviceKind;
  acquireMedia: () => Promise<boolean>;
  releaseMedia: () => void;
  clearFailure: () => void;
}

export const useBabyDevice = (): BabyDevice => {
  const setLocalMedia = useConnectStore((state) => state.setLocalMedia);
  const setStatusProvider = useConnectStore((state) => state.setStatusProvider);
  const setLightControl = useConnectStore((state) => state.setLightControl);
  const [charging, setCharging] = useState<ChargingState>("unknown");
  const [wakeState, setWakeState] = useState<WakeState | null>(null);
  const [failure, setFailure] = useState<MediaErrorCode | null>(null);
  const [preview, setPreview] = useState<MediaStream | null>(null);
  const [acquiring, setAcquiring] = useState(false);
  const sessionPromiseRef = useRef<Promise<BabySession> | null>(null);
  const sessionRef = useRef<BabySession | null>(null);
  const chargingRef = useRef<ChargingState>("unknown");
  const acquiringRef = useRef(false);
  const mediaRequestsRef = useRef(0);
  const [permissionCheck, setPermissionCheck] = useState(0);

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
    let unsubscribeWake = (): void => undefined;
    const pending = startBabySession();
    sessionPromiseRef.current = pending;
    void pending.then((session) => {
      if (cancelled) {
        void session.stop();
        return;
      }
      sessionRef.current = session;
      setWakeState(session.wake.getState());
      unsubscribeWake = session.wake.subscribe(setWakeState);
    });
    return () => {
      cancelled = true;
      unsubscribeWake();
      setLocalMedia(null);
      setStatusProvider(null);
      setLightControl(null);
      const session = sessionRef.current;
      sessionRef.current = null;
      sessionPromiseRef.current = null;
      void session?.stop();
    };
  }, [setLocalMedia, setStatusProvider, setLightControl]);

  useEffect(() => {
    let cancelled = false;
    const requestsAtStart = mediaRequestsRef.current;
    const superseded = (): boolean =>
      cancelled ||
      acquiringRef.current ||
      mediaRequestsRef.current !== requestsAtStart ||
      Boolean(sessionRef.current?.getMedia());
    void (async () => {
      if ((await queryCameraPermission()) === "granted" || superseded()) return;
      try {
        stopMedia(await openCamera("environment"));
      } catch (error) {
        if (!superseded()) setFailure(error instanceof MediaOpenError ? error.code : "unknown");
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [permissionCheck]);

  const releaseMedia = useCallback(() => {
    sessionRef.current?.closeMedia();
    setLocalMedia(null);
    setStatusProvider(null);
    setLightControl(null);
    setPreview(null);
  }, [setLocalMedia, setStatusProvider, setLightControl]);

  const acquireMedia = useCallback(async (): Promise<boolean> => {
    const existing = sessionRef.current?.getMedia();
    if (existing) return true;
    const pending = sessionPromiseRef.current;
    if (!pending) return false;
    mediaRequestsRef.current += 1;
    acquiringRef.current = true;
    setFailure(null);
    setAcquiring(true);
    try {
      const session = await pending;
      const media = await session.openMedia("environment");
      if (sessionRef.current !== session) {
        session.closeMedia();
        return false;
      }
      setLocalMedia(media.tracks);
      setStatusProvider(() => media.getStatus(chargingRef.current));
      setLightControl(media.light);
      setPreview(media.preview);
      return true;
    } catch (error) {
      setFailure(error instanceof BabyStartError ? error.code : "unknown");
      return false;
    } finally {
      acquiringRef.current = false;
      setAcquiring(false);
    }
  }, [setLocalMedia, setStatusProvider, setLightControl]);

  const clearFailure = useCallback(() => {
    setFailure(null);
    setPermissionCheck((check) => check + 1);
  }, []);

  return {
    charging,
    wakeState,
    failure,
    preview,
    acquiring,
    platform: currentDevice(),
    acquireMedia,
    releaseMedia,
    clearFailure,
  };
};
