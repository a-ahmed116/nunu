export type AudioSessionKind = "playback" | "play-and-record";

interface AudioSessionApi {
  type: string;
}

interface AudioSessionNavigator {
  audioSession?: AudioSessionApi;
}

export interface BabyMix {
  outputTrack: MediaStreamTrack;
  context: AudioContext;
  playBuffer: (buffer: AudioBuffer) => void;
  close: () => void;
}

export interface LevelMeter {
  read: () => number;
  close: () => void;
}

export const RESUME_TIMEOUT_MS = 1000;
const TONE_FREQUENCY_HZ = 440;
const TONE_DURATION_S = 0.3;
const TONE_GAIN = 0.05;
const METER_FLOOR_DB = -60;
const CHIME_NOTES_HZ = [660, 880];
const CHIME_NOTE_S = 0.15;
const CHIME_GAIN = 0.2;

let sharedContext: AudioContext | null = null;

export const getAudioContext = (): AudioContext | null => {
  if (typeof AudioContext === "undefined") return null;
  sharedContext ??= new AudioContext();
  return sharedContext;
};

export const setAudioSessionType = (type: AudioSessionKind): void => {
  const session = (navigator as Navigator & AudioSessionNavigator).audioSession;
  if (session) session.type = type;
};

export const unlockAudio = async (): Promise<AudioContext | null> => {
  const context = getAudioContext();
  if (!context) return null;
  if (context.state !== "running") {
    let timer: ReturnType<typeof setTimeout> | undefined;
    try {
      await Promise.race([
        context.resume(),
        new Promise<void>((resolve) => {
          timer = setTimeout(resolve, RESUME_TIMEOUT_MS);
        }),
      ]);
    } catch {
      return null;
    } finally {
      clearTimeout(timer);
    }
  }
  return context.state === "running" ? context : null;
};

export const createBabyMix = async (micStream: MediaStream): Promise<BabyMix> => {
  const context = await unlockAudio();
  if (!context) throw new Error("audio_blocked");
  const source = context.createMediaStreamSource(micStream);
  const destination = context.createMediaStreamDestination();
  source.connect(destination);
  const outputTrack = destination.stream.getAudioTracks()[0];
  if (!outputTrack) throw new Error("audio_no_output");
  return {
    outputTrack,
    context,
    playBuffer: (buffer) => {
      const player = context.createBufferSource();
      player.buffer = buffer;
      player.connect(destination);
      player.start();
    },
    close: () => {
      source.disconnect();
      outputTrack.stop();
    },
  };
};

export const createLevelMeter = (stream: MediaStream): LevelMeter | null => {
  const context = getAudioContext();
  if (!context || stream.getAudioTracks().length === 0) return null;
  const source = context.createMediaStreamSource(stream);
  const analyser = context.createAnalyser();
  analyser.fftSize = 1024;
  source.connect(analyser);
  const samples = new Float32Array(analyser.fftSize);
  return {
    read: () => {
      analyser.getFloatTimeDomainData(samples);
      let sum = 0;
      for (const sample of samples) sum += sample * sample;
      const rms = Math.sqrt(sum / samples.length);
      const decibels = 20 * Math.log10(Math.max(rms, 1e-6));
      return Math.min(1, Math.max(0, (decibels - METER_FLOOR_DB) / -METER_FLOOR_DB));
    },
    close: () => {
      source.disconnect();
      analyser.disconnect();
    },
  };
};

const playNote = (context: AudioContext, frequency: number, peak: number, start: number, duration: number): void => {
  const oscillator = context.createOscillator();
  const gain = context.createGain();
  oscillator.frequency.value = frequency;
  gain.gain.setValueAtTime(0, start);
  gain.gain.linearRampToValueAtTime(peak, start + 0.03);
  gain.gain.linearRampToValueAtTime(0, start + duration);
  oscillator.connect(gain);
  gain.connect(context.destination);
  oscillator.addEventListener("ended", () => {
    oscillator.disconnect();
    gain.disconnect();
  });
  oscillator.start(start);
  oscillator.stop(start + duration);
};

export const playTestTone = async (): Promise<boolean> => {
  const context = await unlockAudio();
  if (!context) return false;
  playNote(context, TONE_FREQUENCY_HZ, TONE_GAIN, context.currentTime, TONE_DURATION_S);
  return true;
};

export const playBatteryChime = (): void => {
  setAudioSessionType("playback");
  const context = getAudioContext();
  if (!context) return;
  void context.resume().catch(() => undefined);
  CHIME_NOTES_HZ.forEach((frequency, index) =>
    playNote(context, frequency, CHIME_GAIN, context.currentTime + index * CHIME_NOTE_S, CHIME_NOTE_S),
  );
};
