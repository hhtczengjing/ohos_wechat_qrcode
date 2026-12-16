import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { QrDetectOptions, QrRect, WeChatQRKit, WeChatQrError } from '@devzeng/wechat_qrcode';
import {
  CropPresetId,
  QrComparison,
  QrDetectionRun,
  QrResultView,
  QrSample,
  QR_SAMPLES,
  SampleId,
  compareQrTexts,
  emptyQrComparison,
  findSample,
  formatClock,
  formatPayloadLiteral,
  formatScale,
  prependHistory,
  toResultViews,
  RESULT_COLORS,
} from '../demo/QrDemoModel';
import {
  CropPresetOption,
  buildCropPresets,
  cropPresetLabel,
  formatCropRect,
  resolveCropRect,
} from '../demo/QrGeometry';
import { decodeSamplePixelMap, loadSampleSize } from '../demo/QrSampleLoader';
import { QrImagePreview } from '../components/QrImagePreview';
import { QrComparisonCard } from '../components/QrComparisonCard';
import { QrResultCard } from '../components/QrResultCard';
import { QrHistoryPanel } from '../components/QrHistoryPanel';
import { image } from '@kit.ImageKit';

@Entry
@Component
struct Index {
  @State private selectedSampleId: SampleId = 'ascii';
  @State private imageWidth: number = 0;
  @State private imageHeight: number = 0;
  @State private loadingImage: boolean = false;
  @State private cropPresetId: CropPresetId = 'full';
  @State private cropOptions: CropPresetOption[] = [
    { id: 'full', label: '全图', rect: null },
  ];
  @State private cropRect: QrRect | null = null;
  @State private useDefaultScale: boolean = true;
  @State private scaleFactor: number = 0.75;
  @State private showCorners: boolean = true;
  @State private showCenters: boolean = true;
  @State private busy: boolean = false;
  @State private statusText: string = '正在加载示例图片…';
  @State private statusIsError: boolean = false;
  @State private hasCurrentRun: boolean = false;
  @State private currentRunId: number = 0;
  @State private currentResults: QrResultView[] = [];
  @State private currentElapsedMs: number = 0;
  @State private currentExpectedTexts: string[] = [];
  @State private currentComparison: QrComparison = emptyQrComparison();
  @State private history: QrDetectionRun[] = [];

  private context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
  private sampleLoadToken: number = 0;
  private runToken: number = 0;
  private nextRunId: number = 1;

  aboutToAppear(): void {
    this.loadSample(this.selectedSampleId);
  }

  aboutToDisappear(): void {
    this.sampleLoadToken++;
    this.runToken++;
  }

  private currentSample(): QrSample {
    return findSample(this.selectedSampleId);
  }

  private cropX(): number {
    return this.cropRect === null ? 0 : this.cropRect.x;
  }

  private cropY(): number {
    return this.cropRect === null ? 0 : this.cropRect.y;
  }

  private cropWidth(): number {
    return this.cropRect === null ? 0 : this.cropRect.width;
  }

  private cropHeight(): number {
    return this.cropRect === null ? 0 : this.cropRect.height;
  }

  private resetCurrentRun(): void {
    this.hasCurrentRun = false;
    this.currentResults = [];
    this.currentElapsedMs = 0;
    this.currentExpectedTexts = [];
    this.currentComparison = emptyQrComparison();
  }

  private selectSample(id: SampleId): void {
    if (this.busy || this.loadingImage || id === this.selectedSampleId) {
      return;
    }
    this.loadSample(id);
  }

