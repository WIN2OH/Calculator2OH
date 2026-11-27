/**
 * 视图自动适配：按当前方程自动调整视口 x/y 最大值最小值。
 *
 * 对齐 Windows 原版「重置视图」默认分支（Grapher::ResetGrid → renderer->ResetRange() /
 * TryPlotGraph(false, false)）：不是回到固定的 (±10, ±10)，而是让绘图引擎按当前
 * 方程重新选择合适的显示范围。原版闭源引擎的行为按采样规则复现：
 *
 * - x 轴：按方程聚合——曲线在默认 [−10, 10] 内有足够覆盖时保持默认窗口；
 *   定义域偏离默认窗口的函数（如 ln(x−25)）在宽窗口探测有限段后框住域边界附近；
 *   垂直线常数独立成窗（±10 居中），多个来源之间取并集。
 * - y 轴：对每条可见曲线在各自 x 窗口内采样取范围；含间断（NaN/±∞）或相邻采样
 *   跳变远超中位跳变（渐近线，如 tan、1/(x−a)）的曲线回退默认 [−10, 10]；
 *   保留最小可读跨度，采样得到的范围四周加边距。
 * - 隐式方程（f(x,y)=0，或无法写成 y=f(x) 的隐式不等式边界）：在候选尺度窗口内
 *   用网格符号变化定位零等值线上的点，按这些点的包围盒拟合；某个尺度内找不到
 *   曲线时依次尝试更大/更小的窗口（覆盖大圆、小圆等不同尺度特征），全部失败
 *   才保持默认窗口。
 *
 * 纯 TypeScript，不依赖 ArkUI，可在 Node 下直接测试。
 */

import { FunctionPlotterEngine, Token } from '../FunctionPlotterEngine';
import { EquationKind, PlottableEquation } from './PlottableEquation';
import {
  BOUNDARY_FUNCTION,
  BOUNDARY_IMPLICIT,
  BOUNDARY_VERTICAL,
  InequalityBoundaryPlan,
  planInequalityBoundary
} from './InequalityBoundary';
import { Viewport } from './Viewport';

/**
   * 极值核心窗口：当多项式尾部把 y 轴拉到离极值区很远时，
   * 把 x 轴收缩到内部极值附近，让曲线形状可读。
   */
  class CoreFit {
    xMin: number;
    xMax: number;
    ys: number[];

    constructor(xMin: number, xMax: number, ys: number[]) {
      this.xMin = xMin;
      this.xMax = xMax;
      this.ys = ys;
    }
  }

  /**
   * 从默认窗口采样中识别内部极值；若尾部把 y 跨度放大 ≥ CORE_Y_RATIO 倍，
   * 返回收缩到 [minExtremumX − pad, maxExtremumX + pad] 的重新采样结果。
   * 抛物线/单调函数只有 0–1 个极值时不收缩，保持原版默认窗口行为。
   */
  function extremaCore(engine: FunctionPlotterEngine, tokens: Token[],
    xMin: number, xMax: number, ys: number[]): CoreFit | null {
    if (ys.length < 16) {
      return null;
    }
    let lo: number = ys[0];
    let hi: number = ys[0];
    for (let i = 1; i < ys.length; i++) {
      if (ys[i] < lo) {
        lo = ys[i];
      }
      if (ys[i] > hi) {
        hi = ys[i];
      }
    }
    const fullSpan: number = hi - lo;
    if (fullSpan < 10) {
      return null;
    }
    const eps: number = Math.max(1e-12, fullSpan * 1e-9);
    const extremumIndices: number[] = [];
    let previousDirection: number = 0;
    for (let i = 1; i < ys.length; i++) {
      const delta: number = ys[i] - ys[i - 1];
      if (Math.abs(delta) <= eps) {
        continue;
      }
      const direction: number = delta > 0 ? 1 : -1;
      if (previousDirection !== 0 && direction !== previousDirection) {
        extremumIndices.push(i - 1);
      }
      previousDirection = direction;
    }
    if (extremumIndices.length < ViewAutoFit.CORE_MIN_EXTREMA) {
      return null;
    }
    const step: number = (xMax - xMin) / (ys.length - 1);
    let coreMinX: number = xMin + extremumIndices[0] * step;
    let coreMaxX: number = coreMinX;
    let coreLo: number = ys[extremumIndices[0]];
    let coreHi: number = coreLo;
    for (let i = 0; i < extremumIndices.length; i++) {
      const x: number = xMin + extremumIndices[i] * step;
      const y: number = ys[extremumIndices[i]];
      if (x < coreMinX) {
        coreMinX = x;
      }
      if (x > coreMaxX) {
        coreMaxX = x;
      }
      if (y < coreLo) {
        coreLo = y;
      }
      if (y > coreHi) {
        coreHi = y;
      }
    }
    const coreXSpan: number = coreMaxX - coreMinX;
    if (coreXSpan <= 0 || coreXSpan >= ViewAutoFit.CORE_MAX_X_RATIO * (xMax - xMin)) {
      return null;
    }
    const coreYSpan: number = coreHi - coreLo;
    if (fullSpan <= ViewAutoFit.CORE_Y_RATIO * Math.max(1, coreYSpan)) {
      return null;
    }
    const pad: number = Math.max(ViewAutoFit.CORE_PAD_MIN, coreXSpan * ViewAutoFit.CORE_PAD_RATIO);
    const windowMin: number = Math.max(xMin, coreMinX - pad);
    const windowMax: number = Math.min(xMax, coreMaxX + pad);
    if (!(windowMin < windowMax)) {
      return null;
    }
    const resampled: number[] = [];
    for (let i = 0; i <= ViewAutoFit.SAMPLE_COUNT; i++) {
      const x: number = windowMin + (windowMax - windowMin) * i / ViewAutoFit.SAMPLE_COUNT;
      const y: number = engine.evaluateTokensAt(tokens, x);
      if (!ViewAutoFit.usable(y)) {
        return null;
      }
      resampled.push(y);
    }
    return new CoreFit(windowMin, windowMax, resampled);
  }

