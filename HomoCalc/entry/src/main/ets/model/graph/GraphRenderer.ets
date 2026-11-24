/**
 * 画布渲染器：网格、坐标轴、曲线、隐式等式、不等式区域。
 *
 * 从 GraphingView 迁出（阶段 2）。输入是 GraphRenderInput（视口/方程/线宽/精度/主题），
 * 输出是 GraphRenderOutput（追踪用的采样点与线段缓存），不持有任何 ArkUI 状态。
 */

import { FunctionPlotterEngine, Token } from '../FunctionPlotterEngine';
import { EquationKind, PlottableEquation } from './PlottableEquation';
import { Viewport } from './Viewport';
import { calculateStep, formatTick, worldToScreenX, worldToScreenY } from './ViewportTransform';

/** 线型 → Canvas 虚线数组 */
export function equationLineDash(style: string, width: number): number[] {
  if (style === 'dash') {
    return [width * 2, width];
  }
  if (style === 'dot') {
    return [width, width];
  }
  return [];
}

export class GraphRenderInput {
  equations: PlottableEquation[];
  viewport: Viewport;
  lineWidth: number;
  fineSampling: boolean;
  dark: boolean;

  constructor(equations: PlottableEquation[], viewport: Viewport, lineWidth: number,
    fineSampling: boolean, dark: boolean) {
    this.equations = equations;
    this.viewport = viewport;
    this.lineWidth = lineWidth;
    this.fineSampling = fineSampling;
    this.dark = dark;
  }
}

export class GraphRenderOutput {
  /** y=f(x) 曲线采样点（数学坐标），随绘制重建 */
  curveSamples: number[][] = [];
  /** 隐式曲线线段缓存（屏幕像素 x1,y1,x2,y2） */
  traceSegments: number[][] = [];
}

export class GraphRenderer {
  private engine: FunctionPlotterEngine;

  constructor(engine: FunctionPlotterEngine) {
    this.engine = engine;
  }

  /** 绘制整帧；画布尺寸为 0 时返回 null（调用方保留旧缓存） */
  render(ctx: CanvasRenderingContext2D, width: number, height: number,
    input: GraphRenderInput): GraphRenderOutput | null {
    if (width === 0 || height === 0) {
      return null;
    }
    const output: GraphRenderOutput = new GraphRenderOutput();
    ctx.clearRect(0, 0, width, height);
    this.drawGrid(ctx, width, height, input);

    for (let i = 0; i < input.equations.length; i++) {
      const item: PlottableEquation = input.equations[i];
      if (!item.visible || !item.valid) {
        continue;
      }
      ctx.save();
      ctx.setLineDash(equationLineDash(item.lineStyle, input.lineWidth));
      switch (item.kind) {
        case EquationKind.Inequality:
          this.drawInequalityRegion(ctx, width, height, item, input, output);
          break;
        case EquationKind.Equality:
          this.drawEqualityCurve(ctx, width, height, item, input, output);
          break;
        case EquationKind.VerticalLine:
          this.drawVerticalLine(ctx, width, height, item, input);
          break;
        case EquationKind.HorizontalLine:
          this.drawHorizontalLine(ctx, width, height, item, input);
          break;
        default:
          this.drawCurve(ctx, width, height, item, input, output);
          break;
      }
      ctx.restore();
    }
    return output;
  }

  /** 绘制 x = 常数 垂直线 */
  private drawVerticalLine(ctx: CanvasRenderingContext2D, w: number, h: number,
    item: PlottableEquation, input: GraphRenderInput): void {
    const vp: Viewport = input.viewport;
    if (item.verticalX < vp.xMin || item.verticalX > vp.xMax) {
      return;
    }
    const sx: number = worldToScreenX(vp, item.verticalX, w);
    ctx.strokeStyle = item.color();
    ctx.lineWidth = input.lineWidth;
    ctx.beginPath();
    ctx.moveTo(sx, 0);
    ctx.lineTo(sx, h);
    ctx.stroke();
  }