  private async loadSample(id: SampleId): Promise<void> {
    const token = ++this.sampleLoadToken;
    const sample = findSample(id);
    this.selectedSampleId = id;
    this.loadingImage = true;
    this.imageWidth = 0;
    this.imageHeight = 0;
    this.cropPresetId = 'full';
    this.cropRect = null;
    this.cropOptions = [{ id: 'full', label: '全图', rect: null }];
    this.resetCurrentRun();
    this.statusIsError = false;
    this.statusText = '正在读取图片信息…';

    try {
      const size = await loadSampleSize(this.context, sample.rawFile);
      if (token !== this.sampleLoadToken) {
        return;
      }
      this.imageWidth = size.width;
      this.imageHeight = size.height;
      this.cropOptions = buildCropPresets(sample, size.width, size.height);
      this.statusText = '图片已加载，点击按钮开始识别';
    } catch (error) {
      if (token !== this.sampleLoadToken) {
        return;
      }
      const qrError = error as WeChatQrError;
      const businessError = error as BusinessError;
      const code = qrError.code ?? businessError.code ?? -1;
      const message = qrError.message ?? businessError.message ?? String(error);
      this.statusIsError = true;
      this.statusText = `图片加载失败 [${code}] ${message}`;
    } finally {
      if (token === this.sampleLoadToken) {
        this.loadingImage = false;
      }
    }
  }

  private selectCrop(option: CropPresetOption): void {
    if (this.busy || this.loadingImage || option.id === this.cropPresetId) {
      return;
    }
    if (option.id !== 'full' && option.rect === null) {
      return;
    }
    this.cropPresetId = option.id;
    this.cropRect = option.rect;
    if (this.hasCurrentRun) {
      this.resetCurrentRun();
      this.statusIsError = false;
      this.statusText = '裁剪参数已变更，请重新识别';
    }
  }

  private changeDefaultScale(useDefault: boolean): void {
    if (this.useDefaultScale === useDefault) {
      return;
    }
    this.useDefaultScale = useDefault;
    if (this.hasCurrentRun) {
      this.resetCurrentRun();
      this.statusIsError = false;
      this.statusText = '缩放参数已变更，请重新识别';
    }
  }

  private changeScale(value: number): void {
    this.scaleFactor = value;
    if (!this.useDefaultScale && this.hasCurrentRun) {
      this.resetCurrentRun();
      this.statusIsError = false;
      this.statusText = '缩放参数已变更，请重新识别';
    }
  }

  private async runDetection(): Promise<void> {
    if (this.busy || this.loadingImage || this.imageWidth <= 0 || this.imageHeight <= 0) {
      return;
    }

    const token = ++this.runToken;
    const sample = this.currentSample();
    const expectedTexts = sample.expectedTexts.slice();
    const requireAllExpected = expectedTexts.length === 0 || this.cropPresetId === 'full';
    const options: QrDetectOptions = {};
    if (this.cropPresetId !== 'full' && this.cropRect !== null) {
      options.crop = this.cropRect;
    }
    if (!this.useDefaultScale) {
      options.scaleFactor = this.scaleFactor;
    }
    const cropLabel = cropPresetLabel(this.cropPresetId);
    const scaleLabel = formatScale(this.useDefaultScale, this.scaleFactor);

    this.busy = true;
    this.resetCurrentRun();
    this.statusIsError = false;
    this.statusText = '正在复制并加载模型…';
    let pixelMap: image.PixelMap | null = null;

    try {
      await WeChatQRKit.init(this.context);
      if (token !== this.runToken) {
        return;
      }

      this.statusText = '正在解码图片…';
      pixelMap = await decodeSamplePixelMap(this.context, sample.rawFile);
      if (token !== this.runToken) {
        return;
      }

      this.statusText = '正在识别…';
      const start = Date.now();
      const results = await WeChatQRKit.detectPixelMap(pixelMap, options);
      const elapsed = Date.now() - start;
      if (token !== this.runToken) {
        return;
      }

      const views = toResultViews(results);
      const actualTexts: string[] = [];
      for (let i = 0; i < views.length; i++) {
        actualTexts.push(views[i].text);
      }
      const comparison = compareQrTexts(actualTexts, expectedTexts, requireAllExpected);
      const runId = this.nextRunId++;
      this.currentRunId = runId;
      this.currentResults = views;
      this.currentElapsedMs = elapsed;
      this.currentExpectedTexts = expectedTexts;
      this.currentComparison = comparison;
      this.hasCurrentRun = true;
      const verdict = comparison.passed ? '内容比对通过' : '内容比对不通过';
      this.statusText = views.length > 0
        ? `识别完成：${views.length} 个结果 · ${verdict}`
        : `未识别到二维码 · ${verdict}`;

      const run: QrDetectionRun = {
        id: runId,
        timeLabel: formatClock(new Date()),
        sampleTitle: sample.title,
        cropLabel: cropLabel,
        scaleLabel: scaleLabel,
        elapsedMs: elapsed,
        results: views,
        expectedTexts: expectedTexts,
        comparison: comparison,
      };
      this.history = prependHistory(this.history, run);
    } catch (error) {
      if (token !== this.runToken) {
        return;
      }
      const qrError = error as WeChatQrError;
      const businessError = error as BusinessError;
      const code = qrError.code ?? businessError.code ?? -1;
      const message = qrError.message ?? businessError.message ?? String(error);
      this.statusIsError = true;
      this.statusText = `识别失败 [${code}] ${message}`;
    } finally {
      if (pixelMap !== null) {
        try {
          await pixelMap.release();
        } catch (releaseError) {
          console.error(`release PixelMap failed: ${String(releaseError)}`);
        }
      }
      if (token === this.runToken) {
        this.busy = false;
      }
    }
  }