/** 单条曲线的拟合结果；useDefaultY 表示 y 轴回退默认窗口 */
class CurveFit {
  xMin: number;
  xMax: number;
  yMin: number;
  yMax: number;
  useDefaultY: boolean;

  constructor(xMin: number, xMax: number, yMin: number, yMax: number, useDefaultY: boolean) {
    this.xMin = xMin;
    this.xMax = xMax;
    this.yMin = yMin;
    this.yMax = yMax;
    this.useDefaultY = useDefaultY;
  }
}

/** 隐式曲线来源：f(x,y) = leftTokens − rightTokens = 0 */
class ImplicitSource {
  leftTokens: Token[];
  rightTokens: Token[];

  constructor(leftTokens: Token[], rightTokens: Token[]) {
    this.leftTokens = leftTokens;
    this.rightTokens = rightTokens;
  }
}

export class ViewAutoFit {
  /** 默认半跨度：无可拟合信息时回到原版初始视图 (±10, ±10) */
  static readonly DEFAULT_HALF_SPAN: number = 10;
  /** 默认窗口与宽窗口探测的采样点数 */
  static readonly SAMPLE_COUNT: number = 400;
  static readonly WIDE_SAMPLES: number = 4000;
  /** 宽探测窗口边界 */
  static readonly WIDE_LIMIT: number = 1000;
  /** 默认窗口内有限采样跨度占比 ≥ 该值视为"默认窗口可用" */
  static readonly MIN_COVERAGE: number = 0.45;
  /** 有限段宽度 ≥ 该值时改为框住域边界（宽度 20 ≈ 原版默认窗口宽） */
  static readonly FRAME_MIN_WIDTH: number = 60;
  /** 域边界框选的内外缩进 */
  static readonly FRAME_INSET: number = 2;
  static readonly FRAME_WIDTH: number = 20;
  /** 相邻采样最大跳变 > 中位跳变 × 该倍数视为间断（渐近线） */
  static readonly JUMP_RATIO: number = 100;
  /** 采样值绝对上限：超过按未定义处理（数值爆炸） */
  static readonly SAMPLE_Y_CAP: number = 1e6;
  /** y 范围最小跨度：常数函数 / 水平线也能得到可读视图 */
  static readonly MIN_SPAN: number = 2;
  /** 采样得到的范围四周留白比例与下限 */
  static readonly PAD_RATIO: number = 0.1;
  static readonly PAD_MIN: number = 1;
  /** 极值核心窗口：至少两个内部极值、x 跨度占比上限、y 跨度被尾部放大倍数 */
  static readonly CORE_MIN_EXTREMA: number = 2;
  static readonly CORE_MAX_X_RATIO: number = 0.8;
  static readonly CORE_Y_RATIO: number = 20;
  static readonly CORE_PAD_RATIO: number = 0.15;
  static readonly CORE_PAD_MIN: number = 1;
  /** 隐式曲线包围盒扫描：网格单元数（每边）与候选半跨度，由大到小尝试不同尺度特征 */
  static readonly IMPLICIT_CELLS: number = 64;
  static readonly IMPLICIT_SCALES: number[] = [10, 100, 1000, 1, 0.1, 0.01];

