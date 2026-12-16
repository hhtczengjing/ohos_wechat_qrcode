import { QrPoint, QrRect } from '@devzeng/wechat_qrcode';
import { CropPresetId, QrSample } from './QrDemoModel';

export interface ImageContentRect {
  left: number;
  top: number;
  width: number;
  height: number;
  scale: number;
}

export interface CropPresetOption {
  id: CropPresetId;
  label: string;
  rect: QrRect | null;
}

export function cropPresetLabel(id: CropPresetId): string {
  switch (id) {
    case 'center90':
      return '居中 90%';
    case 'center70':
      return '紧凑 70%';
    case 'leftHalf':
      return '左半图';
    case 'rightHalf':
      return '右半图';
    case 'full':
    default:
      return '全图';
  }
}

export function isValidCrop(rect: QrRect, imageWidth: number, imageHeight: number): boolean {
  return Number.isInteger(rect.x) && Number.isInteger(rect.y) &&
    Number.isInteger(rect.width) && Number.isInteger(rect.height) &&
    rect.x >= 0 && rect.y >= 0 && rect.width > 20 && rect.height > 20 &&
    rect.x + rect.width <= imageWidth && rect.y + rect.height <= imageHeight;
}

export function resolveCropRect(
  id: CropPresetId,
  imageWidth: number,
  imageHeight: number,
): QrRect | null {
  if (id === 'full' || imageWidth <= 0 || imageHeight <= 0) {
    return null;
  }

  let rect: QrRect;
  if (id === 'leftHalf') {
    const width = Math.floor(imageWidth / 2);
    rect = { x: 0, y: 0, width: width, height: imageHeight };
  } else if (id === 'rightHalf') {
    const x = Math.floor(imageWidth / 2);
    rect = { x: x, y: 0, width: imageWidth - x, height: imageHeight };
  } else {
    const ratio = id === 'center90' ? 0.9 : 0.7;
    const width = Math.floor(imageWidth * ratio);
    const height = Math.floor(imageHeight * ratio);
    rect = {
      x: Math.floor((imageWidth - width) / 2),
      y: Math.floor((imageHeight - height) / 2),
      width: width,
      height: height,
    };
  }

  return isValidCrop(rect, imageWidth, imageHeight) ? rect : null;
}

export function buildCropPresets(
  sample: QrSample,
  imageWidth: number,
  imageHeight: number,
): CropPresetOption[] {
  const options: CropPresetOption[] = [];
  for (let i = 0; i < sample.cropPresets.length; i++) {
    const id = sample.cropPresets[i];
    const rect = resolveCropRect(id, imageWidth, imageHeight);
    if (id === 'full' || rect !== null) {
      options.push({ id: id, label: cropPresetLabel(id), rect: rect });
    }
  }
  return options;
}

export function formatCropRect(rect: QrRect | null): string {
  if (rect === null) {
    return '裁剪区域：全图';
  }
  return `裁剪区域：x=${rect.x}, y=${rect.y}, w=${rect.width}, h=${rect.height}（原图像素）`;
}

export function computeContainRect(
  viewWidth: number,
  viewHeight: number,
  imageWidth: number,
  imageHeight: number,
): ImageContentRect {
  if (viewWidth <= 0 || viewHeight <= 0 || imageWidth <= 0 || imageHeight <= 0) {
    return { left: 0, top: 0, width: 0, height: 0, scale: 0 };
  }
  const scale = Math.min(viewWidth / imageWidth, viewHeight / imageHeight);
  const width = imageWidth * scale;
  const height = imageHeight * scale;
  return {
    left: (viewWidth - width) / 2,
    top: (viewHeight - height) / 2,
    width: width,
    height: height,
    scale: scale,
  };
}

export function mapImagePointToView(point: QrPoint, content: ImageContentRect): QrPoint {
  return {
    x: content.left + point.x * content.scale,
    y: content.top + point.y * content.scale,
  };
}
