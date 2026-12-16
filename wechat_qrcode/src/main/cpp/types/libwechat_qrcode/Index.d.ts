export interface NativeQrPoint {
  x: number;
  y: number;
}

export interface NativeQrResult {
  text: string;
  rawText: ArrayBuffer;
  points: NativeQrPoint[];
  center: NativeQrPoint | null;
}

export interface NativeQrDetectOutcome {
  results: NativeQrResult[];
  candidates: NativeQrPoint[][];
}

export interface NativeDetectOptions {
  data: ArrayBuffer;
  width: number;
  height: number;
  stride: number;
  format: string;
  hasCrop: boolean;
  cropX: number;
  cropY: number;
  cropWidth: number;
  cropHeight: number;
  scaleFactor: number;
}

export const initModels: (
  detectorProto: string,
  detectorModel: string,
  srProto: string,
  srModel: string
) => Promise<void>;

export const detect: (options: NativeDetectOptions) => Promise<NativeQrResult[]>;

export const detectWithCandidates: (
  options: NativeDetectOptions
) => Promise<NativeQrDetectOutcome>;

export const isReady: () => boolean;
