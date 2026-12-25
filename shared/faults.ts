export type FaultKind = "lost" | "camera" | "mic" | "unplugged" | "screen_off" | "not_charging" | "wake";

export const FAULT_KINDS: readonly FaultKind[] = ["lost", "camera", "mic", "unplugged", "screen_off", "not_charging", "wake"];

export const isFaultKind = (value: unknown): value is FaultKind =>
  typeof value === "string" && (FAULT_KINDS as readonly string[]).includes(value);

export const isWarningFault = (kind: FaultKind): boolean => kind === "not_charging" || kind === "wake";

export const sortFaults = (kinds: Iterable<FaultKind>): FaultKind[] => {
  const present = new Set(kinds);
  return FAULT_KINDS.filter((kind) => present.has(kind));
};

export const faultNameKey = (kind: FaultKind): string => `faults.${kind}.name`;

export const faultStepKey = (kind: FaultKind): string => `faults.${kind}.step`;
