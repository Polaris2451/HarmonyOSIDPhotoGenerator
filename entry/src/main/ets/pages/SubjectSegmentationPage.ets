import { subjectSegmentation } from '@kit.CoreVisionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { loadPixelMap, LoadedImage, pickImage } from './common/ImageHelper';

@Component
export struct SubjectSegmentationPage {
  @State original: PixelMap | undefined = undefined;
  @State foreground: PixelMap | undefined = undefined;
  @State subjectCount: number = 0;
  @State rectText: string = '';
  @State maskText: string = '';
  @State busy: boolean = false;
  @State hint: string = '选择一张图片，自动分割出最显著的主体';

  async aboutToAppear(): Promise<void> {
    try {
      await subjectSegmentation.init();
    } catch (error) {
      const err = error as BusinessError;
      this.hint = `初始化失败: ${err.message}`;
    }
  }

  async aboutToDisappear(): Promise<void> {
    await subjectSegmentation.release();
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column() {
            Text('主体分割')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
              .width('100%')

            Text('基于显著目标检测，把图片中最突出的主体从背景中分离出来，输出透明背景的前景图、0~255 的 mask 和主体包围盒。')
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
                Text('前景')
                  .fontSize(11)
                  .fontColor('#8A8A8E')
                  .margin({ bottom: 4 })
                Stack() {
                  Image(this.foreground)
                    .objectFit(ImageFit.Contain)
                    .width('100%')
                    .height('100%')
                  if (!this.foreground) {
                    Text('暂无结果')
                      .fontSize(11)
                      .fontColor('#AEAEB2')
                  }
                }
                .width('100%')
                .height(150)
                .backgroundColor('#FFFFFF')
                .borderRadius(8)
                .border({ width: 1, color: '#E5E5EA' })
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

            if (this.subjectCount > 0) {
              Column() {
                Row() {
                  Text('主体数量').fontSize(11).fontColor('#999999').width(70)
                  Text(`${this.subjectCount}`).fontSize(11).fontColor('#1A1A1A').layoutWeight(1)
                }
                .width('100%')
                Row() {
                  Text('主体包围盒').fontSize(11).fontColor('#999999').width(70)
                  Text(this.rectText).fontSize(11).fontColor('#1A1A1A').layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 5 })
                Row() {
                  Text('mask').fontSize(11).fontColor('#999999').width(70)
                  Text(this.maskText).fontSize(11).fontColor('#1A1A1A').layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 5 })
              }
              .width('100%')
              .padding(12)
              .margin({ top: 10 })
              .backgroundColor(Color.White)
              .borderRadius(10)
              .alignItems(HorizontalAlign.Start)
            }

            Column() {
              Text('核心接口')
                .fontSize(11)
                .fontColor('#8A8A8E')
                .width('100%')
              Text('const result = await subjectSegmentation.doSegmentation(\n' +
                '  { pixelMap },\n' +
                '  { maxCount: 1, enableSubjectForegroundImage: true }\n' +
                ');\n' +
                'result.fullSubject.foregroundImage  // 透明背景前景图')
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

        Button(this.busy ? '分割中...' : '选择图片')
          .type(ButtonType.Capsule)
          .fontColor(Color.White)
          .width('60%')
          .height(40)
          .margin({ top: 6, bottom: 10 })
          .enabled(!this.busy)
          .onClick(() => {
            void this.selectAndSegment();
          })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F2F3F5')
    }
    .title('主体分割')
    .backgroundColor('#F2F3F5')
  }

  private async selectAndSegment(): Promise<void> {
    try {
      const uri = await pickImage();
      if (!uri) {
        return;
      }
      const loaded: LoadedImage = await loadPixelMap(uri);
      this.original = loaded.pixelMap;
      this.foreground = undefined;
      this.subjectCount = 0;
      this.rectText = '';
      this.maskText = '';
      this.busy = true;
      this.hint = '分割中...';
      await this.segment(loaded.pixelMap);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'subjectSegmentation', `Load image failed: ${err.message}`);
      this.hint = `加载图片失败: ${err.message}`;
      this.busy = false;
    }
  }

  private async segment(pixelMap: PixelMap): Promise<void> {
    try {
      const result: subjectSegmentation.SegmentationResult = await subjectSegmentation.doSegmentation({
        pixelMap: pixelMap
      }, {
        maxCount: 1,
        enableSubjectDetails: false,
        enableSubjectForegroundImage: true
      });
      this.subjectCount = result.subjectCount;
      if (result.fullSubject) {
        this.foreground = result.fullSubject.foregroundImage;
        this.maskText = `${result.fullSubject.mattingList.length} 个像素值（0 背景 / 255 主体）`;
        const rect = result.fullSubject.subjectRectangle;
        this.rectText = `left ${rect.left}, top ${rect.top}, ${rect.width} × ${rect.height}`;
      }
      this.hint = result.subjectCount > 0 ? '分割完成，右侧为透明背景前景图' : '没有检测到显著主体';
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'subjectSegmentation', `Segmentation failed. Code: ${err.code}, message: ${err.message}`);
      this.hint = `分割失败（${err.code}）: ${err.message}`;
    } finally {
      this.busy = false;
    }
  }
}
