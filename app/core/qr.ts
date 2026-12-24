import QRCode from "qrcode";
import { QR_QUERY_PARAM, ROUTES } from "./routes";

export interface QrTokenResponse {
  token: string;
  expiresAt: number;
}

interface DetectedBarcode {
  rawValue: string;
}

interface BarcodeDetectorInstance {
  detect: (source: CanvasImageSource) => Promise<DetectedBarcode[]>;
}

interface BarcodeDetectorConstructor {
  new (options?: { formats: string[] }): BarcodeDetectorInstance;
  getSupportedFormats: () => Promise<string[]>;
}

const SCAN_INTERVAL_MS = 250;
const SCAN_EDGE_PX = 480;

export const QR_RENEW_MS = 50_000;

const isTokenResponse = (value: unknown): value is QrTokenResponse =>
  typeof value === "object" &&
  value !== null &&
  typeof (value as QrTokenResponse).token === "string" &&
  typeof (value as QrTokenResponse).expiresAt === "number";

export const requestQrToken = async (id?: string): Promise<QrTokenResponse> => {
  const response = await fetch("/api/qr", {
    method: "POST",
    headers: id ? { "content-type": "application/json" } : undefined,
    body: id ? JSON.stringify({ id }) : undefined,
  });
  if (!response.ok) throw new Error("qr_token_failed");
  const body: unknown = await response.json();
  if (!isTokenResponse(body)) throw new Error("qr_token_invalid");
  return body;
};

export const qrIdFromToken = (token: string): string => token.split(".")[0] ?? "";

export const buildQrUrl = (token: string): string =>
  `${location.origin}${ROUTES.PARENT}?${QR_QUERY_PARAM}=${encodeURIComponent(token)}`;

export const readQrTokenFromUrl = (search: string): string | null => {
  const token = new URLSearchParams(search).get(QR_QUERY_PARAM);
  return token && token.length <= 200 ? token : null;
};

export const renderQr = async (canvas: HTMLCanvasElement, url: string): Promise<void> => {
  await QRCode.toCanvas(canvas, url, {
    margin: 2,
    width: 256,
    errorCorrectionLevel: "M",
    color: { dark: "#0e1a33", light: "#ffffff" },
  });
  canvas.style.removeProperty("width");
  canvas.style.removeProperty("height");
};

export const openScannerCamera = (): Promise<MediaStream> =>
  navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: "environment" } }, audio: false });

const nativeDetectorClass = (): BarcodeDetectorConstructor | null =>
  "BarcodeDetector" in window ? ((window as unknown as { BarcodeDetector: BarcodeDetectorConstructor }).BarcodeDetector) : null;

const createNativeReader = async (): Promise<((video: HTMLVideoElement) => Promise<string | null>) | null> => {
  const Detector = nativeDetectorClass();
  if (!Detector) return null;
  try {
    const formats = await Detector.getSupportedFormats();
    if (!formats.includes("qr_code")) return null;
    const detector = new Detector({ formats: ["qr_code"] });
    return async (video) => (await detector.detect(video))[0]?.rawValue ?? null;
  } catch {
    return null;
  }
};

const createWasmReader = async (): Promise<(video: HTMLVideoElement) => Promise<string | null>> => {
  const [{ readBarcodes, prepareZXingModule }, wasm] = await Promise.all([
    import("zxing-wasm/reader"),
    import("zxing-wasm/reader/zxing_reader.wasm?url"),
  ]);
  await prepareZXingModule({
    overrides: { locateFile: (path: string, prefix: string) => (path.endsWith(".wasm") ? wasm.default : `${prefix}${path}`) },
    fireImmediately: true,
  });
  const canvas = document.createElement("canvas");
  return async (video) => {
    const scale = Math.min(1, SCAN_EDGE_PX / Math.max(video.videoWidth, video.videoHeight, 1));
    canvas.width = Math.max(1, Math.round(video.videoWidth * scale));
    canvas.height = Math.max(1, Math.round(video.videoHeight * scale));
    const context = canvas.getContext("2d", { willReadFrequently: true });
    if (!context) return null;
    context.drawImage(video, 0, 0, canvas.width, canvas.height);
    const results = await readBarcodes(context.getImageData(0, 0, canvas.width, canvas.height), {
      formats: ["QRCode"],
      maxNumberOfSymbols: 1,
    });
    return results.find((result) => result.isValid)?.text ?? null;
  };
};

export const scanQr = async (video: HTMLVideoElement, signal?: AbortSignal): Promise<string> => {
  const read = (await createNativeReader()) ?? (await createWasmReader());
  return new Promise<string>((resolve, reject) => {
    let timer: number | undefined;
    const stop = (): void => window.clearTimeout(timer);
    const tick = async (): Promise<void> => {
      if (signal?.aborted) {
        reject(new DOMException("Aborted", "AbortError"));
        return;
      }
      if (video.readyState >= 2 && video.videoWidth > 0) {
        try {
          const value = await read(video);
          if (value) {
            stop();
            resolve(value);
            return;
          }
        } catch {
          stop();
        }
      }
      timer = window.setTimeout(() => void tick(), SCAN_INTERVAL_MS);
    };
    signal?.addEventListener("abort", () => {
      stop();
      reject(new DOMException("Aborted", "AbortError"));
    });
    void tick();
  });
};

export const tokenFromScannedValue = (value: string): string | null => {
  try {
    const url = new URL(value);
    if (url.origin !== location.origin || url.pathname !== ROUTES.PARENT) return null;
    return readQrTokenFromUrl(url.search);
  } catch {
    return null;
  }
};
