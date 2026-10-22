import { faceDetector } from '@kit.CoreVisionKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { loadPixelMap, LoadedImage, pickImage } from './common/ImageHelper';

interface PoseAxis {
  color: string;
  label: string;
  x: number;
  y: number;
  z: number;
}

@Component
export struct FaceDetectionPage {
  @State chooseImage: PixelMap | undefined = undefined;
  @State dataValues: string = '';
  @State faces: faceDetector.Face[] = [];
  @State imageWidth: number = 0;
  @State imageHeight: number = 0;
  @State canvasWidth: number = 0;
  @State canvasHeight: number = 0;
  // 人脸检测唯一可配置的参数：是否开启遮挡检测
  @State enableFaceBlock: boolean = false;
  private canvasReady: boolean = false;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  async aboutToAppear(): Promise<void> {
    await this.initDetector();
  }

  async aboutToDisappear(): Promise<void> {
    await faceDetector.release();
    hilog.info(0x0000, 'faceDetectorSample', 'Face detector released successfully');
  }

  private async initDetector(): Promise<void> {
    try {
      const initResult = await faceDetector.init({ faceBlock: this.enableFaceBlock });
      hilog.info(0x0000, 'faceDetectorSample', `Face detector init, faceBlock=${this.enableFaceBlock}, result=${initResult}`);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'faceDetectorSample', `Init with config failed: ${err.message}, fallback to default`);
      this.enableFaceBlock = false;
      await faceDetector.init();
    }
  }

  // faceBlock 只能通过重新 init 生效：先 release 再 init，然后重跑检测
  private async updateFaceBlock(isOn: boolean): Promise<void> {
    if (isOn === this.enableFaceBlock) {
      return;
    }
    this.enableFaceBlock = isOn;
    try {
      await faceDetector.release();
      await faceDetector.init({ faceBlock: isOn });
      hilog.info(0x0000, 'faceDetectorSample', `faceBlock switched to ${isOn}`);
      if (this.chooseImage) {
        this.faces = [];
        this.dataValues = '重新检测中...';
        this.drawPoseAxes();
        await this.detectFaces(this.chooseImage);
      }
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'faceDetectorSample', `Switch faceBlock failed: ${err.message}`);
      this.dataValues = `切换 faceBlock 失败: ${err.message}`;
    }
  }

  build() {
    NavDestination() {
      Column() {
        // 可配置参数
        Row() {
          Column() {
            Text('遮挡检测 faceBlock')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Text('开启后 block 返回 0/1，关闭时为 -1')
              .fontSize(11)
              .fontColor('#8A8A8E')
              .margin({ top: 3 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Toggle({ type: ToggleType.Switch, isOn: this.enableFaceBlock })
            .selectedColor('#1E6FE8')
            .onChange((isOn: boolean) => {
              void this.updateFaceBlock(isOn);
            })
        }
        .width('92%')
        .padding(12)
        .margin({ top: 8 })
        .backgroundColor(Color.White)
        .borderRadius(10)

        Row({ space: 8 }) {
          // 左：原图
          Stack() {
            Image(this.chooseImage)
              .objectFit(ImageFit.Contain)
              .width('100%')
              .height('100%')
            if (!this.chooseImage) {
              Text('未选择图片')
                .fontSize(11)
                .fontColor('#AEAEB2')
            }
          }
          .layoutWeight(1)
          .height(170)
          .backgroundColor('#E4E4E9')
          .borderRadius(8)
          .clip(true)

          // 右：人脸姿态坐标轴
          Stack() {
            Image(this.chooseImage)
              .objectFit(ImageFit.Contain)
              .width('100%')
              .height('100%')
            if (!this.chooseImage) {
              Text('未选择图片')
                .fontSize(11)
                .fontColor('#AEAEB2')
            }
            Canvas(this.ctx)
              .width('100%')
              .height('100%')
              .onReady(() => {
                this.canvasReady = true;
                this.drawPoseAxes();
              })
          }
          .layoutWeight(1)
          .height(170)
          .backgroundColor('#E4E4E9')
          .borderRadius(8)
          .clip(true)
          .onAreaChange((oldArea: Area, newArea: Area) => {
            const width = parseFloat(newArea.width.toString());
            const height = parseFloat(newArea.height.toString());
            if (!isNaN(width) && !isNaN(height)) {
              this.canvasWidth = width;
              this.canvasHeight = height;
              this.drawPoseAxes();
            }
          })
        }
        .width('92%')
        .margin({ top: 8 })

        // 原始 JSON
        Scroll() {
          Column() {
            Text(this.dataValues)
              .fontSize(11)
              .width('100%')
              .textAlign(TextAlign.Start)
              .wordBreak(WordBreak.BREAK_ALL)
              .copyOption(CopyOptions.LocalDevice)
          }
          .width('100%')
          .padding(8)
        }
        .width('92%')
        .height(70)
        .margin({ top: 8 })
        .backgroundColor(Color.White)
        .borderRadius(8)
        .align(Alignment.TopStart)
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.None)

        // 每张人脸一张卡片
        List({ space: 8 }) {
          ForEach(this.faces, (face: faceDetector.Face, index: number) => {
            ListItem() {
              this.faceCard(face, index)
            }
          }, (face: faceDetector.Face, index: number) => index.toString())
        }
        .width('92%')
        .layoutWeight(1)
        .margin({ top: 8 })
        .scrollBar(BarState.Auto)

        Button('选择图片')
          .type(ButtonType.Capsule)
          .fontColor(Color.White)
          .width('60%')
          .height(40)
          .margin({ top: 6, bottom: 10 })
          .onClick(() => {
            void this.selectImage();
          })
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#F2F3F5')
    }
    .title('人脸检测')
    .backgroundColor('#F2F3F5')
  }

  @Builder
  faceCard(face: faceDetector.Face, index: number) {
    Column() {
      Row() {
        Text(`人脸 ${index + 1}`)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
        Blank()
        Text(`置信度 ${(face.probability * 100).toFixed(2)}%`)
          .fontSize(12)
          .fontColor('#2BA84A')
      }
      .width('100%')

      Divider()
        .color('#EEEEEE')
        .margin({ top: 6, bottom: 6 })

      Row() {
        Text('probability')
          .fontSize(11)
          .fontColor('#999999')
          .width(72)
        Text(`${face.probability}`)
          .fontSize(11)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Row() {
        Text('block')
          .fontSize(11)
          .fontColor('#999999')
          .width(72)
        Text(this.blockText(face.block))
          .fontSize(11)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 5 })
      .alignItems(VerticalAlign.Top)

      Row() {
        Text('pose')
          .fontSize(11)
          .fontColor('#999999')
          .width(72)
        Text(`yaw ${face.pose.yaw.toFixed(2)}°, pitch ${face.pose.pitch.toFixed(2)}°, roll ${face.pose.roll.toFixed(2)}°`)
          .fontSize(11)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 5 })
      .alignItems(VerticalAlign.Top)

      Row() {
        Text('rect')
          .fontSize(11)
          .fontColor('#999999')
          .width(72)
        Text(`left ${face.rect.left}, top ${face.rect.top}, width ${face.rect.width}, height ${face.rect.height}`)
          .fontSize(11)
          .fontColor('#333333')
          .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 5 })
      .alignItems(VerticalAlign.Top)

      Row() {
        Text('points')
          .fontSize(11)
          .fontColor('#999999')
          .width(72)
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(face.points, (point: faceDetector.FacePoint, pointIndex: number) => {
            Text(`${this.pointName(pointIndex)} (${Math.round(point.x)}, ${Math.round(point.y)})`)
              .fontSize(11)
              .fontColor('#1E6FE8')
              .backgroundColor('#EAF1FE')
              .borderRadius(4)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .margin({ right: 4, bottom: 4 })
          }, (point: faceDetector.FacePoint, pointIndex: number) => pointIndex.toString())
        }
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 5 })
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .padding(10)
    .backgroundColor(Color.White)
    .borderRadius(10)
  }

  // 不要引用 faceDetector.FaceBlock 枚举对象，部分设备运行时未导出该对象，只按数值判断
  private blockText(block: faceDetector.FaceBlock | undefined): string {
    if (block === undefined) {
      return '未返回';
    }
    const value: number = block;
    if (value === -1) {
      return '-1（未开启遮挡检测）';
    }
    if (value === 0) {
      return '0（无遮挡）';
    }
    if (value === 1) {
      return '1（被遮挡）';
    }
    return `${value}`;
  }

  private pointName(index: number): string {
    const names: string[] = ['左眼', '右眼', '鼻尖', '左嘴角', '右嘴角'];
    if (index >= 0 && index < names.length) {
      return names[index];
    }
    return `P${index}`;
  }

  // 人脸局部坐标轴（X 右、Y 上、Z 朝向观察者）按 pose 旋转后正交投影
  // 约定：+yaw -> 朝向图片左侧；+pitch -> 朝向图片上方；+roll -> 顺时针
  private project(x: number, y: number, z: number, pose: faceDetector.FacePose): number[] {
    const d2r = Math.PI / 180;
    const yaw = pose.yaw * d2r;
    const pitch = pose.pitch * d2r;
    const roll = pose.roll * d2r;

    // 绕 Y 轴旋转 -yaw
    const cy = Math.cos(yaw);
    const sy = Math.sin(yaw);
    const x1 = x * cy - z * sy;
    const z1 = x * sy + z * cy;
    const y1 = y;

    // 绕 X 轴旋转 -pitch
    const cp = Math.cos(pitch);
    const sp = Math.sin(pitch);
    const y2 = y1 * cp + z1 * sp;
    const x2 = x1;

    // 绕 Z 轴旋转 -roll
    const cr = Math.cos(roll);
    const sr = Math.sin(roll);
    const x3 = x2 * cr + y2 * sr;
    const y3 = -x2 * sr + y2 * cr;

    // 正交投影：X 向右、Y 向上；Z 朝向观察者，长度随偏转角度缩短
    return [x3, -y3];
  }

  private drawArrowHead(fromX: number, fromY: number, toX: number, toY: number, color: string): void {
    const dx = toX - fromX;
    const dy = toY - fromY;
    const length = Math.sqrt(dx * dx + dy * dy);
    if (length < 1) {
      return;
    }
    const ux = dx / length;
    const uy = dy / length;
    const size = Math.min(6, length * 0.35);
    this.ctx.fillStyle = color;
    this.ctx.beginPath();
    this.ctx.moveTo(toX, toY);
    this.ctx.lineTo(toX - ux * size - uy * size * 0.55, toY - uy * size + ux * size * 0.55);
    this.ctx.lineTo(toX - ux * size + uy * size * 0.55, toY - uy * size - ux * size * 0.55);
    this.ctx.closePath();
    this.ctx.fill();
  }

  private drawPoseAxes(): void {
    if (!this.canvasReady || this.canvasWidth <= 0 || this.canvasHeight <= 0) {
      return;
    }
    this.ctx.clearRect(0, 0, this.canvasWidth, this.canvasHeight);
    if (!this.chooseImage || this.imageWidth <= 0 || this.imageHeight <= 0 || this.faces.length === 0) {
      return;
    }

    const scale = Math.min(this.canvasWidth / this.imageWidth, this.canvasHeight / this.imageHeight);
    const offsetX = (this.canvasWidth - this.imageWidth * scale) / 2;
    const offsetY = (this.canvasHeight - this.imageHeight * scale) / 2;

    this.ctx.font = '9px sans-serif';
    this.ctx.textAlign = 'left';
    this.ctx.textBaseline = 'bottom';

    for (let i = 0; i < this.faces.length; i++) {
      const face = this.faces[i];
      const rect = face.rect;
      if (rect.width <= 0 || rect.height <= 0) {
        continue;
      }

      const originX = offsetX + (rect.left + rect.width / 2) * scale;
      const originY = offsetY + (rect.top + rect.height / 2) * scale;
      const axisLength = Math.max(12, Math.min(rect.width, rect.height) * 0.7 * scale);

      const axes: PoseAxis[] = [
        { color: '#E84026', label: 'X', x: 1, y: 0, z: 0 },
        { color: '#2BA84A', label: 'Y', x: 0, y: 1, z: 0 },
        { color: '#1E6FE8', label: 'Z', x: 0, y: 0, z: 1 }
      ];

      for (let j = 0; j < axes.length; j++) {
        const axis = axes[j];
        const direction = this.project(axis.x, axis.y, axis.z, face.pose);
        const tipX = originX + direction[0] * axisLength;
        const tipY = originY + direction[1] * axisLength;
        const projectedLength = Math.sqrt(direction[0] * direction[0] + direction[1] * direction[1]) * axisLength;

        // Z 轴几乎正对观察者时长度接近 0，用小圆环表示“朝向屏幕外”
        if (projectedLength < 1.2) {
          if (axis.z === 1) {
            this.ctx.strokeStyle = axis.color;
            this.ctx.lineWidth = 1;
            this.ctx.beginPath();
            this.ctx.arc(originX, originY, 4, 0, Math.PI * 2);
            this.ctx.stroke();
          }
          continue;
        }

        this.ctx.strokeStyle = axis.color;
        this.ctx.fillStyle = axis.color;
        this.ctx.lineWidth = 2;
        this.ctx.beginPath();
        this.ctx.moveTo(originX, originY);
        this.ctx.lineTo(tipX, tipY);
        this.ctx.stroke();

        this.drawArrowHead(originX, originY, tipX, tipY, axis.color);
        this.ctx.fillText(axis.label, tipX + 3, tipY - 2);
      }

      this.ctx.beginPath();
      this.ctx.arc(originX, originY, 3, 0, Math.PI * 2);
      this.ctx.fillStyle = '#FFFFFF';
      this.ctx.fill();
      this.ctx.strokeStyle = '#333333';
      this.ctx.lineWidth = 1;
      this.ctx.stroke();
    }
  }

  private async selectImage(): Promise<void> {
    try {
      const uri = await pickImage();
      if (!uri) {
        return;
      }
      const loaded: LoadedImage = await loadPixelMap(uri);
      this.chooseImage = loaded.pixelMap;
      this.imageWidth = loaded.width;
      this.imageHeight = loaded.height;
      this.faces = [];
      this.dataValues = '检测中...';
      this.drawPoseAxes();
      await this.detectFaces(loaded.pixelMap);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'faceDetectorSample', `Load image failed. Code: ${err.code}, message: ${err.message}`);
      this.dataValues = `加载图片失败: ${err.message}`;
    }
  }

  private async detectFaces(pixelMap: PixelMap): Promise<void> {
    try {
      let visionInfo: faceDetector.VisionInfo = {
        pixelMap: pixelMap
      };
      const data: faceDetector.Face[] = await faceDetector.detect(visionInfo);
      if (!Array.isArray(data)) {
        this.dataValues = 'Unexpected data format';
        return;
      }
      this.faces = data;
      if (data.length === 0) {
        this.dataValues = 'No face is detected in the image. Select an image that contains a face.';
      } else {
        const faceString = JSON.stringify(data);
        hilog.info(0x0000, 'faceDetectorSample', 'faceString data is ' + faceString);
        this.dataValues = faceString;
      }
      this.drawPoseAxes();
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(0x0000, 'faceDetectorSample', `Face detection failed. Code: ${err.code}, message: ${err.message}`);
      this.faces = [];
      this.dataValues = `Error: ${err.message}`;
      this.drawPoseAxes();
    }
  }
}
