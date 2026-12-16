import { QrCodeResult, QrPoint } from '@devzeng/wechat_qrcode';

export type SampleId = 'ascii' | 'utf8' | 'multi' | 'none';
export type CropPresetId = 'full' | 'center90' | 'center70' | 'leftHalf' | 'rightHalf';

export const ASCII_EXPECTED_TEXT = 'https://example.com/scankit?from=ohos';
export const UTF8_EXPECTED_TEXT = '鸿蒙微信二维码识别';

export interface QrSample {
  id: SampleId;
  title: string;
  description: string;
  rawFile: string;
  cropPresets: CropPresetId[];
  expectedTexts: string[];
}

export interface QrResultView {
  text: string;
  rawByteCount: number;
  rawHexPreview: string;
  points: QrPoint[];
  center: QrPoint | null;
}

export interface QrComparison {
  passed: boolean;
  matchedCount: number;
  actualCount: number;
  requireAllExpected: boolean;
  resultMatched: boolean[];
  missing: string[];
  unexpected: string[];
}

export interface QrDetectionRun {
  id: number;
  timeLabel: string;
  sampleTitle: string;
  cropLabel: string;
  scaleLabel: string;
  elapsedMs: number;
  results: QrResultView[];
  expectedTexts: string[];
  comparison: QrComparison;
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
    expectedTexts: [ASCII_EXPECTED_TEXT],
  },
  {
    id: 'utf8',
    title: '中文文本',
    description: '单码 · 中文',
    rawFile: 'qr_utf8.png',
    cropPresets: ['full', 'center90', 'center70'],
    expectedTexts: [UTF8_EXPECTED_TEXT],
  },
  {
    id: 'multi',
    title: '双码图片',
    description: '双码 · 多结果',
    rawFile: 'qr_multi.png',
    cropPresets: ['full', 'leftHalf', 'rightHalf'],
    expectedTexts: [ASCII_EXPECTED_TEXT, UTF8_EXPECTED_TEXT],
  },
  {
    id: 'none',
    title: '无码图片',
    description: '空结果 · 无二维码',
    rawFile: 'qr_none.png',
    cropPresets: ['full', 'center90', 'center70'],
    expectedTexts: [],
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

export function emptyQrComparison(): QrComparison {
  return {
    passed: false,
    matchedCount: 0,
    actualCount: 0,
    requireAllExpected: true,
    resultMatched: [],
    missing: [],
    unexpected: [],
  };
}

// Compare decoded text exactly. In crop mode, codes outside the crop region are
// not counted as missing, but every returned result must still match an expected
// occurrence and at least one code must be found.
export function compareQrTexts(actualTexts: string[],
                               expectedTexts: string[],
                               requireAllExpected: boolean): QrComparison {
  const usedActual: boolean[] = [];
  const resultMatched: boolean[] = [];
  const missing: string[] = [];
  const unexpected: string[] = [];
  let matchedCount = 0;

  for (let i = 0; i < actualTexts.length; i++) {
    usedActual.push(false);
    resultMatched.push(false);
  }

  for (let i = 0; i < expectedTexts.length; i++) {
    let actualIndex = -1;
    for (let j = 0; j < actualTexts.length; j++) {
      if (!usedActual[j] && actualTexts[j] === expectedTexts[i]) {
        actualIndex = j;
        break;
      }
    }

    if (actualIndex >= 0) {
      usedActual[actualIndex] = true;
      resultMatched[actualIndex] = true;
      matchedCount++;
    } else if (requireAllExpected) {
      missing.push(expectedTexts[i]);
    }
  }

  for (let i = 0; i < actualTexts.length; i++) {
    if (!usedActual[i]) {
      unexpected.push(actualTexts[i]);
    }
  }

  let passed = false;
  if (expectedTexts.length === 0) {
    passed = actualTexts.length === 0;
  } else if (unexpected.length === 0) {
    passed = requireAllExpected ? missing.length === 0 : matchedCount > 0;
  }

  return {
    passed: passed,
    matchedCount: matchedCount,
    actualCount: actualTexts.length,
    requireAllExpected: requireAllExpected,
    resultMatched: resultMatched,
    missing: missing,
    unexpected: unexpected,
  };
}

export function formatPayloadLiteral(text: string): string {
  let escaped = '';
  for (let i = 0; i < text.length; i++) {
    const char = text.charAt(i);
    const code = text.charCodeAt(i);
    if (char === '\\') {
      escaped += '\\\\';
    } else if (char === '"') {
      escaped += '\\"';
    } else if (char === '\n') {
      escaped += '\\n';
    } else if (char === '\r') {
      escaped += '\\r';
    } else if (char === '\t') {
      escaped += '\\t';
    } else if (code < 0x20) {
      let hex = code.toString(16);
      if (hex.length < 2) {
        hex = `0${hex}`;
      }
      escaped += `\\u00${hex}`;
    } else {
      escaped += char;
    }
  }
  return `"${escaped}"`;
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
