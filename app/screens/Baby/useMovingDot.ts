import { useEffect, useState } from "react";

export const DOT_MOVE_MS = 2 * 60 * 1000;
const MIN_PERCENT = 15;
const MAX_PERCENT = 85;

export interface DotPosition {
  x: number;
  y: number;
}

const randomPercent = (): number => MIN_PERCENT + Math.random() * (MAX_PERCENT - MIN_PERCENT);

const randomPosition = (): DotPosition => ({ x: randomPercent(), y: randomPercent() });

export const useMovingDot = (): DotPosition => {
  const [position, setPosition] = useState<DotPosition>(randomPosition);

  useEffect(() => {
    const timer = window.setInterval(() => setPosition(randomPosition()), DOT_MOVE_MS);
    return () => window.clearInterval(timer);
  }, []);

  return position;
};
