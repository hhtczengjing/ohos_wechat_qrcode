# 使用示例

本文演示 `@devzeng/wechat_qrcode` 的常见调用方式。接口和错误码以 [Index.ets](../Index.ets) 及模块 README 为准。除初始化和 PixelMap 完整示例外，后续代码均假设 `WeChatQRKit.init(context)` 已成功完成。

## 1. 初始化

`init(context)` 会将四个模型复制到应用沙箱，并加载 native 识别引擎。通常在应用启动或首次识别前调用一次：

```ts
import { common } from '@kit.AbilityKit';
import { WeChatQRKit } from '@devzeng/wechat_qrcode';

async function prepare(context: common.Context): Promise<void> {
  await WeChatQRKit.init(context);
}
```

重复初始化是安全的：

- 已经初始化成功时，返回已完成的 Promise。
- 多个调用同时发生时，共享同一个初始化 Promise。
- 初始化失败后，内部 Promise 会被清除，可以修正问题后重试。
- `WeChatQRKit.isReady()` 可用于同步查询当前状态。

`detectFrame` 不接收 `context`，因此调用前应成功执行过 `init(context)`。如果初始化仍在进行，识别请求会等待该初始化 Promise；如果尚未初始化，则返回 `NOT_INITIALIZED`。

## 2. 识别 PixelMap

```ts
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { WeChatQRKit, QrCodeResult } from '@devzeng/wechat_qrcode';

async function recognizePixelMap(
  context: common.Context,
  pixelMap: image.PixelMap
): Promise<QrCodeResult[]> {
  await WeChatQRKit.init(context);

  const results = await WeChatQRKit.detectPixelMap(pixelMap);
  if (results.length === 0) {
    console.info('当前图片中没有二维码');
    return results;
  }

  results.forEach((result: QrCodeResult) => {
    console.info(`内容：${result.text}`);
    console.info(`原始字节数：${result.rawText.byteLength}`);
    console.info(`角点数：${result.points.length}`);

    if (result.center !== null) {
      console.info(`中心：${result.center.x}, ${result.center.y}`);
    }
  });

  // PixelMap 仍由调用方管理；库不会在这里调用 release()。
  return results;
}
```

`PixelMap` 方式支持 `RGBA_8888`、`BGRA_8888` 和 `RGB_888`。其他格式（包括灰度 `PixelMap`）请先转换为 `GRAY_8` 等格式的原始帧，再调用 `detectFrame`。

图片旋转、镜像和 EXIF 方向需要由调用方在识别前处理；返回坐标始终基于传入的图像。

## 3. 识别原始帧

### 3.1 紧凑 RGBA 数据

如果每行紧密排列、没有行填充，只需提供 `width`、`height` 和 `format`，`stride` 默认等于 `width * 4`：

```ts
import { WeChatQRKit } from '@devzeng/wechat_qrcode';

async function recognizeRgba(rgbaBuffer: ArrayBuffer, width: number, height: number): Promise<void> {
  const results = await WeChatQRKit.detectFrame({
    data: rgbaBuffer,
    width: width,
    height: height,
    format: 'RGBA_8888',
    // 等价于 stride: width * 4
  });

  console.info(`识别到 ${results.length} 个二维码`);
}
```

`data` 必须是 `ArrayBuffer`，不能直接传 `Uint8Array`。如果手上只有 `Uint8Array`，且它只是另一个缓冲区的子区间，可以复制一份：

```ts
const bytes: Uint8Array = getBytesFromDecoder();
const data = new ArrayBuffer(bytes.byteLength);
new Uint8Array(data).set(bytes);
```

### 3.2 灰度数据

`GRAY_8` 每像素占 1 字节，适用于已经完成灰度转换的图像：

```ts
const results = await WeChatQRKit.detectFrame({
  data: grayBuffer,
  width: width,
  height: height,
  format: 'GRAY_8',
  stride: width, // 有行填充时替换为实际每行字节数
});
```

### 3.3 带 stride 的 RGB/RGBA/BGRA 数据

当解码器或相机输出的每行末尾有对齐填充时，`stride` 必须表示“一行在缓冲区中实际占用的字节数”，而不是图像有效像素的字节数。

例如 `width = 640` 的 RGBA 图像，每行有效数据为 `640 * 4 = 2560` 字节。若按 64 字节对齐后 `stride = 2624`，可以这样传入：

```ts
const results = await WeChatQRKit.detectFrame({
  data: paddedRgbaBuffer,
  width: 640,
  height: 480,
  format: 'RGBA_8888',
  stride: 2624,
});
```

不同格式的最小 `stride`：

| 格式 | 每行有效字节数 |
| --- | --- |
| `GRAY_8` | `width` |
| `RGB_888` | `width * 3` |
| `RGBA_8888` | `width * 4` |
| `BGRA_8888` | `width * 4` |

缓冲区长度至少为：

```text
stride * (height - 1) + width * bytesPerPixel
```

如果数据是紧密排列的，但手动指定了更大的 `stride`，需要先在每一行之间插入相应填充，否则图像会错位或触发参数错误。

## 4. 裁剪识别区域

`crop` 使用原图坐标系，适合只识别图片的一部分、排除干扰区域，或分别处理左右两个二维码：

