import { QrComparison, formatPayloadLiteral } from '../demo/QrDemoModel';

@Component
export struct QrComparisonCard {
  @Prop expectedTexts: string[] = [];
  @Prop comparison: QrComparison = {
    passed: false,
    matchedCount: 0,
    actualCount: 0,
    requireAllExpected: true,
    resultMatched: [],
    missing: [],
    unexpected: [],
  };
  @Prop showExpected: boolean = true;

  private countText(): string {
    if (this.expectedTexts.length === 0) {
      return `预期 0 个 · 实际 ${this.comparison.actualCount} 个`;
    }
    if (!this.comparison.requireAllExpected) {
      return `匹配 ${this.comparison.matchedCount} 项 · 实际 ${this.comparison.actualCount} 个`;
    }
    return `${this.comparison.matchedCount}/${this.expectedTexts.length} 项预期已匹配 · ` +
      `实际 ${this.comparison.actualCount} 个`;
  }

  private scopeText(): string {
    if (this.expectedTexts.length === 0) {
      return '无码样本：预期识别结果为 0 个。';
    }
    if (!this.comparison.requireAllExpected) {
      return '裁剪模式：不检查区域外的二维码，但本次结果必须全部匹配。';
    }
    return '全图模式：预期内容、数量和重复次数必须完全一致。';
  }

  @Builder
  payloadGroup(title: string, values: string[], color: string) {
    if (values.length > 0) {
      Column({ space: 4 }) {
        Text(title)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(color)
          .width('100%')
        ForEach(values, (value: string, index: number) => {
          Text(`• ${formatPayloadLiteral(value)}`)
            .fontSize(12)
            .fontColor(color)
            .textAlign(TextAlign.Start)
            .copyOption(CopyOptions.LocalDevice)
            .width('100%')
        }, (value: string, index: number): string => `${index}`)
      }
      .width('100%')
    }
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(this.comparison.passed ? '✓ 内容比对通过' : '✕ 内容比对不通过')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.comparison.passed ? '#15803D' : '#D92D20')
        Blank()
        Text(this.countText())
          .fontSize(12)
          .fontColor('#666666')
      }
      .width('100%')

      Text(this.scopeText())
        .fontSize(12)
        .fontColor('#777777')
        .width('100%')

      if (this.showExpected) {
        this.payloadGroup('预期内容', this.expectedTexts, '#555555')
      }
      this.payloadGroup(`缺少的预期内容（${this.comparison.missing.length}）`,
        this.comparison.missing, '#D92D20')
      this.payloadGroup(`额外或不匹配的识别内容（${this.comparison.unexpected.length}）`,
        this.comparison.unexpected, '#D92D20')

      if (!this.comparison.passed && this.comparison.actualCount === 0 &&
          !this.comparison.requireAllExpected) {
        Text('未识别到当前裁剪区域内的预期二维码。')
          .fontSize(12)
          .fontColor('#D92D20')
          .width('100%')
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor(this.comparison.passed ? '#F0F9F2' : '#FEF3F2')
    .borderRadius(10)
  }
}
