import { getAudioContext, setAudioSessionType } from "./audio";

export interface Siren {
  start: () => void;
  stop: () => void;
  isOn: () => boolean;
}

const LOW_HZ = 600;
const HIGH_HZ = 1200;
const SWEEP_SECONDS = 0.6;
const SIREN_GAIN = 0.8;

interface SirenNodes {
  oscillator: OscillatorNode;
  sweep: OscillatorNode;
  sweepDepth: GainNode;
  gain: GainNode;
  compressor: DynamicsCompressorNode;
}

const build = (context: AudioContext): SirenNodes => {
  const oscillator = context.createOscillator();
  const sweep = context.createOscillator();
  const sweepDepth = context.createGain();
  const gain = context.createGain();
  const compressor = context.createDynamicsCompressor();
  oscillator.type = "square";
  oscillator.frequency.value = (LOW_HZ + HIGH_HZ) / 2;
  sweep.type = "sawtooth";
  sweep.frequency.value = 1 / SWEEP_SECONDS;
  sweepDepth.gain.value = (HIGH_HZ - LOW_HZ) / 2;
  gain.gain.value = SIREN_GAIN;
  sweep.connect(sweepDepth);
  sweepDepth.connect(oscillator.frequency);
  oscillator.connect(gain);
  gain.connect(compressor);
  compressor.connect(context.destination);
  oscillator.start();
  sweep.start();
  return { oscillator, sweep, sweepDepth, gain, compressor };
};

const release = (nodes: SirenNodes): void => {
  nodes.oscillator.stop();
  nodes.sweep.stop();
  nodes.oscillator.disconnect();
  nodes.sweep.disconnect();
  nodes.sweepDepth.disconnect();
  nodes.gain.disconnect();
  nodes.compressor.disconnect();
};

export const createSiren = (): Siren => {
  let nodes: SirenNodes | null = null;
  return {
    start: () => {
      if (nodes) return;
      setAudioSessionType("playback");
      const context = getAudioContext();
      if (!context) return;
      void context.resume().catch(() => undefined);
      nodes = build(context);
    },
    stop: () => {
      if (!nodes) return;
      release(nodes);
      nodes = null;
    },
    isOn: () => nodes !== null,
  };
};

export const siren: Siren = createSiren();
