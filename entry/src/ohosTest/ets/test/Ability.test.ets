import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { describe, it, expect } from '@ohos/hypium';
import { QrCodeResult, QrDetectOptions, WeChatQRKit, WeChatQrError } from '@devzeng/wechat_qrcode';
import { ASCII_EXPECTED_TEXT, UTF8_EXPECTED_TEXT } from '../../../main/ets/demo/QrDemoModel';

const context: common.Context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext();
const ASCII_TEXT = ASCII_EXPECTED_TEXT;
const UTF8_TEXT = UTF8_EXPECTED_TEXT;

async function loadPixelMap(name: string): Promise<image.PixelMap> {
  const bytes = await context.resourceManager.getRawFileContent(name);
  const sourceBuffer = bytes.buffer as ArrayBuffer;
  const buffer = bytes.byteOffset === 0 && bytes.byteLength === sourceBuffer.byteLength
    ? sourceBuffer
    : sourceBuffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
  const source = image.createImageSource(buffer);
  const pixelMap = await source.createPixelMap({
    desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
  });
  await source.release();
  return pixelMap;
}

function hasValidCenter(result: QrCodeResult): boolean {
  if (result.points.length !== 4 || result.center === null) {
    return false;
  }
  const center = result.center;
  return Number.isFinite(center.x) && Number.isFinite(center.y);
}

