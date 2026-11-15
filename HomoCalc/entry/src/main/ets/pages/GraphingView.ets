import { FunctionPlotterEngine } from '../model/FunctionPlotterEngine';

@Entry
@Component
export struct GraphingView {
  @State expression: string = 'x^2';
  @State isValid: boolean = true;
  @State viewport: Viewport = new Viewport(-10, 10, -10, 10);
  private engine: FunctionPlotterEngine = new FunctionPlotterEngine();
  private canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;

  aboutToAppear(): void {
    this.engine.parseExpression(this.expression);
  }

  build() {
    Column() {
      // 方程输入区
      Row({ space: 8 }) {
        Text('y =')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary_text'));

        TextInput({ text: this.expression })
          .fontSize(16)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .border({ width: 1, color: this.isValid ? $r('app.color.divider_color') : '#FF3B30' })
          .layoutWeight(1)
          .onChange((value: string) => {
            this.expression = value;
            this.isValid = this.engine.parseExpression(value);
            this.drawGraph();
          });

        Button('Plot')
          .fontSize(14)
          .backgroundColor($r('app.color.accent_color'))
          .fontColor(Color.White)
          .onClick(() => {
            this.drawGraph();
          });
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 8 });

      // 错误提示
      if (!this.isValid && this.expression.length > 0) {
        Text(`Invalid expression: ${this.engine.getParseError()}`)
          .fontSize(12)
          .fontColor('#FF3B30')
          .width('100%')
          .padding({ left: 16, bottom: 4 });
      }

      // Canvas 绘图区
      Stack() {
        Canvas(this.canvasContext)
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.card_background'))
          .onReady(() => {
            this.canvasWidth = this.canvasContext.width;
            this.canvasHeight = this.canvasContext.height;
            this.drawGraph();
          })
          .onAreaChange((_old: Area, newArea: Area) => {
            this.canvasWidth = newArea.width as number;
            this.canvasHeight = newArea.height as number;
            this.drawGraph();
          })
          .gesture(
            PinchGesture({ fingers: 2 })
              .onActionUpdate((event: PinchGestureEvent) => {
                this.handlePinch(event.scale);
              })
          )
          .parallelGesture(
            PanGesture()
              .onActionUpdate((event: PanGestureEvent) => {
                this.handlePan(event.offsetX, event.offsetY);
              })
          )
          .onClick(() => {
            // 双击重置视口（简化：单击重置）
            this.viewport = new Viewport(-10, 10, -10, 10);
            this.drawGraph();
          });
      }
      .layoutWeight(1)
      .width('100%');

      // 快捷函数按钮
      Row({ space: 8 }) {
        ForEach(['x^2', 'sin(x)', 'cos(x)', '1/x', 'sqrt(x)'], (expr: string) => {
          Button(expr)
            .fontSize(12)
            .backgroundColor($r('app.color.function_background'))
            .fontColor($r('app.color.primary_text'))
            .onClick(() => {
              this.expression = expr;
              this.engine.parseExpression(expr);
              this.isValid = true;
              this.drawGraph();
            });
        }, (expr: string) => expr)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 16 });
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'));
  }

  /**
   * 绘制图表
   */
  private drawGraph(): void {
    const ctx = this.canvasContext;
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w === 0 || h === 0) return;

    // 清除画布
    ctx.clearRect(0, 0, w, h);

    // 绘制网格和坐标轴
    this.drawGrid(ctx, w, h);

    // 绘制曲线
    if (this.isValid) {
      this.drawCurve(ctx, w, h);
    }
  }

  /**
   * 绘制网格和坐标轴
   */
  private drawGrid(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const vp = this.viewport;

    // 计算合适的网格间距
    const xStep = this.calculateStep(vp.xMax - vp.xMin);
    const yStep = this.calculateStep(vp.yMax - vp.yMin);

    // 绘制网格线
    ctx.strokeStyle = '#E5E5E5';
    ctx.lineWidth = 1;

    // 垂直线
    const xStart = Math.ceil(vp.xMin / xStep) * xStep;
    for (let x = xStart; x <= vp.xMax; x += xStep) {
      const sx = this.worldToScreenX(x, w);
      ctx.beginPath();
      ctx.moveTo(sx, 0);
      ctx.lineTo(sx, h);
      ctx.stroke();
    }

    // 水平线
    const yStart = Math.ceil(vp.yMin / yStep) * yStep;
    for (let y = yStart; y <= vp.yMax; y += yStep) {
      const sy = this.worldToScreenY(y, h);
      ctx.beginPath();
      ctx.moveTo(0, sy);
      ctx.lineTo(w, sy);
      ctx.stroke();
    }

    // 绘制坐标轴（x=0 和 y=0）
    ctx.strokeStyle = '#999999';
    ctx.lineWidth = 1.5;

    // X 轴（y=0）
    if (vp.yMin <= 0 && vp.yMax >= 0) {
      const yZero = this.worldToScreenY(0, h);
      ctx.beginPath();
      ctx.moveTo(0, yZero);
      ctx.lineTo(w, yZero);
      ctx.stroke();
    }

    // Y 轴（x=0）
    if (vp.xMin <= 0 && vp.xMax >= 0) {
      const xZero = this.worldToScreenX(0, w);
      ctx.beginPath();
      ctx.moveTo(xZero, 0);
      ctx.lineTo(xZero, h);
      ctx.stroke();
    }
  }

  /**
   * 绘制函数曲线
   */
  private drawCurve(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const vp = this.viewport;
    const samples = Math.floor(w / 2); // 每 2 像素采样一次
    const xStep = (vp.xMax - vp.xMin) / samples;

    ctx.strokeStyle = $r('app.color.accent_color').toString();
    ctx.lineWidth = 2;
    ctx.beginPath();

    let penDown = false;

    for (let i = 0; i <= samples; i++) {
      const x = vp.xMin + i * xStep;
      const y = this.engine.evaluateAt(x);

      if (isNaN(y) || !isFinite(y) || y < vp.yMin - 100 || y > vp.yMax + 100) {
        // 定义域外或超出视口，抬起画笔
        penDown = false;
        continue;
      }

      const sx = this.worldToScreenX(x, w);
      const sy = this.worldToScreenY(y, h);

      if (!penDown) {
        ctx.moveTo(sx, sy);
        penDown = true;
      } else {
        ctx.lineTo(sx, sy);
      }
    }

    ctx.stroke();
  }

  /**
   * 世界坐标 X → 屏幕坐标 X
   */
  private worldToScreenX(worldX: number, canvasWidth: number): number {
    const vp = this.viewport;
    return ((worldX - vp.xMin) / (vp.xMax - vp.xMin)) * canvasWidth;
  }

  /**
   * 世界坐标 Y → 屏幕坐标 Y（Y 轴翻转）
   */
  private worldToScreenY(worldY: number, canvasHeight: number): number {
    const vp = this.viewport;
    return canvasHeight - ((worldY - vp.yMin) / (vp.yMax - vp.yMin)) * canvasHeight;
  }

  /**
   * 计算合适的网格间距
   */
  private calculateStep(range: number): number {
    const rawStep = range / 10;
    const magnitude = Math.pow(10, Math.floor(Math.log10(rawStep)));
    const normalized = rawStep / magnitude;
    let step: number;
    if (normalized < 1.5) {
      step = 1;
    } else if (normalized < 3) {
      step = 2;
    } else if (normalized < 7) {
      step = 5;
    } else {
      step = 10;
    }
    return step * magnitude;
  }

  /**
   * 处理双指缩放
   */
  private handlePinch(scale: number): void {
    const vp = this.viewport;
    const centerX = (vp.xMin + vp.xMax) / 2;
    const centerY = (vp.yMin + vp.yMax) / 2;
    const xRange = (vp.xMax - vp.xMin) / scale;
    const yRange = (vp.yMax - vp.yMin) / scale;

    this.viewport = new Viewport(
      centerX - xRange / 2,
      centerX + xRange / 2,
      centerY - yRange / 2,
      centerY + yRange / 2
    );
    this.drawGraph();
  }

  /**
   * 处理拖拽平移
   */
  private handlePan(offsetX: number, offsetY: number): void {
    const vp = this.viewport;
    const xShift = -(offsetX / this.canvasWidth) * (vp.xMax - vp.xMin);
    const yShift = (offsetY / this.canvasHeight) * (vp.yMax - vp.yMin);

    this.viewport = new Viewport(
      vp.xMin + xShift,
      vp.xMax + xShift,
      vp.yMin + yShift,
      vp.yMax + yShift
    );
    this.drawGraph();
  }
}

/**
 * 视口类：定义绘图区域的世界坐标范围
 */
export class Viewport {
  xMin: number;
  xMax: number;
  yMin: number;
  yMax: number;

  constructor(xMin: number, xMax: number, yMin: number, yMax: number) {
    this.xMin = xMin;
    this.xMax = xMax;
    this.yMin = yMin;
    this.yMax = yMax;
  }
}
