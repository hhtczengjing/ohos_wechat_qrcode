import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { describe, it, expect } from '@ohos/hypium';
import { QrRect } from '@devzeng/wechat_qrcode';
import {
  buildCropPresets,
  computeContainRect,
  mapImagePointToView,
  resolveCropRect,
} from '../../../main/ets/demo/QrGeometry';
import {
  QrDetectionRun,
  QR_SAMPLES,
  findSample,
  prependHistory,
} from '../../../main/ets/demo/QrDemoModel';

const context: common.Context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext();

function makeHistoryRun(id: number): QrDetectionRun {
  return {
    id: id,
    timeLabel: '',
    sampleTitle: '',
    cropLabel: '',
    scaleLabel: '',
    elapsedMs: 0,
    results: [],
  };
}

export default function demoMathTest() {
  describe('QrDemoMath', () => {
    it('maps the center of a 680x370 image with contain fit', 0, () => {
      const content = computeContainRect(300, 200, 680, 370);
      const center = mapImagePointToView({ x: 340, y: 185 }, content);
      expect(Math.abs(center.x - 150) < 0.01).assertTrue();
      expect(Math.abs(center.y - 100) < 0.01).assertTrue();
    });

    it('maps a square image with horizontal letterboxing', 0, () => {
      const content = computeContainRect(300, 260, 310, 310);
      const topLeft = mapImagePointToView({ x: 0, y: 0 }, content);
      const bottomRight = mapImagePointToView({ x: 310, y: 310 }, content);
      expect(Math.abs(topLeft.x - 20) < 0.01).assertTrue();
      expect(Math.abs(topLeft.y) < 0.01).assertTrue();
      expect(Math.abs(bottomRight.x - 280) < 0.01).assertTrue();
      expect(Math.abs(bottomRight.y - 260) < 0.01).assertTrue();
    });

    it('uses global original-image coordinates for right-half crop', 0, () => {
      const rect = resolveCropRect('rightHalf', 680, 370);
      expect(rect !== null).assertTrue();
      if (rect !== null) {
        expect(rect.x).assertEqual(340);
        expect(rect.y).assertEqual(0);
        expect(rect.width).assertEqual(340);
        expect(rect.height).assertEqual(370);
      }

      const content = computeContainRect(300, 200, 680, 370);
      const mapped = mapImagePointToView({ x: 500, y: 185 }, content);
      const expectedX = content.left + 500 * content.scale;
      const xWithCropSubtracted = content.left + (500 - 340) * content.scale;
      expect(Math.abs(mapped.x - expectedX) < 0.01).assertTrue();
      expect(Math.abs(mapped.x - xWithCropSubtracted) > 1).assertTrue();
    });

    it('builds only legal crop presets for the multi-code sample', 0, () => {
      const sample = findSample('multi');
      const options = buildCropPresets(sample, 680, 370);
      expect(options.length).assertEqual(3);
      for (let i = 0; i < options.length; i++) {
        const option = options[i];
        if (option.rect !== null) {
          const rect: QrRect = option.rect;
          expect(rect.width > 20).assertTrue();
          expect(rect.height > 20).assertTrue();
          expect(rect.x >= 0).assertTrue();
          expect(rect.y >= 0).assertTrue();
          expect(rect.x + rect.width <= 680).assertTrue();
          expect(rect.y + rect.height <= 370).assertTrue();
        }
      }
    });

    it('keeps all sample declarations on existing rawfiles', 0, async () => {
      expect(QR_SAMPLES.length).assertEqual(4);
      for (let i = 0; i < QR_SAMPLES.length; i++) {
        expect(QR_SAMPLES[i].rawFile.startsWith('qr_')).assertTrue();
        expect(QR_SAMPLES[i].cropPresets.length > 0).assertTrue();
        const bytes = await context.resourceManager.getRawFileContent(QR_SAMPLES[i].rawFile);
        expect(bytes.byteLength > 0).assertTrue();
      }
    });

    it('prepends history and caps entries at 20', 0, () => {
      let history: QrDetectionRun[] = [];
      for (let id = 1; id <= 25; id++) {
        history = prependHistory(history, makeHistoryRun(id));
      }
      expect(history.length).assertEqual(20);
      expect(history[0].id).assertEqual(25);
      expect(history[19].id).assertEqual(6);
    });
  });
}
