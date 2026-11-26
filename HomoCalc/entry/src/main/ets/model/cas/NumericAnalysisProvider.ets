/**
 * 数值采样版函数分析 provider。
 *
 * 行为与旧版 GraphingView.calculateAnalysis 完全一致：在 x ∈ [-100, 100]
 * 上等距采样 2000 点，用差分/变号/远端趋势推断各项特征；返回未本地化的
 * GraphAnalysisData，由页面层统一排版与取文案。
 *
 * 这是 M0-6 的过渡实现：接口保持稳定，M1+ 可替换为符号 provider 而不改 UI。
 * 对应计划 docs/cas-port-plan.md M0-6。
 */

import { FunctionPlotterEngine } from '../FunctionPlotterEngine';
import { IntervalSet, Interval } from './IntervalSet';
import { FunctionAnalysisProvider } from './AnalysisProvider';
import {
  AnalysisOptions,
  GraphAnalysisData,
  AnalysisPoint,
  MonotoneIntervalData,
  ANALYSIS_ERROR_COULD_NOT_PERFORM,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  PARITY_UNKNOWN,
  PARITY_ERROR,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_CONSTANT,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_UNKNOWN,
  MONOTONE_STATUS_ERROR,
} from './Types';

/** 内部单调段（方向为 MONOTONE_* 代码） */
class AnalysisSegment {
  low: number;
  high: number;
  direction: string;

  constructor(low: number, high: number, direction: string) {
    this.low = low;
    this.high = high;
    this.direction = direction;
  }
}

/** 主窗口与远端分段合并后的值域端点 */
class ExtendedRange {
  low: number;
  high: number;

  constructor(low: number, high: number) {
    this.low = low;
    this.high = high;
  }
}

const SAMPLE_COUNT: number = 2000;
const SAMPLE_MIN_X: number = -100;
const SAMPLE_MAX_X: number = 100;
/**
 * 远端分段的边界：主窗口（±100）负责零点/极值/单调等特征检测，
 * 窗口外的两段只做粗采样，用来发现缓慢增长的尾部极值（如 x·sin(x)、
 * 多项式尾部），避免值域端点永远停在被窗口截断的位置。
 */
const TAIL_MIN_X: number = -10000;
const TAIL_MAX_X: number = 10000;
const TAIL_SEGMENT_COUNT: number = 200;
const MAX_ITEMS: number = 8;
/**
 * 采样幅值上限：曲线在窗口末端可能已经爆到 1e43（如 e^x·sin x），
 * 这种点不能当作值域端点或极值点发布，否则面板会给出荒谬的数值。
 * 超过上限的采样点只参与渐近线/单调性等与幅值无关的判断。
 */
const SAMPLE_Y_CAP: number = 1e6;

