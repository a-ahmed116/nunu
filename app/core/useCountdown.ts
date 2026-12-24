import { useEffect, useState } from "react";

export const useCountdown = (expiresAt: number | null): number => {
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    if (expiresAt === null) return;
    const timer = window.setInterval(() => setNow(Date.now()), 500);
    return () => window.clearInterval(timer);
  }, [expiresAt]);

  return expiresAt === null ? 0 : Math.max(0, Math.ceil((expiresAt - now) / 1000));
};
