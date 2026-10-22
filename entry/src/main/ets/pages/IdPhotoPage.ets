import { faceDetector, imageSuperResolution, subjectSegmentation, visionBase } from '@kit.CoreVisionKit';
import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { loadPixelMap, LoadedImage, pickImage } from './common/ImageHelper';

const YAW_LIMIT: number = 8;
const PITCH_LIMIT: number = 10;
const ROLL_LIMIT: number = 8;
const FACE_MIN_RATIO: number = 0.30;
const FACE_MAX_RATIO: number = 0.65;
// 超分固定放大 4 倍：输出像素/边长超出上限会占用大量内存甚至失败，此时跳过超分
const MAX_SR_OUTPUT_PIXELS: number = 4000000;
const MAX_SR_OUTPUT_SIDE: number = 4096;
const BG_COLORS: string[] = ['#FFFFFF', '#438EDB', '#D9001B'];

@Component
export struct IdPhotoPage {
  @State stage: number = 0; // 0 选图, 1 处理中, 2 不合格, 3 抠图确认, 4 换底色
  @State preview: PixelMap | undefined = undefined;
  @State composed: PixelMap | undefined = undefined;
  @State message: string = '';
  @State bgColor: string = '#FFFFFF';
  private source: PixelMap | undefined = undefined;
  private matting: Int32Array | undefined = undefined;
  private analyzer: imageSuperResolution.ImageSRAnalyzer | null = null;

