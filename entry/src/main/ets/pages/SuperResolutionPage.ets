import { imageSuperResolution, visionBase } from '@kit.CoreVisionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { loadPixelMap, LoadedImage, pickImage } from './common/ImageHelper';

@Component
export struct SuperResolutionPage {
  @State original: PixelMap | undefined = undefined;
  @State enhanced: PixelMap | undefined = undefined;
  @State inputSize: string = '';
  @State outputSize: string = '';
  @State hint: string = '选择一张图片，体验图像超分辨率增强（需 API 26+）';
  @State busy: boolean = false;
  private analyzer: imageSuperResolution.ImageSRAnalyzer | null = null;

  async aboutToDisappear(): Promise<void> {
    if (this.analyzer !== null) {
      await this.analyzer.destroy();
      this.analyzer = null;
    }
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Text('图像超分')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
              .width('100%')

            Text('对低分辨率、模糊或压缩痕迹明显的图片进行画质增强，输出更清晰的高分辨率图像。')
              .fontSize(12)
              .fontColor('#6B6B70')
              .lineHeight(18)
              .margin({ top: 8 })
              .width('100%')

            Row({ space: 8 }) {
              Column() {
                Text('原图')
                  .fontSize(11)
                  .fontColor('#8A8A8E')
                  .margin({ bottom: 4 })
                Stack() {
                  Image(this.original)
                    .objectFit(ImageFit.Contain)
                    .width('100%')
                    .height('100%')
                  if (!this.original) {
                    Text('未选择图片')
                      .fontSize(11)
                      .fontColor('#AEAEB2')
                  }
                }
                .width('100%')
                .height(150)
                .backgroundColor('#FFFFFF')
                .border({ width: 1, color: '#E5E5EA' })
                .borderRadius(8)
                .clip(true)
              }
              .layoutWeight(1)

              Column() {
                Text('超分结果')
                  .fontSize(11)
                  .fontColor('#8A8A8E')
                  .margin({ bottom: 4 })
                Stack() {
                  Image(this.enhanced)
                    .objectFit(ImageFit.Contain)
                    .width('100%')
                    .height('100%')
                  if (!this.enhanced) {
                    Text('暂无结果')
                      .fontSize(11)
                      .fontColor('#AEAEB2')
                  }
                }
                .width('100%')
                .height(150)
                .backgroundColor('#FFFFFF')
                .border({ width: 1, color: '#E5E5EA' })
                .borderRadius(8)
                .clip(true)
              }
              .layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 12 })

            Text(this.hint)
              .fontSize(11)
              .fontColor('#8A8A8E')
              .width('100%')
              .margin({ top: 8 })

            if (this.inputSize.length > 0) {
              Row() {
                Text('输入尺寸').fontSize(11).fontColor('#999999').width(70)
                Text(this.inputSize).fontSize(11).fontColor('#1A1A1A').layoutWeight(1)
                Text(this.outputSize.length > 0 ? '输出' : '')
                  .fontSize(11)
                  .fontColor('#999999')
                  .width(40)
                Text(this.outputSize).fontSize(11).fontColor('#1A1A1A')
              }
              .width('100%')
              .padding(12)
              .margin({ top: 10 })
              .backgroundColor(Color.White)
              .borderRadius(10)
            }

            Column() {
              Text('核心接口')
                .fontSize(11)
                .fontColor('#8A8A8E')
                .width('100%')
              Text('const analyzer = await ImageSRAnalyzer.create();\n' +
                'const request = new visionBase.Request();\n' +
                'request.inputData = { pixelMap };\n' +
                'const response = await analyzer.process(request);\n' +
                'response.pixelMap  // 超分后的图片\n' +
                'await analyzer.destroy();')
                .fontSize(10)
                .fontColor('#D4D4D4')
                .lineHeight(16)
                .width('100%')
                .margin({ top: 6 })
            }
            .width('100%')
            .padding(12)
            .margin({ top: 10 })
            .backgroundColor('#1E1E1E')
            .borderRadius(10)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)

        Button(this.busy ? '处理中...' : '选择图片')
          .type(ButtonType.Capsule)
          .fontColor(Color.White)
          .width('60%')
          .height(40)
          .margin({ top: 6, bottom: 10 })
          .enabled(!this.busy)
          .onClick(() => {
            void this.selectAndEnhance();
          })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F2F3F5')
    }
    .title('图像超分')
    .backgroundColor('#F2F3F5')
  }

  private async selectAndEnhance(): Promise<void> {
    try {
      const uri = await pickImage();
      if (!uri) {
        return;
      }
      const loaded: LoadedImage = await loadPixelMap(uri);
      let pixelMap = loaded.pixelMap;
      let width = loaded.width;
      let height = loaded.height;
      // 超分固定放大 4 倍，输入太大输出会达到上亿像素，这里先把长边限制在 640
      const maxSide = Math.max(width, height);
      if (maxSide > 640) {
        const ratio = 640 / maxSide;
        await pixelMap.scale(ratio, ratio);
        const info = pixelMap.getImageInfoSync();
        width = info.size.width;
        height = info.size.height;
      }
      this.original = pixelMap;
      this.enhanced = undefined;
      this.inputSize = `${width} × ${height}`;
      this.outputSize = '';
      this.busy = true;
      this.hint = '超分处理中，请稍候...';
      await this.enhance(pixelMap);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'imageSuperResolution', `Load image failed: ${err.message}`);
      this.hint = `加载图片失败: ${err.message}`;
      this.busy = false;
    }
  }

  private async getAnalyzer(): Promise<imageSuperResolution.ImageSRAnalyzer | null> {
    if (this.analyzer !== null) {
      return this.analyzer;
    }
    try {
      this.analyzer = await imageSuperResolution.ImageSRAnalyzer.create();
      return this.analyzer;
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'imageSuperResolution', `Create analyzer failed. Code: ${err.code}, message: ${err.message}`);
      this.hint = `当前设备暂不支持图像超分: ${err.message}`;
      return null;
    }
  }

  private async enhance(pixelMap: PixelMap): Promise<void> {
    const analyzer = await this.getAnalyzer();
    if (analyzer === null) {
      this.busy = false;
      return;
    }
    try {
      const imageData: visionBase.ImageData = { pixelMap: pixelMap };
      const request: visionBase.Request = { inputData: imageData };
      const response: imageSuperResolution.ISPResponse = await analyzer.process(request);
      this.enhanced = response.pixelMap;
      const info = response.pixelMap.getImageInfoSync();
      this.outputSize = `${info.size.width} × ${info.size.height}`;
      this.hint = '超分完成，可对比左右两张图';
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'imageSuperResolution', `Super resolution failed. Code: ${err.code}, message: ${err.message}`);
      this.hint = `超分失败（${err.code}）: ${err.message}`;
    } finally {
      this.busy = false;
    }
  }
}
