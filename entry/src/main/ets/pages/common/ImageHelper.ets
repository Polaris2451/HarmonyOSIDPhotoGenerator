import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';

export interface LoadedImage {
  pixelMap: PixelMap;
  width: number;
  height: number;
  // 解码前的原图尺寸（用于判断超分是否会溢出）
  sourceWidth: number;
  sourceHeight: number;
}

// 拉起图库选择一张图片，返回 uri（取消时返回空字符串）
export async function pickImage(): Promise<string> {
  const picker = new photoAccessHelper.PhotoViewPicker();
  const result = await picker.select({
    MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
    maxSelectNumber: 1
  });
  if (!result.photoUris || result.photoUris.length === 0) {
    return '';
  }
  return result.photoUris[0];
}

// 读取 uri 并解码为 RGBA_8888 的 PixelMap（Core Vision Kit 只支持该格式）
// maxSize > 0 时按长边等比缩小，避免大图解码占用过多内存
export async function loadPixelMap(uri: string, maxSize: number = 0): Promise<LoadedImage> {
  const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
  try {
    const source: image.ImageSource = image.createImageSource(file.fd);
    try {
      const options: image.DecodingOptions = {
        desiredPixelFormat: image.PixelMapFormat.RGBA_8888
      };
      const sourceInfo = await source.getImageInfo();
      const longSide = Math.max(sourceInfo.size.width, sourceInfo.size.height);
      if (maxSize > 0 && longSide > maxSize) {
        const ratio = maxSize / longSide;
        options.desiredSize = {
          width: Math.round(sourceInfo.size.width * ratio),
          height: Math.round(sourceInfo.size.height * ratio)
        };
      }
      const pixelMap = await source.createPixelMap(options);
      const info = pixelMap.getImageInfoSync();
      return {
        pixelMap: pixelMap,
        width: info.size.width,
        height: info.size.height,
        sourceWidth: sourceInfo.size.width,
        sourceHeight: sourceInfo.size.height
      };
    } finally {
      await source.release();
    }
  } finally {
    await fileIo.close(file);
  }
}
