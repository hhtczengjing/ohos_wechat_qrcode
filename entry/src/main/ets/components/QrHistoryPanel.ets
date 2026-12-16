import { QrDetectionRun, QrResultView, RESULT_COLORS } from '../demo/QrDemoModel';
import { QrComparisonCard } from './QrComparisonCard';
import { QrResultCard } from './QrResultCard';

@Component
export struct QrHistoryPanel {
  @Prop entries: QrDetectionRun[] = [];
  onClear: () => void = () => {};
  @State private expandedId: number = -1;

  private toggle(id: number): void {
    this.expandedId = this.expandedId === id ? -1 : id;
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Text(`识别历史（${this.entries.length}）`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#222222')
        Blank()
        if (this.entries.length > 0) {
          Text('清空')
            .fontSize(14)
            .fontColor('#D92D20')
            .padding({ left: 8, right: 8, top: 6, bottom: 6 })
            .onClick(() => {
              this.expandedId = -1;
              this.onClear();
            })
        }
      }
      .width('100%')

      Text('仅保留本次页面会话，最多 20 条，不写入磁盘。')
        .fontSize(12)
        .fontColor('#888888')
        .width('100%')

      if (this.entries.length === 0) {
        Text('暂无识别记录')
          .fontSize(14)
          .fontColor('#999999')
          .width('100%')
          .padding({ top: 4, bottom: 4 })
      }

      ForEach(this.entries, (entry: QrDetectionRun) => {
        Column({ space: 6 }) {
          Row({ space: 8 }) {
            Text(`#${entry.id} ${entry.sampleTitle}`)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#222222')
              .layoutWeight(1)
            Text(entry.comparison.passed ? '通过' : '不通过')
              .fontSize(11)
              .fontColor(entry.comparison.passed ? '#15803D' : '#D92D20')
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .backgroundColor(entry.comparison.passed ? '#E5F4EA' : '#FEE4E2')
              .borderRadius(8)
            Text(entry.timeLabel)
              .fontSize(12)
              .fontColor('#888888')
          }
          .width('100%')

          Text(`${entry.cropLabel} · ${entry.scaleLabel}`)
            .fontSize(12)
            .fontColor('#666666')
            .width('100%')

          Text(`${entry.elapsedMs} ms · ${entry.results.length} 个结果 · 点击${this.expandedId === entry.id ? '收起' : '展开'}`)
            .fontSize(12)
            .fontColor('#0A59F7')
            .width('100%')

          if (this.expandedId === entry.id) {
            QrComparisonCard({
              expectedTexts: entry.expectedTexts,
              comparison: entry.comparison,
              showExpected: true,
            })
            ForEach(entry.results, (result: QrResultView, index: number) => {
              QrResultCard({
                index: index,
                color: RESULT_COLORS[index % RESULT_COLORS.length],
                matched: entry.comparison.resultMatched[index],
                result: result,
              })
            }, (result: QrResultView, index: number): string => `${entry.id}-${index}`)
          }
        }
        .width('100%')
        .padding(12)
        .backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#ECEEF2' })
        .borderRadius(10)
        .onClick(() => {
          this.toggle(entry.id);
        })
      }, (entry: QrDetectionRun): string => entry.id.toString())
    }
    .width('100%')
  }
}