```ts
import { image } from '@kit.ImageKit';
import { WeChatQRKit } from '@devzeng/wechat_qrcode';

async function recognizeCenterRegion(pixelMap: image.PixelMap): Promise<void> {
  const info = await pixelMap.getImageInfo();
  const width = info.size.width;
  const height = info.size.height;

  const x = 10;
  const y = 10;
  const cropWidth = width - 20;
  const cropHeight = height - 20;

  if (cropWidth <= 20 || cropHeight <= 20) {
    console.info('图片太小，无法使用该裁剪区域');
    return;
  }

  const results = await WeChatQRKit.detectPixelMap(pixelMap, {
    crop: {
      x: x,
      y: y,
      width: cropWidth,
      height: cropHeight,
    },
  });

  // points 和 center 已自动映射回原始图片坐标。
  for (const result of results) {
    console.info(`原图坐标中心：${result.center?.x}, ${result.center?.y}`);
  }
}
```

裁剪规则：

- `x`、`y`、`width`、`height` 都必须是整数。
- `x`、`y` 不能为负数。
- `width`、`height` 必须大于 20。
- 裁剪区域必须完整位于原图内，即 `x + width <= frame.width`、`y + height <= frame.height`。
- `crop` 不会修改传入的 `PixelMap` 或 `ArrayBuffer`。

## 5. 调整缩放因子

`scaleFactor` 的取值范围是 `(0, 1]`。小于 1 时会先缩小图像再进行检测，可用于较大图片的性能尝试；省略时使用引擎默认值：

```ts
const results = await WeChatQRKit.detectPixelMap(pixelMap, {
  scaleFactor: 0.5,
});
```

裁剪和缩放可以同时使用：

```ts
const results = await WeChatQRKit.detectFrame(frame, {
  crop: {
    x: 100,
    y: 80,
    width: 800,
    height: 600,
  },
  scaleFactor: 0.75,
});
```

缩放只影响检测过程，不影响返回坐标的坐标系；角点和中心仍映射回原始图像。

## 6. 使用识别结果

```ts
for (const result of results) {
  // text：便于直接展示的 UTF-8 文本。非法字节会被替换为 U+FFFD。
  console.info(result.text);

  // rawText：保留原始字节，适合非 UTF-8 内容、二进制数据或嵌入 NUL 的文本。
  const rawBytes: Uint8Array = result.rawText;
  console.info(`原始数据长度：${rawBytes.byteLength}`);

  // points：通常为四个角点；无法取得时为空数组。
  if (result.points.length === 4) {
    const topLeft = result.points[0];
    console.info(`第一个角点：${topLeft.x}, ${topLeft.y}`);
  }

  // center：无法取得时为 null。
  if (result.center !== null) {
    console.info(`中心点：${result.center.x}, ${result.center.y}`);
  }
}
```

不要根据 `points[0]` 的位置假定固定的旋转顺序；如需绘制边框，可按返回顺序依次连接各点。

## 7. 错误处理

所有可预期错误都会通过 Promise rejection 返回 `WeChatQrError`：

```ts
import { WeChatQrError, QrErrorCode, QrFrame } from '@devzeng/wechat_qrcode';

async function detectSafely(frame: QrFrame): Promise<void> {
  try {
    const results = await WeChatQRKit.detectFrame(frame);
    console.info(`识别成功，共 ${results.length} 个结果`);
  } catch (error) {
    if (!(error instanceof WeChatQrError)) {
      throw error;
    }

    switch (error.code) {
      case QrErrorCode.INVALID_ARGUMENT:
        console.error(`参数或缓冲区不合法：${error.message}`);
        break;
      case QrErrorCode.NOT_INITIALIZED:
        console.error('请先调用 init(context)');
        break;
      case QrErrorCode.INIT_MODEL_FAILED:
        console.error('模型初始化失败，可检查原始模型资源后重试');
        break;
      case QrErrorCode.UNSUPPORTED_FORMAT:
        console.error('不支持的像素格式');
        break;
      case QrErrorCode.PIXEL_MAP_READ_FAILED:
        console.error('读取 PixelMap 失败');
        break;
      case QrErrorCode.DECODE_FAILED:
        console.error(`native 识别过程失败：${error.message}`);
        break;
      default:
        console.error(`未知错误：${error.code} ${error.message}`);
    }
  }
}
```

常见排查：

- `10001 INVALID_ARGUMENT`：检查宽高是否为正整数、`stride` 是否足够、缓冲区是否满足最小长度，以及裁剪区域是否越界或不大于 20。
- `10002 NOT_INITIALIZED`：确认已经 `await init(context)`，且初始化没有失败。
- `10004 UNSUPPORTED_FORMAT`：改用支持的格式；灰度数据应通过 `detectFrame` 传入。
- 返回 `[]`：表示本次没有识别到二维码，不是异常，也不属于 `10006 DECODE_FAILED`。

## 8. 线程、性能与限制

- 初始化和识别共用 native 引擎，识别任务在 native 内部串行执行；并发调用会排队，调用方不需要额外添加识别锁。
- 大图片可结合 `crop` 和 `scaleFactor` 减少检测范围与计算量，但过小的裁剪区域或过度缩小可能影响小二维码的识别率。
- 模型只需随包内置，不需要网络下载；模型复制和初始化应在首次识别前完成。
- 库本身不申请相机、相册或网络权限，也不负责图片 URI 解码、相机预览、取景框和方向矫正。
- 当前返回的是图像像素坐标，不是 UI 组件坐标。将角点绘制到预览组件时，还需要根据图片的缩放方式和显示区域做坐标转换。
