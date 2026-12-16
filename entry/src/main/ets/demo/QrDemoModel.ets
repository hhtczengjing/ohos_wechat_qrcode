import { QrCodeResult, QrPoint } from '@devzeng/wechat_qrcode';

export type SampleId = 'ascii' | 'utf8' | 'multi' | 'none';
export type CropPresetId = 'full' | 'center90' | 'center70' | 'leftHalf' | 'rightHalf';

export interface QrSample {
  id: SampleId;
  title: string;
  description: string;
  rawFile: string;
  cropPresets: CropPresetId[];
}

export interface QrResultView {
  text: string;
  rawByteCount: number;
  rawHexPreview: string;
  points: QrPoint[];
  center: QrPoint | null;
}

export interface QrDetectionRun {
  id: number;
  timeLabel: string;
  sampleTitle: string;
  cropLabel: string;
  scaleLabel: string;
  elapsedMs: number;
  results: QrResultView[];
}

export const HISTORY_LIMIT = 20;
export const RESULT_COLORS: string[] = ['#0A59F7', '#16A34A', '#E11D48', '#D97706'];

export const QR_SAMPLES: QrSample[] = [
  {
    id: 'ascii',
    title: 'ASCII 链接',
    description: '单码 · URL',
    rawFile: 'qr_ascii.png',
    cropPresets: ['full', 'center90', 'center70'],
  },
  {
    id: 'utf8',
    title: '中文文本',
    description: '单码 · 中文',
    rawFile: 'qr_utf8.png',
    cropPresets: ['full', 'center90', 'center70'],
  },
  {
    id: 'multi',
    title: '双码图片',
    description: '双码 · 多结果',
    rawFile: 'qr_multi.png',
    cropPresets: ['full', 'leftHalf', 'rightHalf'],
  },
  {
    id: 'none',
    title: '无码图片',
    description: '空结果 · 无二维码',
    rawFile: 'qr_none.png',
    cropPresets: ['full', 'center90', 'center70'],
  },
];

export function findSample(id: SampleId): QrSample {
  for (let i = 0; i < QR_SAMPLES.length; i++) {
    if (QR_SAMPLES[i].id === id) {
      return QR_SAMPLES[i];
    }
  }
  return QR_SAMPLES[0];
}

export function formatPoint(point: QrPoint | null): string {
  if (point === null) {
    return '无';
  }
  return `(${point.x.toFixed(1)}, ${point.y.toFixed(1)})`;
}

export function formatRawHex(bytes: Uint8Array, limit: number = 24): string {
  const count = Math.min(bytes.length, limit);
  let hex = '';
  for (let i = 0; i < count; i++) {
    const value = bytes[i];
    hex += value < 16 ? `0${value.toString(16)}` : value.toString(16);
  }
  if (bytes.length > limit) {
    hex += '…';
  }
  return hex.toUpperCase();
}

export function toResultViews(results: QrCodeResult[]): QrResultView[] {
  const views: QrResultView[] = [];
  for (let i = 0; i < results.length; i++) {
    const result = results[i];
    views.push({
      text: result.text,
      rawByteCount: result.rawText.length,
      rawHexPreview: formatRawHex(result.rawText),
      points: result.points,
      center: result.center,
    });
  }
  return views;
}

function pad2(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

export function formatClock(date: Date): string {
  return `${pad2(date.getHours())}:${pad2(date.getMinutes())}:${pad2(date.getSeconds())}`;
}

export function formatScale(useDefault: boolean, scaleFactor: number): string {
  return useDefault ? '引擎默认缩放' : `缩放 ${scaleFactor.toFixed(2)}`;
}

export function prependHistory(history: QrDetectionRun[], run: QrDetectionRun): QrDetectionRun[] {
  const next: QrDetectionRun[] = [run];
  for (let i = 0; i < history.length && next.length < HISTORY_LIMIT; i++) {
    next.push(history[i]);
  }
  return next;
}