  /**
   * 按当前可见且有效的方程自动适配视图。
   * 没有任何可拟合信息（无曲线、无常数线）时返回默认 (±10, ±10)。
   */
  static fit(engine: FunctionPlotterEngine, equations: PlottableEquation[]): Viewport {
    // x 范围按拟合结果聚合（NaN 表示尚无来源）；全部无来源时回退默认窗口
    let xMin: number = NaN;
    let xMax: number = NaN;
    const curves: Token[][] = [];
    const yConstants: number[] = [];
    const implicitSources: ImplicitSource[] = [];

    for (let i = 0; i < equations.length; i++) {
      const eq: PlottableEquation = equations[i];
      if (!eq.visible || !eq.valid) {
        continue;
      }
      if (eq.kind === EquationKind.Curve) {
        if (eq.tokens.length > 0) {
          curves.push(eq.tokens);
        }
      } else if (eq.kind === EquationKind.Inequality) {
        // 函数边界参与曲线拟合；x=c 边界按竖线居中；隐式边界（如 x²+y²≤1）走隐式包围盒
        const plan: InequalityBoundaryPlan = planInequalityBoundary(eq.leftTokens, eq.rightTokens);
        if (plan.mode === BOUNDARY_FUNCTION) {
          curves.push(plan.tokens);
        } else if (plan.mode === BOUNDARY_VERTICAL) {
          const constantX: number = engine.evaluateTokensAt(plan.tokens, 0);
          if (isFinite(constantX) && !isNaN(constantX)) {
            const window: number[] = ViewAutoFit.applyVerticalLine(constantX, xMin, xMax);
            xMin = window[0];
            xMax = window[1];
          }
        } else if (plan.mode === BOUNDARY_IMPLICIT) {
          implicitSources.push(new ImplicitSource(eq.leftTokens, eq.rightTokens));
        }
      } else if (eq.kind === EquationKind.VerticalLine) {
        if (isFinite(eq.verticalX) && !isNaN(eq.verticalX)) {
          const window: number[] = ViewAutoFit.applyVerticalLine(eq.verticalX, xMin, xMax);
          xMin = window[0];
          xMax = window[1];
        }
      } else if (eq.kind === EquationKind.HorizontalLine) {
        if (isFinite(eq.horizontalY) && !isNaN(eq.horizontalY)) {
          yConstants.push(eq.horizontalY);
        }
      } else if (eq.kind === EquationKind.Equality) {
        // 隐式等式 f(x,y)=0：按零等值线的包围盒拟合
        if (eq.eqLeftTokens.length > 0 && eq.eqRightTokens.length > 0) {
          implicitSources.push(new ImplicitSource(eq.eqLeftTokens, eq.eqRightTokens));
        }
      }
    }

    let yMin: number = NaN;
    let yMax: number = NaN;
    let yPadded: boolean = false; // y 范围来自真实采样时才加边距

    for (let c = 0; c < curves.length; c++) {
      const fit: CurveFit | null = ViewAutoFit.fitCurve(engine, curves[c]);
      if (fit === null) {
        // 曲线完全无法采样：保证默认窗口可见
        xMin = ViewAutoFit.unionLo(xMin, -ViewAutoFit.DEFAULT_HALF_SPAN);
        xMax = ViewAutoFit.unionHi(xMax, ViewAutoFit.DEFAULT_HALF_SPAN);
        yMin = ViewAutoFit.unionLo(yMin, -ViewAutoFit.DEFAULT_HALF_SPAN);
        yMax = ViewAutoFit.unionHi(yMax, ViewAutoFit.DEFAULT_HALF_SPAN);
        continue;
      }
      xMin = ViewAutoFit.unionLo(xMin, fit.xMin);
      xMax = ViewAutoFit.unionHi(xMax, fit.xMax);
      if (fit.useDefaultY) {
        yMin = ViewAutoFit.unionLo(yMin, -ViewAutoFit.DEFAULT_HALF_SPAN);
        yMax = ViewAutoFit.unionHi(yMax, ViewAutoFit.DEFAULT_HALF_SPAN);
      } else {
        yMin = ViewAutoFit.unionLo(yMin, fit.yMin);
        yMax = ViewAutoFit.unionHi(yMax, fit.yMax);
        yPadded = true;
      }
    }

    for (let i = 0; i < implicitSources.length; i++) {
      const source: ImplicitSource = implicitSources[i];
      const fit: CurveFit | null = ViewAutoFit.fitImplicit(engine, source.leftTokens, source.rightTokens);
      if (fit === null) {
        // 找不到零等值线（空集/单点/超出所有候选尺度）：保持默认窗口
        xMin = ViewAutoFit.unionLo(xMin, -ViewAutoFit.DEFAULT_HALF_SPAN);
        xMax = ViewAutoFit.unionHi(xMax, ViewAutoFit.DEFAULT_HALF_SPAN);
        yMin = ViewAutoFit.unionLo(yMin, -ViewAutoFit.DEFAULT_HALF_SPAN);
        yMax = ViewAutoFit.unionHi(yMax, ViewAutoFit.DEFAULT_HALF_SPAN);
        continue;
      }
      xMin = ViewAutoFit.unionLo(xMin, fit.xMin);
      xMax = ViewAutoFit.unionHi(xMax, fit.xMax);
      yMin = ViewAutoFit.unionLo(yMin, fit.yMin);
      yMax = ViewAutoFit.unionHi(yMax, fit.yMax);
      yPadded = true;
    }

    for (let i = 0; i < yConstants.length; i++) {
      const c: number = yConstants[i];
      yMin = ViewAutoFit.unionLo(yMin, c);
      yMax = ViewAutoFit.unionHi(yMax, c);
      yPadded = true;
    }

    if (isNaN(yMin) || isNaN(yMax)) {
      // 没有任何 y 数据（例如仅有窗口内的垂直线）：y 保持默认窗口
      yMin = -ViewAutoFit.DEFAULT_HALF_SPAN;
      yMax = ViewAutoFit.DEFAULT_HALF_SPAN;
      yPadded = false;
    }
    if (isNaN(xMin) || isNaN(xMax)) {
      // 没有 x 数据（例如仅有水平线）：x 保持默认窗口
      xMin = -ViewAutoFit.DEFAULT_HALF_SPAN;
      xMax = ViewAutoFit.DEFAULT_HALF_SPAN;
    }

    if (yMax - yMin < ViewAutoFit.MIN_SPAN) {
      const mid: number = (yMin + yMax) / 2;
      yMin = mid - ViewAutoFit.MIN_SPAN / 2;
      yMax = mid + ViewAutoFit.MIN_SPAN / 2;
      yPadded = true;
    }
    // 已是默认窗口（含间断回退）时不再外扩，保持原版 (±10, ±10) 形态
    if (yPadded && !(yMin === -ViewAutoFit.DEFAULT_HALF_SPAN && yMax === ViewAutoFit.DEFAULT_HALF_SPAN)) {
      const pad: number = Math.max(ViewAutoFit.PAD_MIN, (yMax - yMin) * ViewAutoFit.PAD_RATIO);
      yMin -= pad;
      yMax += pad;
    }

    if (!ViewAutoFit.sane(xMin, xMax, yMin, yMax)) {
      return new Viewport(-ViewAutoFit.DEFAULT_HALF_SPAN, ViewAutoFit.DEFAULT_HALF_SPAN,
        -ViewAutoFit.DEFAULT_HALF_SPAN, ViewAutoFit.DEFAULT_HALF_SPAN);
    }
    return new Viewport(xMin, xMax, yMin, yMax);
  }

