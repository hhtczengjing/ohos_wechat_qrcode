export type QrPixelFormat = 'GRAY_8' | 'RGB_888' | 'RGBA_8888' | 'BGRA_8888';

export interface QrPoint {
  x: number;
  y: number;
}

export interface QrRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface QrFrame {
  data: ArrayBuffer;
  width: number;
  height: number;
  format: QrPixelFormat;
  /** Number of bytes per row. Defaults to width * bytesPerPixel. */
  stride?: number;
}

export interface QrDetectOptions {
  /** Crop in original-image pixel coordinates. Results are mapped back to the full image. */
  crop?: QrRect;
  /** Detector scale factor in (0, 1]. Omit it to use the engine default. */
  scaleFactor?: number;
}

export interface QrCodeResult {
  /** UTF-8 text with malformed byte sequences replaced by U+FFFD. */
  text: string;
  /** Original bytes, including embedded NUL characters or non-UTF-8 content. */
  rawText: Uint8Array;
  /** Four corners in original-image coordinates. Empty when unavailable. */
  points: QrPoint[];
  center: QrPoint | null;
}

export interface QrDetectOutcome {
  /** Successfully decoded QR codes. */
  results: QrCodeResult[];
  /**
   * Raw detector quads in original-image coordinates. Empty when at least one
   * code was decoded or the detector found no plausible QR region.
   */
  candidates: QrPoint[][];
}