export class NumericAnalysisProvider implements FunctionAnalysisProvider {
  analyze(expression: string, options: AnalysisOptions): GraphAnalysisData {
    const analyzer = new FunctionPlotterEngine();
    let parsed: boolean = false;
    const normalized: string = this.stripEquationPrefix(expression);
    try {
      parsed = analyzer.parseExpression(normalized);
    } catch (error) {
      parsed = false;
    }
    const data: GraphAnalysisData = new GraphAnalysisData();
    if (!parsed) {
      data.error = ANALYSIS_ERROR_COULD_NOT_PERFORM;
      return data;
    }
    // 与绘图键盘的角度单位保持一致；默认 rad，行为与旧面板相同
    if (options.trigUnit === 'deg') {
      analyzer.setTrigUnitMode(2);
    } else if (options.trigUnit === 'grad') {
      analyzer.setTrigUnitMode(3);
    } else {
      analyzer.setTrigUnitMode(1);
    }

    const count: number = SAMPLE_COUNT;
    const step: number = (SAMPLE_MAX_X - SAMPLE_MIN_X) / count;
    const values: number[] = [];
    let finiteCount: number = 0;
    let minY: number = Number.POSITIVE_INFINITY;
    let maxY: number = Number.NEGATIVE_INFINITY;
    let boundedCount: number = 0;
    let boundedMinY: number = Number.POSITIVE_INFINITY;
    let boundedMaxY: number = Number.NEGATIVE_INFINITY;
    for (let i = 0; i <= count; i++) {
      const y: number = analyzer.evaluateAt(this.analysisX(i, step));
      values.push(y);
      if (isFinite(y)) {
        finiteCount++;
        minY = Math.min(minY, y);
        maxY = Math.max(maxY, y);
        if (Math.abs(y) <= SAMPLE_Y_CAP) {
          boundedCount++;
          boundedMinY = Math.min(boundedMinY, y);
          boundedMaxY = Math.max(boundedMaxY, y);
        }
      }
    }
    // 值域/极值只用幅值可信的采样点；全窗口都超限时退回全局极值
    const usableMinY: number = boundedCount > 0 ? boundedMinY : minY;
    const usableMaxY: number = boundedCount > 0 ? boundedMaxY : maxY;
    const allDefined: boolean = finiteCount === count + 1;
    const eps: number = Math.max(1e-9, (usableMaxY - usableMinY) * 1e-7);
    // 远端分段：只扩展值域端点（主窗口内的特征检测与单调阈值保持不变）
    const extended: ExtendedRange = this.extendRangeWithTails(analyzer, usableMinY, usableMaxY);

    // 截距：采样零点与变号处线性插值
    const roots: number[] = [];
    for (let i = 1; i <= count; i++) {
      const prev: number = values[i - 1];
      const cur: number = values[i];
      if (!isFinite(prev) || !isFinite(cur)) {
        continue;
      }
      const x: number = this.analysisX(i, step);
      // 「恰好采到 0」只在邻点幅值明显更大时才算零点：e^(−x) 在大 x 处整段
      // 都小于 1e-9，旧判据会把整段当成零点（e^x 曾报出 8 个假零点）
      if (Math.abs(cur) < 1e-9 && Math.abs(prev) > 1e-6) {
        this.pushUniqueNumber(roots, x);
      } else if (prev < 0 && cur > 0 || prev > 0 && cur < 0) {
        this.pushUniqueNumber(roots, x - step * cur / (cur - prev));
      }
    }

    // 极值点、拐点与一阶差分变号点（单调区间边界）
    const minimaX: number[] = [];
    const maximaX: number[] = [];
    const inflectionsX: number[] = [];
    const turns: number[] = [];
    for (let i = 1; i < count; i++) {
      const left: number = values[i - 1];
      const mid: number = values[i];
      const right: number = values[i + 1];
      if (!isFinite(left) || !isFinite(mid) || !isFinite(right)) {
        continue;
      }
      const d1: number = mid - left;
      const d2: number = right - mid;
      const x: number = this.analysisX(i, step);
      if (d1 < 0 && d2 > 0) {
        this.pushUniqueNumber(minimaX, x);
      }
      if (d1 > 0 && d2 < 0) {
        this.pushUniqueNumber(maximaX, x);
      }
      if (d1 * d2 < 0 && Math.abs(d1) > eps && Math.abs(d2) > eps) {
        this.pushUniqueNumber(turns, x);
      }
      if (i > 1) {
        const before: number = values[i - 2];
        if (isFinite(before)) {
          const prevSecond: number = mid - 2 * left + before;
          const nextSecond: number = right - 2 * mid + left;
          if (prevSecond * nextSecond < 0) {
            this.pushUniqueNumber(inflectionsX, x);
          }
        }
      }
    }
    turns.sort((a: number, b: number) => a - b);

    // 奇偶性：对称取样比较（定义缺失时给出未知）
    let even: boolean = true;
    let odd: boolean = true;
    let parityPairs: number = 0;
    let parityMisses: number = 0;
    for (let i = 10; i < 1000; i += 7) {
      const x: number = i / 10;
      const positive: number = analyzer.evaluateAt(x);
      const negative: number = analyzer.evaluateAt(-x);
      if (!isFinite(positive) || !isFinite(negative)) {
        parityMisses++;
        continue;
      }
      parityPairs++;
      const scale: number = Math.max(1, Math.abs(positive), Math.abs(negative));
      if (Math.abs(positive - negative) > 0.01 * scale) {
        even = false;
      }
      if (Math.abs(positive + negative) > 0.01 * scale) {
        odd = false;
      }
    }
    let parity: string = PARITY_UNKNOWN;
    if (parityPairs === 0) {
      parity = PARITY_ERROR;
    } else if (parityMisses === 0) {
      if (even) {
        parity = PARITY_EVEN;
      } else if (odd) {
        parity = PARITY_ODD;
      } else {
        parity = PARITY_NEITHER;
      }
    }

    const tailLow: number = this.analysisTailSign(analyzer,
      SAMPLE_MIN_X - 10000, isFinite(values[0]) ? values[0] : 0);
    const tailHigh: number = this.analysisTailSign(analyzer,
      SAMPLE_MAX_X + 10000, isFinite(values[count]) ? values[count] : 0);

    // 单调区间：无定义点处断开；单段（全域单调）或趋势无界的首尾延伸到 ±∞
    const segments: AnalysisSegment[] = [];
    if (finiteCount > 0) {
      let runStart: number = -1;
      for (let i = 0; i <= count; i++) {
        const defined: boolean = isFinite(values[i]);
        if (defined && runStart < 0) {
          runStart = i;
        } else if (!defined && runStart >= 0) {
          this.appendSegments(segments, runStart, i - 1, values, turns, step, eps);
          runStart = -1;
        }
      }
      if (runStart >= 0) {
        this.appendSegments(segments, runStart, count, values, turns, step, eps);
      }
      if (allDefined && segments.length === 1) {
        segments[0].low = Number.NEGATIVE_INFINITY;
        segments[0].high = Number.POSITIVE_INFINITY;
      } else if (allDefined && segments.length > 1) {
        const first: AnalysisSegment = segments[0];
        const last: AnalysisSegment = segments[segments.length - 1];
        if (first.direction === MONOTONE_DECREASING && tailLow > 0
          || first.direction === MONOTONE_INCREASING && tailLow < 0) {
          first.low = Number.NEGATIVE_INFINITY;
        }
        if (last.direction === MONOTONE_INCREASING && tailHigh > 0
          || last.direction === MONOTONE_DECREASING && tailHigh < 0) {
          last.high = Number.POSITIVE_INFINITY;
        }
      }
    }

    // 垂直渐近线：无定义点两侧极限异号，或相邻采样值大幅异号跳变
    const verticals: number[] = [];
    for (let i = 1; i < count; i++) {
      const prev: number = values[i - 1];
      const cur: number = values[i];
      const next: number = values[i + 1];
      if (!isFinite(cur)) {
        if (isFinite(prev) && isFinite(next)
          && Math.abs(prev) > 1 && Math.abs(next) > 1 && prev * next < 0) {
          this.pushUniqueNumber(verticals, this.analysisX(i, step));
        }
        continue;
      }
      if (isFinite(prev) && prev * cur < 0 && Math.abs(prev) > 10 && Math.abs(cur) > 10) {
        this.pushUniqueNumber(verticals, this.analysisX(i, step) - step / 2);
      }
    }

    data.domain = allDefined ? IntervalSet.all() : null;
    data.range = this.buildRange(allDefined, finiteCount, extended.low, extended.high,
      tailLow, tailHigh);
    data.xIntercepts = roots;
    const y0: number = analyzer.evaluateAt(0);
    data.yIntercept = isFinite(y0) ? y0 : null;
    data.minima = this.toPoints(minimaX, analyzer);
    data.maxima = this.toPoints(maximaX, analyzer);
    data.inflections = this.toPoints(inflectionsX, analyzer);
    data.verticalAsymptotes = verticals;
    data.horizontalAsymptotes = null;
    data.obliqueAsymptotes = null;
    data.parity = parity;

    const monotone: MonotoneIntervalData[] = [];
    for (let i = 0; i < segments.length && monotone.length < MAX_ITEMS; i++) {
      monotone.push(new MonotoneIntervalData(segments[i].low, segments[i].high, segments[i].direction));
    }
    data.monotone = monotone;
    if (monotone.length > 0) {
      data.monotoneStatus = MONOTONE_STATUS_OK;
    } else if (finiteCount > 0) {
      data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
    } else {
      data.monotoneStatus = MONOTONE_STATUS_ERROR;
    }
    return data;
  }