  /** 拟合单条曲线；返回 null 表示整条曲线在探测窗口内无有效采样 */
  private static fitCurve(engine: FunctionPlotterEngine, tokens: Token[]): CurveFit | null {
    // 第一步：默认窗口 [-10, 10] 的有限覆盖跨度
    let first: number = -1;
    let last: number = -1;
    for (let i = 0; i <= ViewAutoFit.SAMPLE_COUNT; i++) {
      const x: number = -ViewAutoFit.DEFAULT_HALF_SPAN
        + 2 * ViewAutoFit.DEFAULT_HALF_SPAN * i / ViewAutoFit.SAMPLE_COUNT;
      const y: number = engine.evaluateTokensAt(tokens, x);
      if (ViewAutoFit.usable(y)) {
        if (first < 0) {
          first = i;
        }
        last = i;
      }
    }

    let xMin: number;
    let xMax: number;
    if (first >= 0 && (last - first) / ViewAutoFit.SAMPLE_COUNT >= ViewAutoFit.MIN_COVERAGE) {
      // 函数在默认窗口内有足够存在感：保持原版默认窗口
      xMin = -ViewAutoFit.DEFAULT_HALF_SPAN;
      xMax = ViewAutoFit.DEFAULT_HALF_SPAN;
    } else {
      // 第二步：宽窗口探测最大有限段，框住定义域边界附近
      const run: number[] = ViewAutoFit.largestFiniteRun(engine, tokens);
      if (run.length < 2) {
        return null;
      }
      const a: number = run[0];
      const b: number = run[1];
      const width: number = b - a;
      if (a <= -ViewAutoFit.WIDE_LIMIT + 1 && b >= ViewAutoFit.WIDE_LIMIT - 1) {
        xMin = -ViewAutoFit.DEFAULT_HALF_SPAN;
        xMax = ViewAutoFit.DEFAULT_HALF_SPAN;
      } else if (width >= ViewAutoFit.FRAME_MIN_WIDTH) {
        // 定义域延伸很远：框住靠近默认窗口的域边界（宽度 20）
        if (a > -ViewAutoFit.DEFAULT_HALF_SPAN) {
          xMin = a - ViewAutoFit.FRAME_INSET;
          xMax = a + ViewAutoFit.FRAME_WIDTH - ViewAutoFit.FRAME_INSET;
        } else if (b < ViewAutoFit.DEFAULT_HALF_SPAN) {
          xMin = b - ViewAutoFit.FRAME_WIDTH + ViewAutoFit.FRAME_INSET;
          xMax = b + ViewAutoFit.FRAME_INSET;
        } else {
          xMin = a - ViewAutoFit.FRAME_INSET;
          xMax = a + ViewAutoFit.FRAME_WIDTH - ViewAutoFit.FRAME_INSET;
        }
      } else {
        const pad: number = Math.max(ViewAutoFit.FRAME_INSET, width * ViewAutoFit.PAD_RATIO);
        xMin = a - pad;
        xMax = b + pad;
      }
    }

    // y 轴：在拟合窗口内采样
    let ys: number[] = [];
    const diffs: number[] = [];
    let maxJump: number = 0;
    let hasBreak: boolean = false;
    let prev: number = NaN;
    for (let i = 0; i <= ViewAutoFit.SAMPLE_COUNT; i++) {
      const x: number = xMin + (xMax - xMin) * i / ViewAutoFit.SAMPLE_COUNT;
      const y: number = engine.evaluateTokensAt(tokens, x);
      if (!ViewAutoFit.usable(y)) {
        hasBreak = true;
        prev = NaN;
        continue;
      }
      ys.push(y);
      if (isFinite(prev) && !isNaN(prev)) {
        const d: number = Math.abs(y - prev);
        diffs.push(d);
        if (d > maxJump) {
          maxJump = d;
        }
      }
      prev = y;
    }

    if (ys.length === 0 || hasBreak) {
      return new CurveFit(xMin, xMax, NaN, NaN, true);
    }
    // 渐近线检测：最大跳变远超中位跳变（tan、1/(x−a)），线性拟合无意义
    if (diffs.length >= 10) {
      const sorted: number[] = diffs.slice();
      sorted.sort((p: number, q: number) => p - q);
      const median: number = sorted[Math.floor(sorted.length / 2)];
      if (median > 0 && maxJump > ViewAutoFit.JUMP_RATIO * median) {
        return new CurveFit(xMin, xMax, NaN, NaN, true);
      }
    }
    // 多项式尾部把 y 轴拉得过大时，收缩到内部极值附近的可读窗口
    const core: CoreFit | null = extremaCore(engine, tokens, xMin, xMax, ys);
    if (core !== null) {
      xMin = core.xMin;
      xMax = core.xMax;
      ys = core.ys;
    }

    let lo: number = ys[0];
    let hi: number = ys[0];
    for (let i = 1; i < ys.length; i++) {
      if (ys[i] < lo) {
        lo = ys[i];
      }
      if (ys[i] > hi) {
        hi = ys[i];
      }
    }
    return new CurveFit(xMin, xMax, lo, hi, false);
  }

