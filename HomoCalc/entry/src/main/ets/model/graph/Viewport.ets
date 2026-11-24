/**
 * 绘图视口：世界坐标范围。
 *
 * 从 GraphingView 迁出，供渲染器、坐标变换与页面共享。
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
