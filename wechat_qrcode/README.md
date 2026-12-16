# ohos_wechat_qrcode

基于微信 QRCode、ZXing 和 OpenCV DNN 的 HarmonyOS 二维码识别 HAR。识别在 native 异步任务中执行，四个微信 Caffe 模型随包内置，无需联网下载。

## 安装

```shell
ohpm i @devzeng/wechat_qrcode
```

OpenHarmony ohpm 环境配置等更多内容，请参考[如何安装 OpenHarmony ohpm 包](https://ohpm.openharmony.cn/#/cn/help/downloadandinstall)

## 特性

- 支持 `PixelMap`、`GRAY_8`、`RGB_888`、`RGBA_8888`、`BGRA_8888` 原始帧。
- 支持行 `stride`、原图区域 `crop` 和检测器 `scaleFactor`。
- 支持一帧多码，返回文本、原始字节、四角坐标和中心点。
- 裁剪识别的坐标会映射回原始图像。
- 初始化支持并发复用，识别任务在 native 内部串行执行。
- 不需要申请相机、相册或网络权限；图片获取与权限由接入方处理。

## 环境要求

- HarmonyOS `5.0.0(12)`（API 12）及以上，Stage 模型。
- ABI：`arm64-v8a`、`x86_64`。
- `PixelMap` 输入支持 `RGBA_8888`、`BGRA_8888`、`RGB_888`；灰度图请使用 `GRAY_8` 原始帧。
- 当前不处理图片旋转、镜像和 EXIF 方向，也不提供相机预览、相册选图或图片 URI 解码。

> API 12 的运行时兼容性仍需在对应设备或模拟器上补测，验证情况见 [CHANGELOG.md](./CHANGELOG.md)。

## 快速开始

```ts
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { WeChatQRKit } from '@devzeng/wechat_qrcode';

async function recognize(context: common.Context, pixelMap: image.PixelMap): Promise<void> {
  // 整个应用通常只需初始化一次；重复调用会复用正在进行的初始化。
  await WeChatQRKit.init(context);

  const results = await WeChatQRKit.detectPixelMap(pixelMap);
  for (const result of results) {
    console.info(`二维码文本：${result.text}`);
    console.info(`角点数量：${result.points.length}`);
    if (result.center !== null) {
      console.info(`中心点：${result.center.x}, ${result.center.y}`);
    }
  }
}
```

未识别到二维码时，`detectPixelMap` 和 `detectFrame` 均返回空数组 `[]`，不会因此抛出 `DECODE_FAILED`。需要在解码失败时获取候选二维码区域（例如相机自动拉近），可使用 `detectFrameWithCandidates`。

## API

### `WeChatQRKit`

| 方法 | 说明 |
| --- | --- |
| `init(context: common.Context): Promise<void>` | 将模型复制到应用沙箱并初始化 native 引擎。已初始化时立即返回；并发调用共享同一个 Promise；失败后允许重试。 |
| `isReady(): boolean` | 同步查询 native 引擎是否已初始化。 |
| `detectPixelMap(pixelMap: image.PixelMap, options?: QrDetectOptions): Promise<QrCodeResult[]>` | 识别 `PixelMap`，读取失败或格式不支持时通过 Promise 拒绝。不会代调用方释放 `PixelMap`。 |
| `detectFrame(frame: QrFrame, options?: QrDetectOptions): Promise<QrCodeResult[]>` | 识别原始像素缓冲区。参数在发起 native 任务前校验，错误通过 Promise 拒绝。 |
| `detectFrameWithCandidates(frame: QrFrame, options?: QrDetectOptions): Promise<QrDetectOutcome>` | 同一次识别中返回解码结果 `results` 和解码完全失败时的候选四边形 `candidates`，不会重复执行检测。 |

当前没有手动释放模型的公开方法。

### `QrFrame`

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `data` | `ArrayBuffer` | 是 | 原始像素数据。 |
| `width` | `number` | 是 | 图像宽度，正整数。 |
| `height` | `number` | 是 | 图像高度，正整数。 |
| `format` | `QrPixelFormat` | 是 | `GRAY_8`、`RGB_888`、`RGBA_8888` 或 `BGRA_8888`。 |
| `stride` | `number` | 否 | 每行字节数，默认 `width * bytesPerPixel`；不得小于该行有效像素的字节数。 |

各格式每像素字节数：

| 格式 | 字节/像素 |
| --- | ---: |
| `GRAY_8` | 1 |
| `RGB_888` | 3 |
| `RGBA_8888` | 4 |
| `BGRA_8888` | 4 |

缓冲区至少需要 `stride * (height - 1) + width * bytesPerPixel` 字节；`data` 可以大于该长度。

### `QrDetectOptions`

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `crop` | `QrRect` | 原图坐标系中的识别区域。`x`、`y` 为非负整数，`width`、`height` 必须为大于 20 的整数，且区域不能超出原图。 |
| `scaleFactor` | `number` | 检测缩放因子，范围为 `(0, 1]`；省略时使用引擎默认值。 |

### `QrCodeResult`

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `text` | `string` | 按 UTF-8 解码的文本；非法字节序列会替换为 `U+FFFD`。 |
| `rawText` | `Uint8Array` | 原始字节，可用于包含嵌入 NUL 或非 UTF-8 内容的场景。 |
| `points` | `QrPoint[]` | 四个角点，坐标基于原始图像；无法取得角点时为空数组。 |
| `center` | `QrPoint \| null` | 二维码中心，坐标基于原始图像；无法取得时为 `null`。 |

`QrPoint` 和 `QrRect` 均使用图像像素坐标。设置 `crop` 后，返回的 `points` 和 `center` 会加上裁剪区域偏移，不需要调用方再次换算。

### `QrDetectOutcome`

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `results` | `QrCodeResult[]` | 成功解码的二维码，语义与 `detectFrame()` 的返回值一致。 |
| `candidates` | `QrPoint[][]` | 解码完全失败时，检测器认为可能是二维码的四边形角点；至少有一个解码结果时为空数组。候选点不是解码结果，不能直接当作已识别内容。坐标同样基于原始图像并包含 `crop` 偏移。 |

## 错误处理

所有可预期的参数、初始化、读取和识别错误均以 `WeChatQrError` 形式返回，可通过 `code` 区分：

| 错误码 | 常量 | 含义 |
| ---: | --- | --- |
| `10001` | `INVALID_ARGUMENT` | 帧尺寸、缓冲区、`stride`、`crop` 或 `scaleFactor` 非法。 |
| `10002` | `NOT_INITIALIZED` | 尚未调用 `init(context)`，或模型尚未初始化成功。 |
| `10003` | `INIT_MODEL_FAILED` | 模型复制、校验、加载或 native 初始化失败。 |
| `10004` | `UNSUPPORTED_FORMAT` | 像素格式不受支持，例如直接向 `PixelMap` 接口传入不支持的格式。 |
| `10005` | `PIXEL_MAP_READ_FAILED` | `PixelMap` 信息读取或像素读取失败。 |
| `10006` | `DECODE_FAILED` | native 识别过程失败；不表示“没有二维码”。 |

```ts
import { WeChatQrError, QrErrorCode } from '@devzeng/wechat_qrcode';

try {
  await WeChatQRKit.init(context);
} catch (error) {
  if (error instanceof WeChatQrError) {
    console.error(`初始化失败：${error.code} ${error.message}`);
    if (error.code === QrErrorCode.INIT_MODEL_FAILED) {
      // 可稍后重新调用 init(context)。
    }
  }
}
```

更完整的原始帧、裁剪和错误处理示例见 [example/usage.md](./example/usage.md)。版本变化见 [CHANGELOG.md](./CHANGELOG.md)。

## 许可与第三方声明

本库自身代码使用 MIT 许可证，详见 [LICENSE](./LICENSE)。

库中包含或链接微信 QRCode、ZXing、OpenCV、Protobuf 及 Caffe 模型，其中微信 QRCode 代码来自 [opencv_contrib 的 wechat_qrcode 模块](https://github.com/opencv/opencv_contrib/tree/4.x/modules/wechat_qrcode)，Caffe 模型来自 [WeChatCV/opencv_3rdparty](https://github.com/WeChatCV/opencv_3rdparty)。再分发前请阅读 [THIRD_PARTY_NOTICE.md](./src/main/resources/rawfile/third_party/THIRD_PARTY_NOTICE.md) 和 [THIRD_PARTY_LICENSES.md](./src/main/resources/rawfile/third_party/THIRD_PARTY_LICENSES.md)，并确认 Caffe 模型的再分发条件。