  async aboutToAppear(): Promise<void> {
    try {
      await faceDetector.init();
      await subjectSegmentation.init();
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Init failed: ${err.message}`);
    }
  }

  async aboutToDisappear(): Promise<void> {
    if (this.analyzer !== null) {
      await this.analyzer.destroy();
      this.analyzer = null;
    }
    await faceDetector.release();
    await subjectSegmentation.release();
  }

  build() {
    NavDestination() {
      Column() {
        Stack() {
          if (this.composed !== undefined) {
            Image(this.composed)
              .objectFit(ImageFit.Contain)
              .width('100%')
              .height('100%')
          } else if (this.preview !== undefined) {
            Image(this.preview)
              .objectFit(ImageFit.Contain)
              .width('100%')
              .height('100%')
          } else {
            Text('拍摄或上传照片')
              .fontSize(13)
              .fontColor('#AEAEB2')
          }

          if (this.stage === 1) {
            Column() {
              LoadingProgress()
                .width(32)
                .height(32)
                .color('#1E6FE8')
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#66000000')
          }
        }
        .width('92%')
        .layoutWeight(1)
        .margin({ top: 10, bottom: 10 })
        .backgroundColor('#EFEFF2')
        .borderRadius(12)
        .clip(true)

        if (this.stage === 0) {
          Row({ space: 10 }) {
            Button('拍摄')
              .type(ButtonType.Capsule)
              .fontColor(Color.White)
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                void this.takePhoto();
              })
            Button('从相册选择')
              .type(ButtonType.Capsule)
              .fontColor('#1A1A1A')
              .backgroundColor('#E9E9EE')
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                void this.pickFromAlbum();
              })
          }
          .width('92%')
          .margin({ bottom: 12 })
        }

        if (this.stage === 2) {
          Text(this.message)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .margin({ bottom: 10 })
          Row({ space: 10 }) {
            Button('重新拍摄')
              .type(ButtonType.Capsule)
              .fontColor(Color.White)
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                void this.takePhoto();
              })
            Button('从相册选择')
              .type(ButtonType.Capsule)
              .fontColor('#1A1A1A')
              .backgroundColor('#E9E9EE')
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                void this.pickFromAlbum();
              })
          }
          .width('92%')
          .margin({ bottom: 12 })
        }

        if (this.stage === 3) {
          Row({ space: 10 }) {
            Button('重新选择')
              .type(ButtonType.Capsule)
              .fontColor('#1A1A1A')
              .backgroundColor('#E9E9EE')
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                void this.pickFromAlbum();
              })
            Button('下一步')
              .type(ButtonType.Capsule)
              .fontColor(Color.White)
              .layoutWeight(1)
              .height(44)
              .onClick(() => {
                this.stage = 4;
              })
          }
          .width('92%')
          .margin({ bottom: 12 })
        }

        if (this.stage === 4) {
          Row({ space: 14 }) {
            ForEach(BG_COLORS, (color: string) => {
              Stack() {
                Column()
                  .width(30)
                  .height(30)
                  .backgroundColor(color)
                  .borderRadius(15)
                  .border({ width: 1, color: '#D0D0D5' })
              }
              .width(38)
              .height(38)
              .borderRadius(19)
              .border({ width: this.bgColor === color ? 2 : 0, color: '#1E6FE8' })
              .onClick(() => {
                void this.setBackground(color);
              })
            }, (color: string) => color)
          }
          .margin({ bottom: 10 })

          Column() {
            SaveButton({
              icon: SaveIconStyle.FULL_FILLED,
              text: SaveDescription.SAVE_IMAGE,
              buttonType: ButtonType.Capsule
            })
              .width('60%')
              .height(40)
              .onClick((event: ClickEvent, result: SaveButtonOnClickResult) => {
                if (result === SaveButtonOnClickResult.SUCCESS) {
                  void this.save();
                }
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .margin({ bottom: 14 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F2F3F5')
    }
    .title('证件照制作')
    .backgroundColor('#F2F3F5')
  }

  private async takePhoto(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const path = `${ctx.cacheDir}/capture_${Date.now()}.jpg`;
      const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
      await fileIo.close(file);
      const saveUri = fileUri.getUriFromPath(path);
      const result = await cameraPicker.pick(ctx, [cameraPicker.PickerMediaType.PHOTO], {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_FRONT,
        saveUri: saveUri
      });
      if (result.resultCode !== 0) {
        return;
      }
      await this.handleUri(saveUri);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Camera failed: ${err.message}`);
      promptAction.showToast({ message: '拍摄失败，请重试' });
    }
  }

  private async pickFromAlbum(): Promise<void> {
    try {
      const uri = await pickImage();
      if (!uri) {
        return;
      }
      await this.handleUri(uri);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Pick failed: ${err.message}`);
      promptAction.showToast({ message: '选择图片失败' });
    }
  }

  private async handleUri(uri: string): Promise<void> {
    this.reset();
    this.stage = 1;
    try {
      const loaded: LoadedImage = await loadPixelMap(uri, 1024);
      this.preview = loaded.pixelMap;
      await this.process(loaded);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Process failed. Code: ${err.code}, message: ${err.message}`);
      this.message = '处理失败，请重试';
      this.stage = 2;
    }
  }

  private async process(loaded: LoadedImage): Promise<void> {
    const pixelMap = loaded.pixelMap;
    const faces: faceDetector.Face[] = await faceDetector.detect({ pixelMap: pixelMap });
    hilog.info(0x0000, 'idPhoto', `faces: ${faces.length}`);
    const issue = this.checkFaces(faces, loaded.height);
    if (issue.length > 0) {
      this.message = issue;
      this.stage = 2;
      return;
    }

    // 按原图像素判断：超分后是否会溢出
    let basePixelMap: PixelMap;
    if (this.canSuperResolution(loaded)) {
      basePixelMap = await this.superResolution(pixelMap);
    } else {
      hilog.info(0x0000, 'idPhoto', 'Skip super resolution: output would overflow');
      basePixelMap = pixelMap;
    }

    const seg = await subjectSegmentation.doSegmentation({
      pixelMap: basePixelMap
    }, {
      maxCount: 1,
      enableSubjectDetails: false,
      enableSubjectForegroundImage: true
    });
    if (seg.subjectCount < 1 || !seg.fullSubject) {
      this.message = '未识别到人像，请重试';
      this.stage = 2;
      return;
    }

    this.source = basePixelMap;
    this.matting = seg.fullSubject.mattingList;
    // 前景图这里用不到，及时释放
    if (seg.fullSubject.foregroundImage) {
      void seg.fullSubject.foregroundImage.release();
    }
    await this.setBackground('#FFFFFF');
    this.stage = 3;
  }

  private checkFaces(faces: faceDetector.Face[], imageHeight: number): string {
    if (faces.length === 0) {
      return '未检测到人脸';
    }
    if (faces.length > 1) {
      return '画面中只能有一人';
    }
    const pose = faces[0].pose;
    if (Math.abs(pose.yaw) > YAW_LIMIT) {
      return '请正对镜头';
    }
    if (Math.abs(pose.pitch) > PITCH_LIMIT) {
      return '请平视镜头';
    }
    if (Math.abs(pose.roll) > ROLL_LIMIT) {
      return '请勿歪头';
    }
    const ratio = faces[0].rect.height / imageHeight;
    if (ratio < FACE_MIN_RATIO) {
      return '请靠近一些';
    }
    if (ratio > FACE_MAX_RATIO) {
      return '请后退一些';
    }
    return '';
  }

  private canSuperResolution(loaded: LoadedImage): boolean {
    const outputPixels = loaded.sourceWidth * loaded.sourceHeight * 16;
    const outputSide = Math.max(loaded.sourceWidth, loaded.sourceHeight) * 4;
    return outputPixels <= MAX_SR_OUTPUT_PIXELS && outputSide <= MAX_SR_OUTPUT_SIDE;
  }

  private async superResolution(pixelMap: PixelMap): Promise<PixelMap> {
    if (this.analyzer === null) {
      this.analyzer = await imageSuperResolution.ImageSRAnalyzer.create();
    }
    const imageData: visionBase.ImageData = { pixelMap: pixelMap };
    const request: visionBase.Request = { inputData: imageData };
    const response: imageSuperResolution.ISPResponse = await this.analyzer.process(request);
    return response.pixelMap;
  }

  private async setBackground(color: string): Promise<void> {
    if (!this.source || !this.matting) {
      return;
    }
    try {
      const composed = await this.compose(this.source, this.matting, color);
      this.bgColor = color;
      const old = this.composed;
      this.composed = composed;
      if (old !== undefined) {
        void old.release();
      }
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Compose failed: ${err.message}`);
    }
  }

  // 用分割 mask 把超分图和纯色背景做 alpha 混合
  private async compose(source: PixelMap, mask: Int32Array, color: string): Promise<PixelMap> {
    const info = source.getImageInfoSync();
    const width = info.size.width;
    const height = info.size.height;
    const count = width * height;
    const srcBuffer = new ArrayBuffer(count * 4);
    await source.readPixelsToBuffer(srcBuffer);
    const src = new Uint8Array(srcBuffer);
    const dst = new Uint8Array(count * 4);
    const r = parseInt(color.substring(1, 3), 16);
    const g = parseInt(color.substring(3, 5), 16);
    const b = parseInt(color.substring(5, 7), 16);
    // readPixelsToBuffer 返回的是 PixelMap 自身的通道顺序，BGRA 时 R/B 要互换
    const isBgra = info.pixelFormat === image.PixelMapFormat.BGRA_8888;
    const rIndex = isBgra ? 2 : 0;
    const bIndex = isBgra ? 0 : 2;

    for (let i = 0; i < count; i++) {
      const p = i * 4;
      const alpha = (i < mask.length ? mask[i] : 0) / 255;
      const inv = 1 - alpha;
      dst[p] = src[p + rIndex] * alpha + r * inv;
      dst[p + 1] = src[p + 1] * alpha + g * inv;
      dst[p + 2] = src[p + bIndex] * alpha + b * inv;
      dst[p + 3] = 255;
    }

    const options: image.InitializationOptions = {
      size: { width: width, height: height },
      srcPixelFormat: isBgra ? image.PixelMapFormat.BGRA_8888 : image.PixelMapFormat.RGBA_8888,
      pixelFormat: image.PixelMapFormat.RGBA_8888,
      alphaType: image.AlphaType.OPAQUE,
      editable: false
    };
    return await image.createPixelMap(dst.buffer, options);
  }

  private async save(): Promise<void> {
    if (!this.composed) {
      return;
    }
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const helper = photoAccessHelper.getPhotoAccessHelper(ctx);
      const uri = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
      hilog.info(0x0000, 'idPhoto', `Saved uri: ${uri}`);
      const file = await fileIo.open(uri, fileIo.OpenMode.READ_WRITE);
      try {
        const packer = image.createImagePacker();
        const data = await packer.packing(this.composed, { format: 'image/jpeg', quality: 95 });
        await fileIo.write(file.fd, data);
        await packer.release();
      } finally {
        await fileIo.close(file);
      }
      promptAction.showToast({ message: '已保存到相册' });
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'idPhoto', `Save failed. Code: ${err.code}, message: ${err.message}`);
      promptAction.showToast({ message: '保存失败' });
    }
  }

  private reset(): void {
    const oldComposed = this.composed;
    this.composed = undefined;
    if (oldComposed !== undefined) {
      void oldComposed.release();
    }
    const oldPreview = this.preview;
    const oldSource = this.source;
    this.preview = undefined;
    this.source = undefined;
    if (oldPreview !== undefined) {
      void oldPreview.release();
    }
    if (oldSource !== undefined && oldSource !== oldPreview) {
      void oldSource.release();
    }
    this.matting = undefined;
    this.message = '';
    this.bgColor = '#FFFFFF';
  }
}