  /** 绘制 y = 常数 水平线 */
  private drawHorizontalLine(ctx: CanvasRenderingContext2D, w: number, h: number,
    item: PlottableEquation, input: GraphRenderInput): void {
    const vp: Viewport = input.viewport;
    if (item.horizontalY < vp.yMin || item.horizontalY > vp.yMax) {
      return;
    }
    const sy: number = worldToScreenY(vp, item.horizontalY, h);
    ctx.strokeStyle = item.color();
    ctx.lineWidth = input.lineWidth;
    ctx.beginPath();
    ctx.moveTo(0, sy);
    ctx.lineTo(w, sy);
    ctx.stroke();
  }

  /**
   * 隐式等式绘图：使用网格采样 + 符号变化定位零点（marching squares 简化版）。
   * 对每个网格单元，若四角 f 值符号不同则在该边上线性插值求零点，绘制线段。
   */
  private drawEqualityCurve(ctx: CanvasRenderingContext2D, w: number, h: number,
    item: PlottableEquation, input: GraphRenderInput, output: GraphRenderOutput): void {
    const vp: Viewport = input.viewport;
    const color: string = item.color();
    // 高精度模式下网格单元减半，捕捉更窄的曲线特征
    const cellPx: number = input.fineSampling ? 3 : 6;
    const cols: number = Math.ceil(w / cellPx);
    const rows: number = Math.ceil(h / cellPx);
    const dx: number = (vp.xMax - vp.xMin) / cols;
    const dy: number = (vp.yMax - vp.yMin) / rows;

    // 预计算网格角点 f 值（f = left - right）
    const grid: number[][] = [];
    for (let r = 0; r <= rows; r++) {
      grid[r] = [];
      for (let c = 0; c <= cols; c++) {
        const wx: number = vp.xMin + c * dx;
        const wy: number = vp.yMax - r * dy;
        const f: number = this.engine.evaluateEqualityAt(item.eqLeftTokens, item.eqRightTokens, wx, wy);
        grid[r][c] = (isFinite(f) && !isNaN(f)) ? f : NaN;
      }
    }

    ctx.strokeStyle = color;
    ctx.lineWidth = input.lineWidth;
    ctx.beginPath();

    // 对每个单元的四条边检查符号变化并插值
    const lerp = (a: number, b: number, fa: number, fb: number): number => {
      const t = fa / (fa - fb);
      return a + t * (b - a);
    };

    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        const f00 = grid[r][c];         // 左上
        const f10 = grid[r][c + 1];     // 右上
        const f01 = grid[r + 1][c];     // 左下
        const f11 = grid[r + 1][c + 1]; // 右下
        if (isNaN(f00) || isNaN(f10) || isNaN(f01) || isNaN(f11)) {
          continue;
        }

        const px0 = c * cellPx;
        const py0 = r * cellPx;
        const px1 = px0 + cellPx;
        const py1 = py0 + cellPx;

        const points: number[][] = [];
        // 上边：f00 - f10
        if ((f00 < 0) !== (f10 < 0)) {
          points.push([lerp(px0, px1, f00, f10), py0]);
        }
        // 右边：f10 - f11
        if ((f10 < 0) !== (f11 < 0)) {
          points.push([px1, lerp(py0, py1, f10, f11)]);
        }
        // 下边：f01 - f11
        if ((f01 < 0) !== (f11 < 0)) {
          points.push([lerp(px0, px1, f01, f11), py1]);
        }
        // 左边：f00 - f01
        if ((f00 < 0) !== (f01 < 0)) {
          points.push([px0, lerp(py0, py1, f00, f01)]);
        }

        // 通常 2 个交点，画线段；退化情况（4 个点）跳过
        if (points.length >= 2) {
          ctx.moveTo(points[0][0], points[0][1]);
          ctx.lineTo(points[1][0], points[1][1]);
          output.traceSegments.push([points[0][0], points[0][1], points[1][0], points[1][1]]);
        }
      }
    }

    ctx.stroke();
  }

  /** 绘制不等式区域（网格点填充 + 边界曲线） */
  private drawInequalityRegion(ctx: CanvasRenderingContext2D, w: number, h: number,
    item: PlottableEquation, input: GraphRenderInput, output: GraphRenderOutput): void {
    const vp: Viewport = input.viewport;
    const dotSpacing: number = input.fineSampling ? 4 : 8;
    const dotSize: number = 2;
    const color: string = item.color();

    ctx.fillStyle = color;

    for (let px = 0; px < w; px += dotSpacing) {
      for (let py = 0; py < h; py += dotSpacing) {
        const worldX: number = vp.xMin + (px / w) * (vp.xMax - vp.xMin);
        const worldY: number = vp.yMax - (py / h) * (vp.yMax - vp.yMin);

        if (this.engine.evaluateInequalityTokensAt(item.leftTokens, item.rightTokens,
          item.inequalityOp, worldX, worldY)) {
          ctx.fillRect(px, py, dotSize, dotSize);
        }
      }
    }

    // 绘制边界线（将不等式左侧当作 y=f(x) 绘制；含间断断笔处理）
    if (item.inequalityOp === '<=' || item.inequalityOp === '>=') {
      ctx.setLineDash([]);
    } else {
      ctx.setLineDash([5, 5]);
    }
    ctx.strokeStyle = color;
    ctx.lineWidth = input.lineWidth;
    this.strokeFunctionCurve(ctx, w, h, item.leftTokens, input.fineSampling ? 0.5 : 2, input, output);
    ctx.setLineDash([]);
  }

  private drawGrid(ctx: CanvasRenderingContext2D, w: number, h: number,
    input: GraphRenderInput): void {
    const vp: Viewport = input.viewport;
    const xStep: number = calculateStep(vp.xMax - vp.xMin);
    const yStep: number = calculateStep(vp.yMax - vp.yMin);
    // 主题配色（浅色 / 深色）
    const dark: boolean = input.dark;
    const gridColor: string = dark ? '#4F4F4F' : '#E5E5E5';
    const labelColor: string = dark ? '#B0B0B0' : '#858585';
    const axisColor: string = dark ? '#FFFFFF' : '#666666';
    const axisNameColor: string = dark ? '#FFFFFF' : '#333333';

    // 次网格线
    ctx.strokeStyle = gridColor;
    ctx.lineWidth = 1;

    const xStart: number = Math.ceil(vp.xMin / xStep) * xStep;
    ctx.font = '12px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'top';

    // 垂直网格线 + x 轴标签
    for (let x = xStart; x <= vp.xMax; x += xStep) {
      const sx: number = worldToScreenX(vp, x, w);
      ctx.beginPath();
      ctx.moveTo(sx, 0);
      ctx.lineTo(sx, h);
      ctx.stroke();

      const label: string = formatTick(x);
      if (x !== 0 && label !== '') {
        const axisY: number = (vp.yMin <= 0 && vp.yMax >= 0)
          ? Math.min(Math.max(worldToScreenY(vp, 0, h) + 4, 2), h - 16)
          : 2;
        ctx.fillStyle = labelColor;
        ctx.fillText(label, sx, axisY);
      }
    }

    // 水平网格线 + y 轴标签
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    const yStart: number = Math.ceil(vp.yMin / yStep) * yStep;
    for (let y = yStart; y <= vp.yMax; y += yStep) {
      const sy: number = worldToScreenY(vp, y, h);
      ctx.beginPath();
      ctx.moveTo(0, sy);
      ctx.lineTo(w, sy);
      ctx.stroke();

      const label: string = formatTick(y);
      if (y !== 0 && label !== '') {
        const axisX: number = (vp.xMin <= 0 && vp.xMax >= 0)
          ? Math.min(Math.max(worldToScreenX(vp, 0, w) - 6, 22), w - 2)
          : w - 2;
        ctx.fillStyle = labelColor;
        ctx.fillText(label, axisX, sy);
      }
    }

    // 坐标轴
    ctx.strokeStyle = axisColor;
    ctx.lineWidth = 1.5;

    if (vp.yMin <= 0 && vp.yMax >= 0) {
      const yZero: number = worldToScreenY(vp, 0, h);
      ctx.beginPath();
      ctx.moveTo(0, yZero);
      ctx.lineTo(w, yZero);
      ctx.stroke();
    }

    if (vp.xMin <= 0 && vp.xMax >= 0) {
      const xZero: number = worldToScreenX(vp, 0, w);
      ctx.beginPath();
      ctx.moveTo(xZero, 0);
      ctx.lineTo(xZero, h);
      ctx.stroke();
    }

    // 原点标 0
    if (vp.xMin <= 0 && vp.xMax >= 0 && vp.yMin <= 0 && vp.yMax >= 0) {
      ctx.fillStyle = axisColor;
      ctx.textAlign = 'right';
      ctx.textBaseline = 'top';
      ctx.fillText('0', worldToScreenX(vp, 0, w) - 4, worldToScreenY(vp, 0, h) + 4);
    }

    // x / y 轴名
    ctx.fillStyle = axisNameColor;
    ctx.font = 'italic 14px sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'bottom';
    ctx.fillText('x', w - 4, (vp.yMin <= 0 && vp.yMax >= 0) ? worldToScreenY(vp, 0, h) - 6 : h - 4);
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillText('y', (vp.xMin <= 0 && vp.xMax >= 0) ? worldToScreenX(vp, 0, w) + 6 : 4, 4);
  }

  /**
   * 逐采样绘制 y=f(x) 曲线（供普通曲线与不等式边界共用）。
   * 断笔条件：采样未定义（NaN/∞）、超出视口 100 倍高度、或相邻采样跳变过大
   * 且中点采样偏离线性插值（渐近线/间断点，如 tan(x)、1/(x-3)，避免错误插值连线）。
   * 同时将有效采样写入 output.curveSamples 供最近点追踪使用。
   */
  private strokeFunctionCurve(ctx: CanvasRenderingContext2D, w: number, h: number, tokens: Token[],
    sampleStepPx: number, input: GraphRenderInput, output: GraphRenderOutput): void {
    const vp: Viewport = input.viewport;
    const yRange: number = vp.yMax - vp.yMin;
    const samples: number = Math.max(1, Math.floor(w / sampleStepPx));
    const xStep: number = (vp.xMax - vp.xMin) / samples;

    ctx.beginPath();

    let penDown: boolean = false;
    let prevX: number = NaN;
    let prevY: number = NaN;

    for (let i = 0; i <= samples; i++) {
      const x: number = vp.xMin + i * xStep;
      const y: number = this.engine.evaluateTokensAt(tokens, x);

      if (isNaN(y) || !isFinite(y) || y < vp.yMin - 100 || y > vp.yMax + 100) {
        penDown = false;
        continue;
      }

      const sx: number = worldToScreenX(vp, x, w);
      const sy: number = worldToScreenY(vp, y, h);
      output.curveSamples.push([x, y]);

      if (penDown) {
        // 渐近线/间断检测：段内 y 跳变远超视口高度比例时，用中点采样验证连续性
        const jump: number = Math.abs(y - prevY);
        if (jump > yRange * 0.5) {
          const midY: number = this.engine.evaluateTokensAt(tokens, (prevX + x) / 2);
          const interp: number = (prevY + y) / 2;
          if (isNaN(midY) || !isFinite(midY) || Math.abs(midY - interp) > jump) {
            penDown = false;
          }
        }
      }

      if (!penDown) {
        ctx.moveTo(sx, sy);
        penDown = true;
      } else {
        ctx.lineTo(sx, sy);
      }
      prevX = x;
      prevY = y;
    }

    ctx.stroke();
  }

  private drawCurve(ctx: CanvasRenderingContext2D, w: number, h: number,
    item: PlottableEquation, input: GraphRenderInput, output: GraphRenderOutput): void {
    ctx.strokeStyle = item.color();
    ctx.lineWidth = input.lineWidth;
    // 高精度模式下按半像素采样，捕捉窄于采样步长的特征
    this.strokeFunctionCurve(ctx, w, h, item.tokens, input.fineSampling ? 0.5 : 2, input, output);
  }
}