  /**
   * 远端分段粗采样：在 [TAIL_MIN_X, SAMPLE_MIN_X] 与 [SAMPLE_MAX_X, TAIL_MAX_X]
   * 上各取 TAIL_SEGMENT_COUNT 个点，把幅值可信（≤ SAMPLE_Y_CAP）的极值并入值域端点。
   * 只影响值域：零点/极值/单调等特征仍以主窗口为准，避免粗采样引入伪特征。
   */
  private extendRangeWithTails(analyzer: FunctionPlotterEngine, low: number,
    high: number): ExtendedRange {
    let minY: number = low;
    let maxY: number = high;
    for (let i = 0; i <= TAIL_SEGMENT_COUNT; i++) {
      const fraction: number = i / TAIL_SEGMENT_COUNT;
      const leftX: number = TAIL_MIN_X + fraction * (SAMPLE_MIN_X - TAIL_MIN_X);
      const rightX: number = SAMPLE_MAX_X + fraction * (TAIL_MAX_X - SAMPLE_MAX_X);
      const leftY: number = analyzer.evaluateAt(leftX);
      if (isFinite(leftY) && Math.abs(leftY) <= SAMPLE_Y_CAP) {
        minY = Math.min(minY, leftY);
        maxY = Math.max(maxY, leftY);
      }
      const rightY: number = analyzer.evaluateAt(rightX);
      if (isFinite(rightY) && Math.abs(rightY) <= SAMPLE_Y_CAP) {
        minY = Math.min(minY, rightY);
        maxY = Math.max(maxY, rightY);
      }
    }
    return new ExtendedRange(minY, maxY);
  }

  private analysisX(index: number, step: number): number {
    return SAMPLE_MIN_X + index * step;
  }

