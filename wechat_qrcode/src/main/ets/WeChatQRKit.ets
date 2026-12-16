import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import nativeWechatQrcode from 'libwechat_qrcode.so';
import {
  QrCodeResult,
  QrDetectOptions,
  QrDetectOutcome,
  QrFrame,
  QrPixelFormat,
  QrPoint,
} from './types';
import { QrErrorCode, WeChatQrError } from './errors';

interface ModelAsset {
  rawName: string;
  fileName: string;
  size: number;
}

interface NativePointLike {
  x: number;
  y: number;
}

interface NativeResultLike {
  text: string;
  rawText: ArrayBuffer;
  points: NativePointLike[];
  center: NativePointLike | null;
}

interface NormalizedFrame {
  data: ArrayBuffer;
  width: number;
  height: number;
  stride: number;
  format: QrPixelFormat;
  hasCrop: boolean;
  cropX: number;
  cropY: number;
  cropWidth: number;
  cropHeight: number;
  scaleFactor: number;
}

const MODEL_ASSETS: ModelAsset[] = [
  { rawName: 'wechat_qr/detect.prototxt', fileName: 'detect.prototxt', size: 42656 },
  { rawName: 'wechat_qr/detect.caffemodel', fileName: 'detect.caffemodel', size: 965430 },
  { rawName: 'wechat_qr/sr.prototxt', fileName: 'sr.prototxt', size: 5984 },
  { rawName: 'wechat_qr/sr.caffemodel', fileName: 'sr.caffemodel', size: 23929 },
];

export class WeChatQRKit {
  private static initPromise: Promise<void> | undefined = undefined;

  static init(context: common.Context): Promise<void> {
    if (nativeWechatQrcode.isReady()) {
      return Promise.resolve();
    }
    if (WeChatQRKit.initPromise !== undefined) {
      return WeChatQRKit.initPromise;
    }

    const promise = WeChatQRKit.copyModelsAndInit(context);
    WeChatQRKit.initPromise = promise.catch((error: Object) => {
      WeChatQRKit.initPromise = undefined;
      throw WeChatQRKit.normalizeError(error, QrErrorCode.INIT_MODEL_FAILED);
    });
    return WeChatQRKit.initPromise;
  }

  static isReady(): boolean {
    return nativeWechatQrcode.isReady();
  }

  static async detectPixelMap(pixelMap: image.PixelMap,
                              options?: QrDetectOptions): Promise<QrCodeResult[]> {
    let info: image.ImageInfo;
    try {
      info = await pixelMap.getImageInfo();
    } catch (error) {
      throw WeChatQRKit.normalizeError(error, QrErrorCode.PIXEL_MAP_READ_FAILED);
    }

    const format = WeChatQRKit.mapPixelMapFormat(info.pixelFormat);
    const width = info.size.width;
    const height = info.size.height;
    const bytesPerPixel = WeChatQRKit.bytesPerPixel(format);
    const stride = info.stride > 0 ? info.stride : width * bytesPerPixel;

    let buffer: ArrayBuffer;
    try {
      const byteCount = pixelMap.getPixelBytesNumber();
      const required = stride * height;
      buffer = new ArrayBuffer(Math.max(byteCount, required));
      await pixelMap.readPixelsToBuffer(buffer);
    } catch (error) {
      throw WeChatQRKit.normalizeError(error, QrErrorCode.PIXEL_MAP_READ_FAILED);
    }

    const frame: QrFrame = {
      data: buffer,
      width: width,
      height: height,
      format: format,
      stride: stride,
    };
    return WeChatQRKit.detectFrame(frame, options);
  }

  static async detectFrame(frame: QrFrame, options?: QrDetectOptions): Promise<QrCodeResult[]> {
    const normalized = await WeChatQRKit.prepareDetection(frame, options);
    try {
      const nativeResults = await nativeWechatQrcode.detect(normalized);
      return WeChatQRKit.mapResults(nativeResults);
    } catch (error) {
      throw WeChatQRKit.normalizeError(error, QrErrorCode.DECODE_FAILED);
    }
  }

