import { useEffect, useRef, useState } from "react";
import { openScannerCamera, scanQr, tokenFromScannedValue } from "../../core/qr";

export type ScannerProblem = "denied" | "invalid" | null;

interface QrScanner {
  videoRef: React.RefObject<HTMLVideoElement | null>;
  problem: ScannerProblem;
}

export const useQrScanner = (active: boolean, onToken: (token: string) => void): QrScanner => {
  const videoRef = useRef<HTMLVideoElement>(null);
  const onTokenRef = useRef(onToken);
  const [problem, setProblem] = useState<ScannerProblem>(null);

  useEffect(() => {
    onTokenRef.current = onToken;
  }, [onToken]);

  useEffect(() => {
    if (!active) return;
    const controller = new AbortController();
    let stream: MediaStream | null = null;

    const run = async (): Promise<void> => {
      try {
        stream = await openScannerCamera();
      } catch {
        if (!controller.signal.aborted) setProblem("denied");
        return;
      }
      const video = videoRef.current;
      if (!video || controller.signal.aborted) {
        stream.getTracks().forEach((track) => track.stop());
        return;
      }
      video.srcObject = stream;
      await video.play().catch(() => undefined);
      while (!controller.signal.aborted) {
        const scanned = await scanQr(video, controller.signal).catch(() => null);
        if (scanned === null) return;
        const token = tokenFromScannedValue(scanned);
        if (token) {
          onTokenRef.current(token);
          return;
        }
        setProblem("invalid");
        await new Promise((resolve) => window.setTimeout(resolve, 1000));
      }
    };

    void run();
    return () => {
      controller.abort();
      stream?.getTracks().forEach((track) => track.stop());
      setProblem(null);
    };
  }, [active]);

  return { videoRef, problem };
};