  /**
   * 拟合隐式曲线 f(x,y)=0：按候选尺度从大到小扫描零等值线包围盒。
   * 大尺度优先，保证双曲线/大圆等先拿到完整形状；小尺度兜底原点附近的小圆。
   */
  private static fitImplicit(engine: FunctionPlotterEngine, leftTokens: Token[],
    rightTokens: Token[]): CurveFit | null {
    for (let i = 0; i < ViewAutoFit.IMPLICIT_SCALES.length; i++) {
      const bounds: number[] | null = ViewAutoFit.implicitBounds(
        engine, leftTokens, rightTokens, ViewAutoFit.IMPLICIT_SCALES[i]);
      if (bounds === null) {
        continue;
      }
      let xMin: number = bounds[0];
      let xMax: number = bounds[1];
      const yMin: number = bounds[2];
      const yMax: number = bounds[3];
      // x 轴：保留最小可读跨度，再加与曲线一致的比例边距
      if (xMax - xMin < ViewAutoFit.MIN_SPAN) {
        const mid: number = (xMin + xMax) / 2;
        xMin = mid - ViewAutoFit.MIN_SPAN / 2;
        xMax = mid + ViewAutoFit.MIN_SPAN / 2;
      }
      const pad: number = Math.max(ViewAutoFit.PAD_MIN, (xMax - xMin) * ViewAutoFit.PAD_RATIO);
      return new CurveFit(xMin - pad, xMax + pad, yMin, yMax, false);
    }
    return null;
  }

