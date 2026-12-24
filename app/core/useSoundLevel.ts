import { useEffect, useState } from "react";
import { createLevelMeter } from "./audio";

const MIN_FRAME_GAP_MS = 1000 / 15;

export const useSoundLevel = (stream: MediaStream | null): number => {
  const [reading, setReading] = useState<{ stream: MediaStream; level: number } | null>(null);

  useEffect(() => {
    if (!stream) return;
    const meter = createLevelMeter(stream);
    if (!meter) return;
    let frame = 0;
    let lastAt = 0;
    const tick = (now: number): void => {
      if (now - lastAt >= MIN_FRAME_GAP_MS) {
        lastAt = now;
        setReading({ stream, level: meter.read() });
      }
      frame = window.requestAnimationFrame(tick);
    };
    frame = window.requestAnimationFrame(tick);
    return () => {
      window.cancelAnimationFrame(frame);
      meter.close();
    };
  }, [stream]);

  return stream !== null && reading?.stream === stream ? reading.level : 0;
};