export default function abilityTest() {
  describe('WeChatQrRecognition', () => {
    it('detects an ASCII QR from PixelMap', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_ascii.png');
      try {
        const results = await WeChatQRKit.detectPixelMap(pixelMap);
        expect(results.length).assertEqual(1);
        expect(results[0].text).assertEqual(ASCII_TEXT);
        expect(results[0].rawText.length > 0).assertTrue();
        expect(hasValidCenter(results[0])).assertTrue();
      } finally {
        await pixelMap.release();
      }
    });

    it('detects UTF-8 Chinese text', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_utf8.png');
      try {
        const results = await WeChatQRKit.detectPixelMap(pixelMap);
        expect(results.length).assertEqual(1);
        expect(results[0].text).assertEqual(UTF8_TEXT);
      } finally {
        await pixelMap.release();
      }
    });

    it('detects multiple QR codes with independent corners', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_multi.png');
      try {
        const results = await WeChatQRKit.detectPixelMap(pixelMap);
        expect(results.length).assertEqual(2);
        const texts = results.map((result) => result.text);
        expect(texts.includes(ASCII_TEXT)).assertTrue();
        expect(texts.includes(UTF8_TEXT)).assertTrue();
        for (const result of results) {
          expect(hasValidCenter(result)).assertTrue();
        }
      } finally {
        await pixelMap.release();
      }
    });

    it('returns an empty array for an image without QR', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_none.png');
      try {
        const results = await WeChatQRKit.detectPixelMap(pixelMap);
        expect(results.length).assertEqual(0);
      } finally {
        await pixelMap.release();
      }
    });

    it('accepts GRAY_8 and padded RGBA raw frames', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_ascii.png');
      try {
        const info = await pixelMap.getImageInfo();
        const width = info.size.width;
        const height = info.size.height;
        const sourceStride = info.stride;
        const byteCount = pixelMap.getPixelBytesNumber();
        const rgba = new ArrayBuffer(Math.max(byteCount, sourceStride * height));
        await pixelMap.readPixelsToBuffer(rgba);

        const gray = new ArrayBuffer(width * height);
        const grayView = new Uint8Array(gray);
        const rgbaView = new Uint8Array(rgba);
        for (let y = 0; y < height; y++) {
          for (let x = 0; x < width; x++) {
            grayView[y * width + x] = rgbaView[y * sourceStride + x * 4];
          }
        }
        const grayResults = await WeChatQRKit.detectFrame({
          data: gray,
          width: width,
          height: height,
          format: 'GRAY_8',
          stride: width,
        });
        expect(grayResults.length).assertEqual(1);
        expect(grayResults[0].text).assertEqual(ASCII_TEXT);

        const paddedStride = width * 4 + 64;
        const padded = new ArrayBuffer(paddedStride * height);
        for (let y = 0; y < height; y++) {
          const sourceRow = new Uint8Array(rgba, y * sourceStride, width * 4);
          new Uint8Array(padded, y * paddedStride, width * 4).set(sourceRow);
        }
        const paddedResults = await WeChatQRKit.detectFrame({
          data: padded,
          width: width,
          height: height,
          format: 'RGBA_8888',
          stride: paddedStride,
        });
        expect(paddedResults.length).assertEqual(1);
        expect(paddedResults[0].text).assertEqual(ASCII_TEXT);
      } finally {
        await pixelMap.release();
      }
    });

    it('maps crop points back to original coordinates', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_ascii.png');
      try {
        const info = await pixelMap.getImageInfo();
        const width = info.size.width;
        const height = info.size.height;
        const results = await WeChatQRKit.detectPixelMap(pixelMap, {
          crop: { x: 10, y: 10, width: width - 20, height: height - 20 },
        });
        expect(results.length).assertEqual(1);
        expect(results[0].text).assertEqual(ASCII_TEXT);
        expect(results[0].center !== null && results[0].center.x >= 10).assertTrue();
        expect(results[0].center !== null && results[0].center.y >= 10).assertTrue();
      } finally {
        await pixelMap.release();
      }
    });

    it('rejects an out-of-bounds crop', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_ascii.png');
      try {
        let errorCode = 0;
        try {
          await WeChatQRKit.detectPixelMap(pixelMap, {
            crop: { x: 10, y: 10, width: 100000, height: 100000 },
          });
        } catch (error) {
          errorCode = (error as WeChatQrError).code;
        }
        expect(errorCode).assertEqual(10001);
      } finally {
        await pixelMap.release();
      }
    });

    it('isolates left and right QR codes with half-image crops', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_multi.png');
      try {
        const fullResults = await WeChatQRKit.detectPixelMap(pixelMap);
        expect(fullResults.length).assertEqual(2);

        const info = await pixelMap.getImageInfo();
        const width = info.size.width;
        const height = info.size.height;
        const halfX = Math.floor(width / 2);
        const leftResults = await WeChatQRKit.detectPixelMap(pixelMap, {
          crop: { x: 0, y: 0, width: halfX, height: height },
        });
        const rightResults = await WeChatQRKit.detectPixelMap(pixelMap, {
          crop: { x: halfX, y: 0, width: width - halfX, height: height },
        });
        expect(leftResults.length).assertEqual(1);
        expect(rightResults.length).assertEqual(1);
        expect(leftResults[0].text !== rightResults[0].text).assertTrue();

        for (let i = 0; i < 2; i++) {
          const cropResult = i === 0 ? leftResults[0] : rightResults[0];
          let fullResult: QrCodeResult | null = null;
          for (let j = 0; j < fullResults.length; j++) {
            if (fullResults[j].text === cropResult.text) {
              fullResult = fullResults[j];
            }
          }
          expect(fullResult !== null).assertTrue();
          if (fullResult !== null && fullResult.center !== null && cropResult.center !== null) {
            expect(Math.abs(fullResult.center.x - cropResult.center.x) < 25).assertTrue();
            expect(Math.abs(fullResult.center.y - cropResult.center.y) < 25).assertTrue();
          }
        }

        expect(rightResults[0].center !== null && rightResults[0].center.x >= halfX).assertTrue();
      } finally {
        await pixelMap.release();
      }
    });

    it('accepts an explicit scale factor', 0, async () => {
      await WeChatQRKit.init(context);
      const pixelMap = await loadPixelMap('qr_ascii.png');
      try {
        const results = await WeChatQRKit.detectPixelMap(pixelMap, {
          scaleFactor: 1,
        });
        expect(results.length).assertEqual(1);
        expect(results[0].text).assertEqual(ASCII_TEXT);
      } finally {
        await pixelMap.release();
      }
    });

    it('rejects invalid crop and scale options before detection', 0, async () => {
      await WeChatQRKit.init(context);
      const invalidOptions: QrDetectOptions[] = [
        { crop: { x: 0, y: 0, width: 20, height: 32 } },
        { crop: { x: 0, y: 0, width: 32, height: 20 } },
        { crop: { x: -1, y: 0, width: 32, height: 32 } },
        { crop: { x: 0.5, y: 0, width: 32, height: 32 } },
        { scaleFactor: 0 },
        { scaleFactor: -0.5 },
        { scaleFactor: 1.1 },
        { scaleFactor: Number.NaN },
        { scaleFactor: Number.POSITIVE_INFINITY },
      ];

      for (let i = 0; i < invalidOptions.length; i++) {
        let errorCode = 0;
        try {
          await WeChatQRKit.detectFrame({
            data: new ArrayBuffer(32 * 32),
            width: 32,
            height: 32,
            format: 'GRAY_8',
          }, invalidOptions[i]);
        } catch (error) {
          errorCode = (error as WeChatQrError).code;
        }
        expect(errorCode).assertEqual(10001);
      }
    });
  });
}