  static async detectFrameWithCandidates(frame: QrFrame,
                                          options?: QrDetectOptions): Promise<QrDetectOutcome> {
    const normalized = await WeChatQRKit.prepareDetection(frame, options);
    try {
      const outcome = await nativeWechatQrcode.detectWithCandidates(normalized);
      const candidates: QrPoint[][] = [];
      for (const quad of outcome.candidates) {
        const points: QrPoint[] = [];
        for (const point of quad) {
          points.push({ x: point.x, y: point.y });
        }
        candidates.push(points);
      }
      return {
        results: WeChatQRKit.mapResults(outcome.results),
        candidates: candidates,
      };
    } catch (error) {
      throw WeChatQRKit.normalizeError(error, QrErrorCode.DECODE_FAILED);
    }
  }

  private static async prepareDetection(frame: QrFrame,
                                         options?: QrDetectOptions): Promise<NormalizedFrame> {
    const normalized = WeChatQRKit.normalizeFrame(frame, options);
    if (WeChatQRKit.initPromise !== undefined) {
      try {
        await WeChatQRKit.initPromise;
      } catch (error) {
        throw WeChatQRKit.normalizeError(error, QrErrorCode.INIT_MODEL_FAILED);
      }
    }
    if (!nativeWechatQrcode.isReady()) {
      throw new WeChatQrError(QrErrorCode.NOT_INITIALIZED,
        'Call WeChatQRKit.init(context) before recognition');
    }
    return normalized;
  }

  private static mapResults(nativeResults: NativeResultLike[]): QrCodeResult[] {
    const results: QrCodeResult[] = [];
    for (const item of nativeResults) {
      const points: QrPoint[] = [];
      for (const point of item.points) {
        points.push({ x: point.x, y: point.y });
      }
      results.push({
        text: item.text,
        rawText: new Uint8Array(item.rawText),
        points: points,
        center: item.center === null ? null : { x: item.center.x, y: item.center.y },
      });
    }
    return results;
  }

  private static mapPixelMapFormat(format: image.PixelMapFormat): QrPixelFormat {
    switch (format) {
      case image.PixelMapFormat.RGBA_8888:
        return 'RGBA_8888';
      case image.PixelMapFormat.BGRA_8888:
        return 'BGRA_8888';
      case image.PixelMapFormat.RGB_888:
        return 'RGB_888';
      default:
        throw new WeChatQrError(QrErrorCode.UNSUPPORTED_FORMAT,
          `Unsupported PixelMap format: ${format}. Use RGBA_8888, BGRA_8888 or RGB_888.`);
    }
  }

  private static bytesPerPixel(format: QrPixelFormat): number {
    switch (format) {
      case 'GRAY_8':
        return 1;
      case 'RGB_888':
        return 3;
      case 'RGBA_8888':
      case 'BGRA_8888':
        return 4;
      default:
        throw new WeChatQrError(QrErrorCode.UNSUPPORTED_FORMAT, `Unsupported pixel format: ${format}`);
    }
  }

