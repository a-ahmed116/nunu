import { useCallback, useEffect, useState } from "react";
import { useConnectStore } from "../../core/connectStore";
import { buildQrUrl, QR_RENEW_MS, qrIdFromToken, requestQrToken } from "../../core/qr";

interface BabyQr {
  visible: boolean;
  url: string | null;
  failed: boolean;
  toggle: () => void;
}

export const useBabyQr = (): BabyQr => {
  const join = useConnectStore((state) => state.join);
  const [visible, setVisible] = useState(false);
  const [token, setToken] = useState<string | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    if (!visible) return;
    let cancelled = false;
    let timer: number | undefined;

    const start = async (): Promise<void> => {
      try {
        const first = await requestQrToken();
        if (cancelled) return;
        const id = qrIdFromToken(first.token);
        setToken(first.token);
        join("baby", first.token);
        timer = window.setInterval(() => {
          void requestQrToken(id).then(
            (renewed) => {
              if (!cancelled) setToken(renewed.token);
            },
            () => undefined,
          );
        }, QR_RENEW_MS);
      } catch {
        if (cancelled) return;
        setFailed(true);
        setVisible(false);
      }
    };

    void start();
    return () => {
      cancelled = true;
      window.clearInterval(timer);
    };
  }, [visible, join]);

  const toggle = useCallback(() => {
    if (visible) {
      setVisible(false);
      setToken(null);
      join("baby");
      return;
    }
    setFailed(false);
    setVisible(true);
  }, [visible, join]);

  return { visible, url: token ? buildQrUrl(token) : null, failed, toggle };
};
