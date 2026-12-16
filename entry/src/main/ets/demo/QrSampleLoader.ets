import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';

export interface SampleSize {
  width: number;
  height: number;
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const sourceBuffer = bytes.buffer as ArrayBuffer;
  if (bytes.byteOffset === 0 && bytes.byteLength === sourceBuffer.byteLength) {
    return sourceBuffer;
  }
  return sourceBuffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
}

async function createImageSource(
  context: common.Context,
  rawFile: string,
): Promise<image.ImageSource> {
  const bytes = await context.resourceManager.getRawFileContent(rawFile);
  return image.createImageSource(toArrayBuffer(bytes));
}

export async function loadSampleSize(
  context: common.Context,
  rawFile: string,
): Promise<SampleSize> {
  const source = await createImageSource(context, rawFile);
  try {
    const info = await source.getImageInfo();
    return { width: info.size.width, height: info.size.height };
  } finally {
    await source.release();
  }
}

export async function decodeSamplePixelMap(
  context: common.Context,
  rawFile: string,
): Promise<image.PixelMap> {
  const source = await createImageSource(context, rawFile);
  try {
    return await source.createPixelMap({
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
    });
  } finally {
    await source.release();
  }
}
