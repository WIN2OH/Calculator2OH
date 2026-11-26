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
import { CURVE_STEP_MIN_JUMP_PX, isStepJumpCandidate, shouldBreakCurveSegment } from './CurveContinuity';
import {
  BOUNDARY_FUNCTION,
  BOUNDARY_IMPLICIT,
  BOUNDARY_VERTICAL,
  InequalityBoundaryPlan,
  planInequalityBoundary
} from './InequalityBoundary';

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
    ctx.strokeStyle = item.color();
    ctx.lineWidth = input.lineWidth;
    this.strokeImplicitCurve(ctx, w, h, input, item.eqLeftTokens, item.eqRightTokens, output);
  }

  /**
   * 绘制 f(x,y)=0 的零等值线（f = left - right），供隐式等式与隐式不等式边界共用。
   * 调用方负责 strokeStyle/lineWidth/虚线样式。
   */
  private strokeImplicitCurve(ctx: CanvasRenderingContext2D, w: number, h: number,
    input: GraphRenderInput, leftTokens: Token[], rightTokens: Token[],
    output: GraphRenderOutput): void {
    const vp: Viewport = input.viewport;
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
        const f: number = this.engine.evaluateEqualityAt(leftTokens, rightTokens, wx, wy);
        grid[r][c] = (isFinite(f) && !isNaN(f)) ? f : NaN;
      }
    }

    // 对每个单元的四条边检查符号变化并插值，先收集线段
    const lerp = (a: number, b: number, fa: number, fb: number): number => {
      const t = fa / (fa - fb);
      return a + t * (b - a);
    };
    const segments: number[][] = [];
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

        // 通常 2 个交点；退化情况（4 个点）取前两个
        if (points.length >= 2) {
          segments.push([points[0][0], points[0][1], points[1][0], points[1][1]]);
          output.traceSegments.push([points[0][0], points[0][1], points[1][0], points[1][1]]);
        }
      }
    }

    // 把相邻单元共享端点的线段串成折线再描边：虚线样式不会在每个 6px 小段上重新起笔，
    // 隐式不等式边界因此能呈现正确的实线/虚线节奏。
    const pointKey = (x: number, y: number): string => `${Math.round(x * 100)},${Math.round(y * 100)}`;
    const adjacency: Map<string, number[]> = new Map<string, number[]>();
    const addIndex = (key: string, index: number): void => {
      const list: number[] | undefined = adjacency.get(key);
      if (list === undefined) {
        adjacency.set(key, [index]);
      } else {
        list.push(index);
      }
    };
    for (let i = 0; i < segments.length; i++) {
      addIndex(pointKey(segments[i][0], segments[i][1]), i);
      addIndex(pointKey(segments[i][2], segments[i][3]), i);
    }
    const visited: boolean[] = [];
    for (let i = 0; i < segments.length; i++) {
      visited.push(false);
    }
    const samePoint = (x1: number, y1: number, x2: number, y2: number): boolean => {
      return pointKey(x1, y1) === pointKey(x2, y2);
    };
    ctx.beginPath();
    for (let i = 0; i < segments.length; i++) {
      if (visited[i]) {
        continue;
      }
      visited[i] = true;
      const polyline: number[][] = [
        [segments[i][0], segments[i][1]],
        [segments[i][2], segments[i][3]]
      ];
      // 从末端向前接上共享端点的线段
      let extended: boolean = true;
      while (extended) {
        extended = false;
        const last: number[] = polyline[polyline.length - 1];
        const candidates: number[] | undefined = adjacency.get(pointKey(last[0], last[1]));
        if (candidates !== undefined) {
          for (let j = 0; j < candidates.length; j++) {
            const index: number = candidates[j];
            if (visited[index]) {
              continue;
            }
            const seg: number[] = segments[index];
            let nextX: number = seg[0];
            let nextY: number = seg[1];
            if (samePoint(seg[0], seg[1], last[0], last[1])) {
              nextX = seg[2];
              nextY = seg[3];
            }
            visited[index] = true;
            polyline.push([nextX, nextY]);
            extended = true;
            break;
          }
        }
      }
      // 从起点向后接上共享端点的线段
      extended = true;
      while (extended) {
        extended = false;
        const first: number[] = polyline[0];
        const candidates: number[] | undefined = adjacency.get(pointKey(first[0], first[1]));
        if (candidates !== undefined) {
          for (let j = 0; j < candidates.length; j++) {
            const index: number = candidates[j];
            if (visited[index]) {
              continue;
            }
            const seg: number[] = segments[index];
            let prevX: number = seg[2];
            let prevY: number = seg[3];
            if (samePoint(seg[2], seg[3], first[0], first[1])) {
              prevX = seg[0];
              prevY = seg[1];
            }
            visited[index] = true;
            polyline.unshift([prevX, prevY]);
            extended = true;
            break;
          }
        }
      }
      ctx.moveTo(polyline[0][0], polyline[0][1]);
      for (let k = 1; k < polyline.length; k++) {
        ctx.lineTo(polyline[k][0], polyline[k][1]);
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

    // 边界线：含等号（≤/≥）实线，严格不等号（</>）虚线，对齐 Windows 原版。
    // 能写成 y=f(x) 的按函数曲线；x=c 按竖线；其余（x²+y²≤1 等）按隐式零等值线。
    ctx.strokeStyle = color;
    ctx.lineWidth = input.lineWidth;
    const inclusive: boolean = item.inequalityOp === '<=' || item.inequalityOp === '>=';
    ctx.setLineDash(inclusive ? [] : equationLineDash('dash', input.lineWidth));
    const plan: InequalityBoundaryPlan = planInequalityBoundary(item.leftTokens, item.rightTokens);
    if (plan.mode === BOUNDARY_FUNCTION) {
      this.strokeFunctionCurve(ctx, w, h, plan.tokens, input.fineSampling ? 0.5 : 2, input, output);
    } else if (plan.mode === BOUNDARY_VERTICAL) {
      const constantX: number = this.engine.evaluateTokensAt(plan.tokens, 0);
      if (isFinite(constantX) && !isNaN(constantX) && constantX >= vp.xMin && constantX <= vp.xMax) {
        const sx: number = worldToScreenX(vp, constantX, w);
        ctx.beginPath();
        ctx.moveTo(sx, 0);
        ctx.lineTo(sx, h);
        ctx.stroke();
      }
    } else if (plan.mode === BOUNDARY_IMPLICIT) {
      this.strokeImplicitCurve(ctx, w, h, input, item.leftTokens, item.rightTokens, output);
    }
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
   * 断笔条件：采样未定义（NaN/∞）、超出视口 100 倍高度、渐近线大跳变，
   * 或阶跃函数（floor/ceil 等）的竖直跳变——判据见 CurveContinuity.shouldBreakCurveSegment。
   * 需要相邻采样与线段中点，因此先整段采样、给每段分类，再连线。
   * 同时将有效采样写入 output.curveSamples 供最近点追踪使用。
   */
  private strokeFunctionCurve(ctx: CanvasRenderingContext2D, w: number, h: number, tokens: Token[],
    sampleStepPx: number, input: GraphRenderInput, output: GraphRenderOutput): void {
    const vp: Viewport = input.viewport;
    const yRange: number = vp.yMax - vp.yMin;
    const samples: number = Math.max(1, Math.floor(w / sampleStepPx));
    const xStep: number = (vp.xMax - vp.xMin) / samples;

    const xs: number[] = [];
    const ys: number[] = [];
    const screenXs: number[] = [];
    const screenYs: number[] = [];
    const valid: boolean[] = [];
    for (let i = 0; i <= samples; i++) {
      const x: number = vp.xMin + i * xStep;
      const y: number = this.engine.evaluateTokensAt(tokens, x);
      const ok: boolean = !isNaN(y) && isFinite(y) && y >= vp.yMin - 100 && y <= vp.yMax + 100;
      xs.push(x);
      ys.push(y);
      valid.push(ok);
      screenXs.push(worldToScreenX(vp, x, w));
      screenYs.push(ok ? worldToScreenY(vp, y, h) : NaN);
    }

    // 第一遍：逐段分类（渐近线断笔、阶跃候选），供第二遍画线时回看/前瞻
    const segmentBreak: boolean[] = [];
    const segmentCandidate: boolean[] = [];
    const jumpWorlds: number[] = [];
    const jumpScreens: number[] = [];
    const midValids: boolean[] = [];
    const deviations: number[] = [];
    for (let i = 0; i <= samples; i++) {
      segmentBreak.push(false);
      segmentCandidate.push(false);
      jumpWorlds.push(NaN);
      jumpScreens.push(NaN);
      midValids.push(true);
      deviations.push(0);
    }
    for (let i = 1; i <= samples; i++) {
      if (!valid[i - 1] || !valid[i]) {
        continue;
      }
      const jumpWorld: number = Math.abs(ys[i] - ys[i - 1]);
      const jumpScreen: number = Math.abs(screenYs[i] - screenYs[i - 1]);
      jumpWorlds[i] = jumpWorld;
      jumpScreens[i] = jumpScreen;
      if (jumpWorld > yRange * 0.5 || jumpScreen > CURVE_STEP_MIN_JUMP_PX) {
        const midY: number = this.engine.evaluateTokensAt(tokens, (xs[i - 1] + xs[i]) / 2);
        midValids[i] = !isNaN(midY) && isFinite(midY);
        if (midValids[i]) {
          const midScreen: number = worldToScreenY(vp, midY, h);
          deviations[i] = Math.abs(midScreen - (screenYs[i - 1] + screenYs[i]) / 2);
        }
        segmentCandidate[i] = isStepJumpCandidate(jumpScreen, midValids[i], deviations[i]);
      }
    }
    for (let i = 1; i <= samples; i++) {
      if (!valid[i - 1] || !valid[i]) {
        continue;
      }
      const leftDelta: number = i >= 2 && valid[i - 2] ? Math.abs(ys[i - 1] - ys[i - 2]) : NaN;
      const rightDelta: number = i + 1 <= samples && valid[i + 1] ? Math.abs(ys[i + 1] - ys[i]) : NaN;
      const leftCandidate: boolean = i >= 2 ? segmentCandidate[i - 1] : false;
      const rightCandidate: boolean = i + 1 <= samples ? segmentCandidate[i + 1] : false;
      segmentBreak[i] = shouldBreakCurveSegment(jumpWorlds[i], jumpScreens[i], yRange,
        midValids[i], deviations[i], leftDelta, rightDelta, leftCandidate, rightCandidate);
    }

    // 第二遍：按断笔标记连线
    ctx.beginPath();
    let penDown: boolean = false;
    for (let i = 0; i <= samples; i++) {
      if (!valid[i]) {
        penDown = false;
        continue;
      }
      const x: number = xs[i];
      const y: number = ys[i];
      const sx: number = screenXs[i];
      const sy: number = screenYs[i];
      output.curveSamples.push([x, y]);

      if (penDown && segmentBreak[i]) {
        penDown = false;
      }
      if (!penDown) {
        ctx.moveTo(sx, sy);
        penDown = true;
      } else {
        ctx.lineTo(sx, sy);
      }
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
