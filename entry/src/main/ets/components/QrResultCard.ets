import { QrResultView, formatPoint } from '../demo/QrDemoModel';

@Component
export struct QrResultCard {
  @Prop index: number = 0;
  @Prop color: string = '#0A59F7';
  @Prop matched: boolean = false;
  @Prop result: QrResultView = {
    text: '',
    rawByteCount: 0,
    rawHexPreview: '',
    points: [],
    center: null,
  };

  private cornerText(): string {
    if (this.result.points.length === 0) {
      return '无角点';
    }
    return this.result.points.map((point) =>
      `(${point.x.toFixed(1)}, ${point.y.toFixed(1)})`).join('  ');
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Row()
          .width(10)
          .height(10)
          .borderRadius(5)
          .backgroundColor(this.color)
        Text(`结果 ${this.index + 1}`)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#222222')
        Blank()
        Text(this.matched ? '内容一致' : '非预期结果')
          .fontSize(11)
          .fontColor(this.matched ? '#15803D' : '#D92D20')
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .backgroundColor(this.matched ? '#E5F4EA' : '#FEE4E2')
          .borderRadius(8)
        Text(`${this.result.rawByteCount} B`)
          .fontSize(12)
          .fontColor('#888888')
      }
      .width('100%')

      Text(this.result.text.length > 0 ? this.result.text : '（空文本）')
        .fontSize(15)
        .fontColor('#111111')
        .copyOption(CopyOptions.LocalDevice)
        .textAlign(TextAlign.Start)
        .width('100%')

      Text(`center：${formatPoint(this.result.center)}`)
        .fontSize(12)
        .fontColor('#555555')
        .width('100%')

      Text(`corners：${this.cornerText()}`)
        .fontSize(12)
        .fontColor('#555555')
        .textAlign(TextAlign.Start)
        .width('100%')

      Text(`rawText：${this.result.rawByteCount} B  ${this.result.rawHexPreview}`)
        .fontSize(12)
        .fontColor('#777777')
        .textAlign(TextAlign.Start)
        .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#F7F8FA')
    .borderRadius(10)
  }
}
