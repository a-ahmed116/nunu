import type { TorchState } from "../../shared/peerProtocol";
import { getVideoCapabilities } from "./media";

export const TORCH_AUTO_OFF_MS = 60_000;

const EXPOSURE_FROM = 0.4;
const EXPOSURE_SPAN = 0.3;
const NIGHT_LIGHT_FROM = 0.7;
const NIGHT_LIGHT_SPAN = 0.3;
const NIGHT_LIGHT_MAX_OPACITY = 0.9;

export interface BabyLightState {
  light: number;
  torch: TorchState;
  exposure: boolean;
}

export interface BabyLight {
  setLevel: (level: number) => void;
  setTorch: (on: boolean) => void;
  getState: () => BabyLightState;
  stop: () => void;
}

export const exposureValue = (level: number, { max, step }: { max: number; step?: number }): number => {
  const raw = max * Math.min(Math.max(level - EXPOSURE_FROM, 0) / EXPOSURE_SPAN, 1);
  return step ? Math.min(Math.round(raw / step) * step, max) : raw;
};

export const nightLightOpacity = (level: number): number =>
  (NIGHT_LIGHT_MAX_OPACITY * Math.max(level - NIGHT_LIGHT_FROM, 0)) / NIGHT_LIGHT_SPAN;

export const createBabyLight = (videoTrack: MediaStreamTrack): BabyLight => {
  const capabilities = getVideoCapabilities(videoTrack);
  const range = capabilities.exposureCompensation;
  let light = 0;
  let exposure = 0;
  let torchOn = false;
  let torchTimer: number | undefined;

  const apply = async (constraint: Record<string, unknown>): Promise<boolean> => {
    try {
      const current = videoTrack.getConstraints?.() ?? {};
      const advanced = { ...(current.advanced?.[0] ?? {}), ...constraint } as MediaTrackConstraintSet;
      await videoTrack.applyConstraints({ ...current, advanced: [advanced] });
      return true;
    } catch {
      return false;
    }
  };

  const setLevel = (level: number): void => {
    light = level;
    if (!range) return;
    const next = exposureValue(level, range);
    if (next === exposure) return;
    exposure = next;
    void apply({ exposureCompensation: next });
  };

  const setTorch = (on: boolean): void => {
    if (!capabilities.torch) return;
    window.clearTimeout(torchTimer);
    if (on) torchTimer = window.setTimeout(() => setTorch(false), TORCH_AUTO_OFF_MS);
    if (!on && !torchOn) return;
    torchOn = on;
    void apply({ torch: on }).then((applied) => {
      if (!applied && on) torchOn = false;
    });
  };

  return {
    setLevel,
    setTorch,
    getState: () => ({
      light,
      torch: capabilities.torch ? (torchOn ? "on" : "off") : "unsupported",
      exposure: range !== null,
    }),
    stop: () => {
      setLevel(0);
      setTorch(false);
    },
  };
};
