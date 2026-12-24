import { useEffect, useState } from "react";
import { CODE_TTL_MS } from "../../shared/protocol";

export const useCountdown = (receivedAt: number | null): number => {
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    if (receivedAt === null) return;
    const timer = window.setInterval(() => setNow(Date.now()), 500);
    return () => window.clearInterval(timer);
  }, [receivedAt]);

  if (receivedAt === null) return 0;
  const remainingMs = CODE_TTL_MS - (now - receivedAt);
  return Math.min(CODE_TTL_MS / 1000, Math.max(0, Math.ceil(remainingMs / 1000)));
};
