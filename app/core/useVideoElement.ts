import { useCallback, useEffect, useRef, useState, type RefObject } from "react";

interface VideoBinding {
  videoRef: RefObject<HTMLVideoElement | null>;
  hasFrames: boolean;
  soundBlocked: boolean;
  enableSound: () => void;
}

export const useVideoElement = (stream: MediaStream | null, withSound: boolean): VideoBinding => {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const [framedStream, setFramedStream] = useState<MediaStream | null>(null);
  const [blockedStream, setBlockedStream] = useState<MediaStream | null>(null);

  useEffect(() => {
    const element = videoRef.current;
    if (!element || !stream) return;
    const markFrames = (): void => {
      if (element.videoWidth > 0) setFramedStream(stream);
    };
    element.srcObject = stream;
    element.muted = !withSound;
    const events = ["loadeddata", "playing", "resize"] as const;
    events.forEach((name) => element.addEventListener(name, markFrames));
    element.play().catch((error: unknown) => {
      if (!withSound || !(error instanceof DOMException) || error.name !== "NotAllowedError") return;
      element.muted = true;
      setBlockedStream(stream);
      element.play().catch(() => undefined);
    });
    return () => {
      events.forEach((name) => element.removeEventListener(name, markFrames));
      element.srcObject = null;
    };
  }, [stream, withSound]);

  const enableSound = useCallback(() => {
    const element = videoRef.current;
    if (!element) return;
    element.muted = false;
    element.play().then(
      () => setBlockedStream(null),
      () => undefined,
    );
  }, []);

  return {
    videoRef,
    hasFrames: stream !== null && framedStream === stream,
    soundBlocked: stream !== null && blockedStream === stream,
    enableSound,
  };
};
