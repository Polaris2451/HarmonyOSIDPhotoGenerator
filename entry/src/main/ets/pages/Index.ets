import { FaceDetectionPage } from './FaceDetectionPage';
import { IdPhotoPage } from './IdPhotoPage';
import { SubjectSegmentationPage } from './SubjectSegmentationPage';
import { SuperResolutionPage } from './SuperResolutionPage';

class FeatureItem {
  badge: string;
  color: string;
  title: string;
  route: string;

  constructor(badge: string, color: string, title: string, route: string) {
    this.badge = badge;
    this.color = color;
    this.title = title;
    this.route = route;
  }
}

@Entry
@Component
struct Index {
  private pathStack: NavPathStack = new NavPathStack();
  private features: FeatureItem[] = [
    new FeatureItem('01', '#E84026', '人脸检测', 'faceDetection'),
    new FeatureItem('02', '#2BA84A', '主体分割', 'subjectSegmentation'),
    new FeatureItem('03', '#1E6FE8', '图像超分', 'superResolution')
  ];

  @Builder
  pageMap(name: string) {
    if (name === 'idPhoto') {
      IdPhotoPage()
    } else if (name === 'faceDetection') {
      FaceDetectionPage()
    } else if (name === 'subjectSegmentation') {
      SubjectSegmentationPage()
    } else if (name === 'superResolution') {
      SuperResolutionPage()
    }
  }

  build() {
    Navigation(this.pathStack) {
      Scroll() {
        Column() {
          Text('Core Vision Kit')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A1A')
            .width('100%')
          Text('示例程序')
            .fontSize(14)
            .fontColor('#8A8A8E')
            .width('100%')
            .margin({ top: 6 })

          Row() {
            Text('ID')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .width(44)
              .height(44)
              .textAlign(TextAlign.Center)
              .backgroundColor('#E84026')
              .borderRadius(12)
            Text('本地证件照生成')
              .fontSize(17)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
              .layoutWeight(1)
              .margin({ left: 12 })
            Text('›')
              .fontSize(24)
              .fontColor('#C7C7CC')
          }
          .width('100%')
          .padding(16)
          .margin({ top: 24 })
          .backgroundColor(Color.White)
          .borderRadius(12)
          .onClick(() => {
            this.pathStack.pushPath({ name: 'idPhoto' });
          })

          Text('教程')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .width('100%')
            .margin({ top: 24, bottom: 10 })

          ForEach(this.features, (item: FeatureItem) => {
            Row() {
              Text(item.badge)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
                .width(44)
                .height(44)
                .textAlign(TextAlign.Center)
                .backgroundColor(item.color)
                .borderRadius(12)
              Text(item.title)
                .fontSize(17)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A1A1A')
                .layoutWeight(1)
                .margin({ left: 12 })
              Text('›')
                .fontSize(24)
                .fontColor('#C7C7CC')
            }
            .width('100%')
            .padding(16)
            .backgroundColor(Color.White)
            .borderRadius(12)
            .margin({ bottom: 10 })
            .onClick(() => {
              this.pathStack.pushPath({ name: item.route });
            })
          }, (item: FeatureItem) => item.route)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 24 })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
    }
    .navDestination(this.pageMap)
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .backgroundColor('#F2F3F5')
  }
}