  /**
   * 在 [-scale, scale]² 网格上找 f(x,y)=left-right 的零等值线点，返回包围盒
   * [xMin, xMax, yMin, yMax]；没有符号变化（空集/单点/特征小于网格）返回 null。
   */
  private static implicitBounds(engine: FunctionPlotterEngine, leftTokens: Token[],
    rightTokens: Token[], scale: number): number[] | null {
    const cells: number = ViewAutoFit.IMPLICIT_CELLS;
    const size: number = cells + 1;
    const step: number = (scale * 2) / cells;
    const grid: number[] = [];
    for (let r = 0; r < size; r++) {
      const wy: number = -scale + r * step;
      for (let c = 0; c < size; c++) {
        const wx: number = -scale + c * step;
        const f: number = engine.evaluateEqualityAt(leftTokens, rightTokens, wx, wy);
        grid.push((isFinite(f) && !isNaN(f)) ? f : NaN);
      }
    }

    let xMin: number = NaN;
    let xMax: number = NaN;
    let yMin: number = NaN;
    let yMax: number = NaN;
    let found: boolean = false;
    const record = (x: number, y: number): void => {
      found = true;
      if (isNaN(xMin) || x < xMin) {
        xMin = x;
      }
      if (isNaN(xMax) || x > xMax) {
        xMax = x;
      }
      if (isNaN(yMin) || y < yMin) {
        yMin = y;
      }
      if (isNaN(yMax) || y > yMax) {
        yMax = y;
      }
    };
    const lerpCoord = (a: number, b: number, fa: number, fb: number): number => {
      return a + (fa / (fa - fb)) * (b - a);
    };

    for (let r = 0; r < cells; r++) {
      const y0: number = -scale + r * step;
      const y1: number = y0 + step;
      for (let c = 0; c < cells; c++) {
        const index: number = r * size + c;
        const f00: number = grid[index];
        const f10: number = grid[index + 1];
        const f01: number = grid[index + size];
        const f11: number = grid[index + size + 1];
        if (isNaN(f00) || isNaN(f10) || isNaN(f01) || isNaN(f11)) {
          continue;
        }
        const x0: number = -scale + c * step;
        const x1: number = x0 + step;
        // 上边 f00-f10、右边 f10-f11、下边 f01-f11、左边 f00-f01
        if ((f00 < 0) !== (f10 < 0)) {
          record(lerpCoord(x0, x1, f00, f10), y0);
        }
        if ((f10 < 0) !== (f11 < 0)) {
          record(x1, lerpCoord(y0, y1, f10, f11));
        }
        if ((f01 < 0) !== (f11 < 0)) {
          record(lerpCoord(x0, x1, f01, f11), y1);
        }
        if ((f00 < 0) !== (f01 < 0)) {
          record(x0, lerpCoord(y0, y1, f00, f01));
        }
      }
    }
    if (!found) {
      return null;
    }
    return [xMin, xMax, yMin, yMax];
  }