  private clearHistory(): void {
    this.history = [];
  }

  @Builder
  sampleChips() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(QR_SAMPLES, (sample: QrSample) => {
          Text(sample.title)
            .fontSize(13)
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .backgroundColor(this.selectedSampleId === sample.id ? '#0A59F7' : '#F2F3F5')
            .fontColor(this.selectedSampleId === sample.id ? Color.White : '#333333')
            .borderRadius(16)
            .onClick(() => {
              this.selectSample(sample.id);
            })
        }, (sample: QrSample): string => sample.id)
      }
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
  }

  @Builder
  expectedContent() {
    Column({ space: 8 }) {
      Text('真实内容（内置预期）')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#222222')
        .width('100%')

      if (this.currentSample().expectedTexts.length === 0) {
        Text('预期 0 个二维码；出现任何识别结果都会判为不通过。')
          .fontSize(13)
          .fontColor('#555555')
          .width('100%')
      } else {
        ForEach(this.currentSample().expectedTexts, (expected: string, index: number) => {
          Row({ space: 8 }) {
            Text(`${index + 1}.`)
              .fontSize(13)
              .fontColor('#888888')
              .width(20)
            Text(formatPayloadLiteral(expected))
              .fontSize(13)
              .fontColor('#333333')
              .textAlign(TextAlign.Start)
              .copyOption(CopyOptions.LocalDevice)
              .layoutWeight(1)
          }
          .width('100%')
        }, (expected: string, index: number): string => `${this.selectedSampleId}-expected-${index}`)

        Text(this.cropPresetId === 'full'
          ? '严格逐字符比较；全图的内容、数量和重复次数需完全一致。'
          : '严格逐字符比较；只校验当前裁剪区域内的结果，不要求找出区域外的二维码。')
          .fontSize(12)
          .fontColor('#777777')
          .width('100%')
      }
    }
    .width('100%')
  }

  @Builder
  cropControls() {
    Column({ space: 8 }) {
      Text('裁剪区域')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#222222')
        .width('100%')

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.cropOptions, (option: CropPresetOption) => {
          Text(option.label)
            .fontSize(13)
            .padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .margin({ right: 8, bottom: 8 })
            .backgroundColor(this.cropPresetId === option.id ? '#0A59F7' : '#F2F3F5')
            .fontColor(this.cropPresetId === option.id ? Color.White : '#333333')
            .borderRadius(14)
            .onClick(() => {
              this.selectCrop(option);
            })
        }, (option: CropPresetOption): string => option.id)
      }
      .width('100%')

      Text(formatCropRect(this.cropPresetId === 'full' ? null : this.cropRect))
        .fontSize(12)
        .fontColor('#777777')
        .width('100%')
    }
    .width('100%')
  }

  @Builder
  scaleControls() {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 2 }) {
          Text('缩放因子')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#222222')
          Text(this.useDefaultScale ? '当前使用引擎默认值' : `自定义 ${this.scaleFactor.toFixed(2)}`)
            .fontSize(12)
            .fontColor('#777777')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: !this.useDefaultScale })
          .onChange((custom: boolean) => {
            this.changeDefaultScale(!custom);
          })
      }
      .width('100%')

      if (!this.useDefaultScale) {
        Row({ space: 12 }) {
          Slider({
            value: this.scaleFactor,
            min: 0.5,
            max: 1.0,
            step: 0.05,
          })
            .layoutWeight(1)
            .onChange((value: number) => {
              this.changeScale(value);
            })
          Text(this.scaleFactor.toFixed(2))
            .fontSize(13)
            .fontColor('#333333')
            .width(40)
            .textAlign(TextAlign.End)
        }
        .width('100%')
      }
    }
    .width('100%')
  }

  @Builder
  overlayControls() {
    Row({ space: 20 }) {
      Row({ space: 6 }) {
        Text('角点')
          .fontSize(14)
          .fontColor('#333333')
        Toggle({ type: ToggleType.Checkbox, isOn: this.showCorners })
          .onChange((on: boolean) => {
            this.showCorners = on;
          })
      }

      Row({ space: 6 }) {
        Text('中心点')
          .fontSize(14)
          .fontColor('#333333')
        Toggle({ type: ToggleType.Checkbox, isOn: this.showCenters })
          .onChange((on: boolean) => {
            this.showCenters = on;
          })
      }
    }
    .width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 6 }) {
          Text('微信二维码识别 Kit')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .width('100%')
          Text('内置样例 · 多结果叠加 · 裁剪与缩放')
            .fontSize(13)
            .fontColor('#777777')
            .width('100%')
        }
        .width('100%')

        this.sampleChips()

        QrImagePreview({
          rawFile: this.currentSample().rawFile,
          imageWidth: this.imageWidth,
          imageHeight: this.imageHeight,
          results: this.currentResults,
          runId: this.currentRunId,
          cropVisible: this.cropPresetId !== 'full' && this.cropRect !== null,
          cropX: this.cropX(),
          cropY: this.cropY(),
          cropWidth: this.cropWidth(),
          cropHeight: this.cropHeight(),
          showCorners: this.showCorners,
          showCenters: this.showCenters,
        })

        Text(`${this.currentSample().title} · ${this.imageWidth}×${this.imageHeight} · ${this.currentSample().description}`)
          .fontSize(12)
          .fontColor('#777777')
          .width('100%')

        this.cropControls()
        this.expectedContent()
        this.scaleControls()
        this.overlayControls()

        Button(this.busy ? '识别中…' : this.loadingImage ? '图片加载中…' : '识别当前图片')
          .width('100%')
          .height(44)
          .enabled(!this.busy && !this.loadingImage && this.imageWidth > 0)
          .onClick(() => {
            this.runDetection();
          })

        Text(this.statusText)
          .fontSize(14)
          .fontColor(this.statusIsError ? '#D92D20' : '#666666')
          .width('100%')

        if (this.hasCurrentRun) {
          QrComparisonCard({
            expectedTexts: this.currentExpectedTexts,
            comparison: this.currentComparison,
            showExpected: false,
          })

          Text(`识别耗时：${this.currentElapsedMs} ms，结果数：${this.currentResults.length}`)
            .fontSize(14)
            .fontColor('#333333')
            .width('100%')
        }

        if (this.hasCurrentRun && this.currentResults.length === 0) {
          Column() {
            Text(this.currentComparison.passed && this.currentExpectedTexts.length === 0
              ? '未识别到二维码，符合预期'
              : '未识别到二维码')
              .fontSize(15)
              .fontColor('#555555')
            Text('可尝试切换全图、调整裁剪区域或放大缩放因子。')
              .fontSize(12)
              .fontColor('#888888')
              .margin({ top: 6 })
          }
          .width('100%')
          .padding(16)
          .backgroundColor('#F7F8FA')
          .borderRadius(10)
        }

        ForEach(this.currentResults, (result: QrResultView, index: number) => {
          QrResultCard({
            index: index,
            color: RESULT_COLORS[index % RESULT_COLORS.length],
            matched: this.currentComparison.resultMatched[index],
            result: result,
          })
        }, (result: QrResultView, index: number): string => `${this.currentRunId}-${index}`)

        Divider()
          .color('#E5E7EB')

        QrHistoryPanel({
          entries: this.history,
          onClear: () => {
            this.clearHistory();
          },
        })
      }
      .width('100%')
      .padding(20)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
    .scrollBar(BarState.Off)
  }
}