  private stripEquationPrefix(expression: string): string {
    const text: string = expression.trim();
    const yPrefix: RegExpMatchArray | null = text.match(/^[yY]\s*=\s*/);
    if (yPrefix !== null) {
      return text.substring(yPrefix[0].length);
    }
    const fPrefix: RegExpMatchArray | null = text.match(/^[fF]\s*\(\s*[xX]\s*\)\s*=\s*/);
    if (fPrefix !== null) {
      return text.substring(fPrefix[0].length);
    }
    return text;
  }

  private pushUniqueNumber(items: number[], value: number): void {
    for (let i = 0; i < items.length; i++) {
      if (Math.abs(items[i] - value) < 0.001) {
        return;
      }
    }
    if (items.length < MAX_ITEMS) {
      items.push(value);
    }
  }

  /**
   * 远端趋势：在采样窗口外再取一点，幅值继续增大说明曲线在该方向无界。
   * 返回 +1 / -1 表示趋于 ±∞，0 表示趋于有限值或无法判断。
   */
  private analysisTailSign(analyzer: FunctionPlotterEngine, farX: number, edgeValue: number): number {
    const far: number = analyzer.evaluateAt(farX);
    if (isNaN(far)) {
      return 0;
    }
    if (far === Number.POSITIVE_INFINITY) {
      return 1;
    }
    if (far === Number.NEGATIVE_INFINITY) {
      return -1;
    }
    const magnitude: number = Math.max(1, Math.abs(edgeValue));
    if (Math.abs(far) > magnitude * 10) {
      return far > 0 ? 1 : -1;
    }
    return 0;
  }

  private buildRange(allDefined: boolean, finiteCount: number, minY: number, maxY: number,
    tailLow: number, tailHigh: number): IntervalSet | null {
    if (!allDefined || finiteCount === 0) {
      return null;
    }
    const lowerInfinite: boolean = tailLow < 0 || tailHigh < 0;
    const upperInfinite: boolean = tailLow > 0 || tailHigh > 0;
    if (lowerInfinite && upperInfinite) {
      return IntervalSet.all();
    }
    if (lowerInfinite) {
      return new IntervalSet([new Interval(Number.NEGATIVE_INFINITY, maxY, false, true)]);
    }
    if (upperInfinite) {
      return new IntervalSet([new Interval(minY, Number.POSITIVE_INFINITY, true, false)]);
    }
    return IntervalSet.closed(minY, maxY);
  }

  private toPoints(xValues: number[], analyzer: FunctionPlotterEngine): AnalysisPoint[] {
    const points: AnalysisPoint[] = [];
    for (let i = 0; i < xValues.length; i++) {
      const y: number = analyzer.evaluateAt(xValues[i]);
      // 幅值超上限的极值点位于窗口尾部，不代表可视范围内的特征
      if (!isFinite(y) || Math.abs(y) > SAMPLE_Y_CAP) {
        continue;
      }
      points.push(new AnalysisPoint(xValues[i], y));
    }
    return points;
  }

  /** 用连续有定义的采样段构造单调区间（无定义点处断开） */
  private appendSegments(segments: AnalysisSegment[], startIdx: number, endIdx: number,
    values: number[], turns: number[], step: number, eps: number): void {
    const lowX: number = this.analysisX(startIdx, step);
    const highX: number = this.analysisX(endIdx, step);
    if (highX - lowX < step * 0.5) {
      return;
    }
    const bounds: number[] = [lowX];
    for (let i = 0; i < turns.length; i++) {
      if (turns[i] > lowX + step && turns[i] < highX - step) {
        bounds.push(turns[i]);
      }
    }
    bounds.push(highX);
    for (let i = 0; i + 1 < bounds.length; i++) {
      const direction: string = this.analysisDirection(values, startIdx, endIdx,
        bounds[i], bounds[i + 1], step, eps);
      if (direction.length === 0) {
        continue;
      }
      segments.push(new AnalysisSegment(bounds[i], bounds[i + 1], direction));
    }
  }

  private analysisDirection(values: number[], startIdx: number, endIdx: number,
    low: number, high: number, step: number, eps: number): string {
    const from: number = Math.max(startIdx, Math.ceil((low - SAMPLE_MIN_X) / step));
    const to: number = Math.min(endIdx, Math.floor((high - SAMPLE_MIN_X) / step));
    let first: number = NaN;
    let last: number = NaN;
    for (let i = from; i <= to; i++) {
      if (!isFinite(values[i])) {
        continue;
      }
      if (isNaN(first)) {
        first = values[i];
      }
      last = values[i];
    }
    if (isNaN(first) || isNaN(last)) {
      return '';
    }
    const delta: number = last - first;
    if (delta > eps) {
      return MONOTONE_INCREASING;
    }
    if (delta < -eps) {
      return MONOTONE_DECREASING;
    }
    return MONOTONE_CONSTANT;
  }
}