  /**
   * 将竖线常数并入 x 窗口：首个来源以常数为中心取默认宽度，后续来源落在窗外时
   * 外扩到 10% 内缩位置。
   */
  private static applyVerticalLine(x: number, currentMin: number, currentMax: number): number[] {
    if (isNaN(currentMin)) {
      return [x - ViewAutoFit.DEFAULT_HALF_SPAN, x + ViewAutoFit.DEFAULT_HALF_SPAN];
    }
    let lo: number = currentMin;
    let hi: number = currentMax;
    if (x < lo) {
      lo = x - ViewAutoFit.PAD_RATIO * (hi - x);
    } else if (x > hi) {
      hi = x + ViewAutoFit.PAD_RATIO * (x - lo);
    }
    return [lo, hi];
  }

  /** 宽窗口 [-W, W] 内最大连续有限段的世界坐标 [a, b]；无有效采样返回 [] */
  private static largestFiniteRun(engine: FunctionPlotterEngine, tokens: Token[]): number[] {
    let bestStart: number = -1;
    let bestEnd: number = -1;
    let bestLen: number = -1;
    let start: number = -1;
    let prev: number = -2;
    for (let i = 0; i <= ViewAutoFit.WIDE_SAMPLES; i++) {
      const x: number = -ViewAutoFit.WIDE_LIMIT
        + 2 * ViewAutoFit.WIDE_LIMIT * i / ViewAutoFit.WIDE_SAMPLES;
      const y: number = engine.evaluateTokensAt(tokens, x);
      if (ViewAutoFit.usable(y)) {
        if (start < 0 || prev !== i - 1) {
          start = i;
        }
        prev = i;
        if (i - start > bestLen) {
          bestLen = i - start;
          bestStart = start;
          bestEnd = i;
        }
      }
    }
    if (bestStart < 0) {
      return [];
    }
    const a: number = -ViewAutoFit.WIDE_LIMIT
      + 2 * ViewAutoFit.WIDE_LIMIT * bestStart / ViewAutoFit.WIDE_SAMPLES;
    const b: number = -ViewAutoFit.WIDE_LIMIT
      + 2 * ViewAutoFit.WIDE_LIMIT * bestEnd / ViewAutoFit.WIDE_SAMPLES;
    return [a, b];
  }

  /** 采样值可用：有限且未爆炸（模块级 extremaCore 也会调用） */
  static usable(y: number): boolean {
    return isFinite(y) && !isNaN(y) && Math.abs(y) <= ViewAutoFit.SAMPLE_Y_CAP;
  }

  private static unionLo(cur: number, v: number): number {
    return isNaN(cur) ? v : Math.min(cur, v);
  }

  private static unionHi(cur: number, v: number): number {
    return isNaN(cur) ? v : Math.max(cur, v);
  }

  private static sane(xMin: number, xMax: number, yMin: number, yMax: number): boolean {
    return isFinite(xMin) && isFinite(xMax) && isFinite(yMin) && isFinite(yMax)
      && !isNaN(xMin) && !isNaN(xMax) && !isNaN(yMin) && !isNaN(yMax)
      && xMin < xMax && yMin < yMax;
  }
}
