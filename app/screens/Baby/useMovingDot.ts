import { useEffect, useState } from "react";

export const DOT_MOVE_MS = 2 * 60 * 1000;
const X_RANGE = [40, 60] as const;
const Y_RANGE = [25, 75] as const;

export interface DotPosition {
  x: number;
  y: number;
}

const randomPercent = ([min, max]: readonly [number, number]): number => min + Math.random() * (max - min);

const randomPosition = (): DotPosition => ({ x: randomPercent(X_RANGE), y: randomPercent(Y_RANGE) });

export const useMovingDot = (): DotPosition => {
  const [position, setPosition] = useState<DotPosition>(randomPosition);

  useEffect(() => {
    const timer = window.setInterval(() => setPosition(randomPosition()), DOT_MOVE_MS);
    return () => window.clearInterval(timer);
  }, []);

  return position;
};
