import { QrPoint } from '@devzeng/wechat_qrcode';
import { QrResultView, RESULT_COLORS } from '../demo/QrDemoModel';
import {
  ImageContentRect,
  computeContainRect,
  mapImagePointToView,
} from '../demo/QrGeometry';

@Component
export struct QrImagePreview {
  @Prop rawFile: string = 'qr_ascii.png';
  @Prop imageWidth: number = 0;
  @Prop imageHeight: number = 0;
  @Prop @Watch('redraw') results: QrResultView[] = [];
  @Prop @Watch('redraw') runId: number = 0;
  @Prop @Watch('redraw') cropVisible: boolean = false;
  @Prop @Watch('redraw') cropX: number = 0;
  @Prop @Watch('redraw') cropY: number = 0;
  @Prop @Watch('redraw') cropWidth: number = 0;
  @Prop @Watch('redraw') cropHeight: number = 0;
  @Prop @Watch('redraw') showCorners: boolean = true;
  @Prop @Watch('redraw') showCenters: boolean = true;

  private context: CanvasRenderingContext2D =
    new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private canvasReady: boolean = false;
  private viewWidth: number = 0;
  private viewHeight: number = 0;

  private redraw(): void {
    if (this.canvasReady) {
      this.draw();
    }
  }

  private fillCircle(x: number, y: number, radius: number, color: string): void {
    this.context.beginPath();
    this.context.arc(x, y, radius, 0, Math.PI * 2);
    this.context.fillStyle = color;
    this.context.fill();
  }

  private draw(): void {
    const ctx = this.context;
    ctx.clearRect(0, 0, this.viewWidth, this.viewHeight);
    if (this.imageWidth <= 0 || this.imageHeight <= 0) {
      return;
    }

    const content: ImageContentRect = computeContainRect(
      this.viewWidth,
      this.viewHeight,
      this.imageWidth,
      this.imageHeight,
    );
    if (content.scale <= 0) {
      return;
    }

    if (this.cropVisible && this.cropWidth > 0 && this.cropHeight > 0) {
      const cropOrigin = mapImagePointToView(
        { x: this.cropX, y: this.cropY },
        content,
      );
      ctx.fillStyle = 'rgba(245, 158, 11, 0.08)';
      ctx.fillRect(
        cropOrigin.x,
        cropOrigin.y,
        this.cropWidth * content.scale,
        this.cropHeight * content.scale,
      );
      ctx.strokeStyle = '#D97706';
      ctx.lineWidth = 2;
      ctx.strokeRect(
        cropOrigin.x,
        cropOrigin.y,
        this.cropWidth * content.scale,
        this.cropHeight * content.scale,
      );
    }

    for (let i = 0; i < this.results.length; i++) {
      const result = this.results[i];
      const color = RESULT_COLORS[i % RESULT_COLORS.length];
      const points = result.points;

      if (points.length >= 2) {
        ctx.beginPath();
        for (let j = 0; j < points.length; j++) {
          const point = mapImagePointToView(points[j], content);
          if (j === 0) {
            ctx.moveTo(point.x, point.y);
          } else {
            ctx.lineTo(point.x, point.y);
          }
        }
        if (points.length === 4) {
          ctx.closePath();
        }
        ctx.strokeStyle = color;
        ctx.lineWidth = 2.5;
        ctx.stroke();
      }

      if (this.showCorners) {
        for (let j = 0; j < points.length; j++) {
          const point = mapImagePointToView(points[j], content);
          this.fillCircle(point.x, point.y, 5, '#FFFFFF');
          this.fillCircle(point.x, point.y, 3, color);
        }
      }

      if (this.showCenters && result.center !== null) {
        const center: QrPoint = mapImagePointToView(result.center, content);
        this.fillCircle(center.x, center.y, 6, '#FFFFFF');
        this.fillCircle(center.x, center.y, 4, color);
      }

      if (points.length > 0) {
        const first = mapImagePointToView(points[0], content);
        ctx.font = 'bold 13px sans-serif';
        ctx.fillStyle = color;
        ctx.fillText(`${i + 1}`, first.x + 6, first.y - 6);
      }
    }
  }

  @Builder
  sampleImage() {
    if (this.rawFile === 'qr_utf8.png') {
      Image($rawfile('qr_utf8.png'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
    } else if (this.rawFile === 'qr_multi.png') {
      Image($rawfile('qr_multi.png'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
    } else if (this.rawFile === 'qr_none.png') {
      Image($rawfile('qr_none.png'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
    } else {
      Image($rawfile('qr_ascii.png'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
    }
  }

  build() {
    Stack() {
      this.sampleImage()

      Canvas(this.context)
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent)
        .onReady(() => {
          this.canvasReady = true;
          this.redraw();
        })

      if (this.imageWidth <= 0 || this.imageHeight <= 0) {
        Text('正在读取图片尺寸…')
          .fontSize(13)
          .fontColor('#666666')
          .padding(8)
          .backgroundColor('#FFFFFFCC')
          .borderRadius(8)
      }
    }
    .width('100%')
    .height(300)
    .backgroundColor('#F2F2F2')
    .borderRadius(12)
    .clip(true)
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      this.viewWidth = Number(newArea.width);
      this.viewHeight = Number(newArea.height);
      this.redraw();
    })
  }
}