  private static normalizeFrame(frame: QrFrame, options?: QrDetectOptions): NormalizedFrame {
    if (!(frame.data instanceof ArrayBuffer)) {
      throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT, 'frame.data must be an ArrayBuffer');
    }
    if (!Number.isInteger(frame.width) || frame.width <= 0 ||
        !Number.isInteger(frame.height) || frame.height <= 0) {
      throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT, 'width and height must be positive integers');
    }

    const bytesPerPixel = WeChatQRKit.bytesPerPixel(frame.format);
    const packedRowBytes = frame.width * bytesPerPixel;
    let stride = packedRowBytes;
    if (frame.stride !== undefined) {
      if (!Number.isInteger(frame.stride) || frame.stride < packedRowBytes) {
        throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT,
          'stride must be an integer no smaller than width * bytesPerPixel');
      }
      stride = frame.stride;
    }
    const requiredBytes = stride * (frame.height - 1) + packedRowBytes;
    if (frame.data.byteLength < requiredBytes) {
      throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT,
        `Pixel buffer is too small: need at least ${requiredBytes} bytes, got ${frame.data.byteLength}`);
    }

    let hasCrop = false;
    let cropX = 0;
    let cropY = 0;
    let cropWidth = 0;
    let cropHeight = 0;
    if (options !== undefined && options.crop !== undefined) {
      const crop = options.crop;
      if (!Number.isInteger(crop.x) || !Number.isInteger(crop.y) ||
          !Number.isInteger(crop.width) || !Number.isInteger(crop.height) ||
          crop.x < 0 || crop.y < 0 || crop.width <= 20 || crop.height <= 20 ||
          crop.x + crop.width > frame.width || crop.y + crop.height > frame.height) {
        throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT,
          'crop must be a valid rectangle larger than 20x20 inside the original frame');
      }
      hasCrop = true;
      cropX = crop.x;
      cropY = crop.y;
      cropWidth = crop.width;
      cropHeight = crop.height;
    }

    let scaleFactor = -1;
    if (options !== undefined && options.scaleFactor !== undefined) {
      const value = options.scaleFactor;
      if (!Number.isFinite(value) || value <= 0 || value > 1) {
        throw new WeChatQrError(QrErrorCode.INVALID_ARGUMENT,
          'scaleFactor must be in (0, 1] when specified');
      }
      scaleFactor = value;
    }

    return {
      data: frame.data,
      width: frame.width,
      height: frame.height,
      stride: stride,
      format: frame.format,
      hasCrop: hasCrop,
      cropX: cropX,
      cropY: cropY,
      cropWidth: cropWidth,
      cropHeight: cropHeight,
      scaleFactor: scaleFactor,
    };
  }

  private static async copyModelsAndInit(context: common.Context): Promise<void> {
    const rootDir = `${context.filesDir}/wechat_qr_models`;
    const modelDir = `${rootDir}/v1`;
    WeChatQRKit.ensureDirectory(rootDir);
    WeChatQRKit.ensureDirectory(modelDir);

    const paths: string[] = [];
    for (const asset of MODEL_ASSETS) {
      const target = `${modelDir}/${asset.fileName}`;
      await WeChatQRKit.ensureModelFile(context, asset, target);
      paths.push(target);
    }
    await nativeWechatQrcode.initModels(paths[0], paths[1], paths[2], paths[3]);
  }

  private static ensureDirectory(path: string): void {
    try {
      const stat = fs.statSync(path);
      if (!stat.isDirectory()) {
        throw new WeChatQrError(QrErrorCode.INIT_MODEL_FAILED, `Model path is not a directory: ${path}`);
      }
    } catch (error) {
      if (error instanceof WeChatQrError) {
        throw error;
      }
      fs.mkdirSync(path);
    }
  }

  private static async ensureModelFile(context: common.Context,
                                       asset: ModelAsset,
                                       target: string): Promise<void> {
    if (WeChatQRKit.isFileWithSize(target, asset.size)) {
      return;
    }

    const bytes = await context.resourceManager.getRawFileContent(asset.rawName);
    if (bytes.byteLength !== asset.size) {
      throw new WeChatQrError(QrErrorCode.INIT_MODEL_FAILED,
        `Raw model ${asset.rawName} has unexpected size ${bytes.byteLength}, expected ${asset.size}`);
    }
    const sourceBuffer = bytes.buffer as ArrayBuffer;
    const buffer = bytes.byteOffset === 0 && bytes.byteLength === sourceBuffer.byteLength
      ? sourceBuffer
      : sourceBuffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);

    const tempTarget = `${target}.tmp`;
    let file: fs.File | null = null;
    try {
      file = fs.openSync(tempTarget,
        fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      let written = 0;
      while (written < buffer.byteLength) {
        const chunk = written === 0 ? buffer : buffer.slice(written);
        const count = fs.writeSync(file.fd, chunk);
        if (count <= 0) {
          throw new WeChatQrError(QrErrorCode.INIT_MODEL_FAILED,
            `Failed to write model ${asset.fileName}`);
        }
        written += count;
      }
      fs.closeSync(file);
      file = null;
      fs.renameSync(tempTarget, target);
    } finally {
      if (file !== null) {
        fs.closeSync(file);
      }
    }

    if (!WeChatQRKit.isFileWithSize(target, asset.size)) {
      throw new WeChatQrError(QrErrorCode.INIT_MODEL_FAILED,
        `Model was not written correctly: ${asset.fileName}`);
    }
  }

  private static isFileWithSize(path: string, size: number): boolean {
    try {
      const stat = fs.statSync(path);
      return stat.isFile() && stat.size === size;
    } catch (error) {
      return false;
    }
  }

  private static normalizeError(error: Object, fallbackCode: number): WeChatQrError {
    const businessError = error as BusinessError;
    const rawCode = typeof businessError.code === 'number' ? businessError.code : fallbackCode;
    // Keep this library's stable 100xx codes; file, image and system errors use the
    // fallback for the operation that failed instead of leaking platform errno values.
    const code = rawCode >= 10001 && rawCode <= 10006 ? rawCode : fallbackCode;
    const message = typeof businessError.message === 'string'
      ? businessError.message
      : String(error);
    return new WeChatQrError(code, message);
  }
}
