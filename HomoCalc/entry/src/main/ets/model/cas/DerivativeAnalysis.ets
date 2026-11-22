/**
 * 有理函数的一阶/二阶导数分析（M1-2）。
 *
 * f = P/Q：
 *   f'  = N / Q²，N = P'Q − PQ'
 *   f'' = M / Q³，M = N'Q − 2NQ'
 *
 * 用多项式实根给出临界点、拐点、单调区间；奇偶/定义域由 SymbolicAnalysisProvider 负责。
 * 根隔离不完整（次数过高、系数溢出）时返回 null，调用方保留数值结果。
 * 对应计划 docs/cas-port-plan.md M1-2。
 */

import { Rational } from './Rational';
import { Polynomial } from './Polynomial';
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { RationalFunction } from './RationalFunction';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisPoint,
  MonotoneIntervalData,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_CONSTANT,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_UNKNOWN,
} from './Types';

const MAX_MONOTONE_INTERVALS: number = 8;
const POINT_MERGE_TOLERANCE: number = 1e-6;

class MonotoneSegment {
  low: number;
  high: number;
  direction: string;

  constructor(low: number, high: number, direction: string) {
    this.low = low;
    this.high = high;
    this.direction = direction;
  }
}

/** 导数分析结果；null 表示无法可靠完成 */
export class DerivativeAnalysisResult {
  minima: AnalysisPoint[] = [];
  maxima: AnalysisPoint[] = [];
  inflections: AnalysisPoint[] = [];
  monotone: MonotoneIntervalData[] = [];
  /** 仅多项式会给出精确值域；null 表示不覆盖数值结果 */
  range: IntervalSet | null = null;
  monotoneStatus: string = MONOTONE_STATUS_OK;
}

function uniqueSorted(values: number[]): number[] {
  const sorted: number[] = values.slice();
  sorted.sort((left: number, right: number) => left - right);
  const result: number[] = [];
  for (let i = 0; i < sorted.length; i++) {
    if (result.length === 0) {
      result.push(sorted[i]);
      continue;
    }
    const tolerance: number = POINT_MERGE_TOLERANCE * Math.max(1, Math.abs(sorted[i]));
    if (Math.abs(sorted[i] - result[result.length - 1]) > tolerance) {
      result.push(sorted[i]);
    }
  }
  return result;
}

function containsPoint(points: number[], value: number): boolean {
  for (let i = 0; i < points.length; i++) {
    const tolerance: number = POINT_MERGE_TOLERANCE * Math.max(1, Math.abs(value));
    if (Math.abs(points[i] - value) <= tolerance) {
      return true;
    }
  }
  return false;
}

/** 在 x 附近取一个不与其它临界点/极点相交的采样偏移 */
function sampleDelta(x: number, boundaries: number[]): number {
  let nearest: number = Number.POSITIVE_INFINITY;
  for (let i = 0; i < boundaries.length; i++) {
    const distance: number = Math.abs(boundaries[i] - x);
    if (distance > 1e-12 && distance < nearest) {
      nearest = distance;
    }
  }
  const fallback: number = Math.max(1e-3, Math.abs(x) * 0.01);
  const delta: number = isFinite(nearest) ? nearest / 4 : fallback;
  return Math.max(1e-7 * Math.max(1, Math.abs(x)), Math.min(delta, 1));
}

function evaluateFunction(fn: RationalFunction, x: number): number | null {
  const denominator: number = fn.denominator.evaluateNumber(x);
  if (denominator === 0 || !isFinite(denominator)) {
    return null;
  }
  const value: number = fn.numerator.evaluateNumber(x) / denominator;
  return isFinite(value) ? value : null;
}

/** 合并共享非极点边界、方向相同的相邻单调区间（如 x³ 在 0 两侧都递增） */
function mergeMonotone(segments: MonotoneSegment[], domainPoints: number[]): MonotoneSegment[] {
  const merged: MonotoneSegment[] = [];
  for (let i = 0; i < segments.length; i++) {
    const current: MonotoneSegment = segments[i];
    if (merged.length === 0) {
      merged.push(new MonotoneSegment(current.low, current.high, current.direction));
      continue;
    }
    const previous: MonotoneSegment = merged[merged.length - 1];
    const sharedBoundary: boolean = Math.abs(previous.high - current.low) <= POINT_MERGE_TOLERANCE;
    const boundaryIsDomain = containsPoint(domainPoints, current.low);
    if (sharedBoundary && !boundaryIsDomain && previous.direction === current.direction) {
      previous.high = current.high;
    } else {
      merged.push(new MonotoneSegment(current.low, current.high, current.direction));
    }
  }
  return merged;
}

/** 分析有理函数的极值、拐点、单调区间与多项式值域 */
export function analyzeDerivative(fn: RationalFunction): DerivativeAnalysisResult | null {
  const numerator: Polynomial = fn.numerator;
  const denominator: Polynomial = fn.denominator;
  const firstNumerator: Polynomial = numerator.derivative().multiply(denominator)
    .subtract(numerator.multiply(denominator.derivative()));
  const secondNumerator: Polynomial = firstNumerator.derivative().multiply(denominator)
    .subtract(firstNumerator.multiply(denominator.derivative()).scale(new Rational(2n)));

  const domainRoots: RealRootResult = findRealRoots(fn.domainDenominator);
  if (!domainRoots.complete) {
    return null;
  }
  const domainPoints: number[] = domainRoots.roots;
  const criticalRoots: RealRootResult = findRealRoots(firstNumerator);
  if (!criticalRoots.complete) {
    return null;
  }
  const inflectionRoots: RealRootResult = findRealRoots(secondNumerator);
  if (!inflectionRoots.complete) {
    return null;
  }

  const criticalPoints: number[] = [];
  for (let i = 0; i < criticalRoots.roots.length; i++) {
    if (!containsPoint(domainPoints, criticalRoots.roots[i])) {
      criticalPoints.push(criticalRoots.roots[i]);
    }
  }
  const boundaries: number[] = uniqueSorted(domainPoints.concat(criticalPoints));

  const result: DerivativeAnalysisResult = new DerivativeAnalysisResult();
  const derivativeIsZero: boolean = firstNumerator.isZero();

  // 极值：一阶导数变号（奇重根变号，偶重根不变号）
  for (let i = 0; i < criticalPoints.length; i++) {
    const x: number = criticalPoints[i];
    const delta: number = sampleDelta(x, boundaries);
    const left: number = firstNumerator.evaluateNumber(x - delta);
    const right: number = firstNumerator.evaluateNumber(x + delta);
    if (!isFinite(left) || !isFinite(right)) {
      continue;
    }
    const signChange: boolean = (left < 0 && right > 0) || (left > 0 && right < 0);
    if (!signChange) {
      continue;
    }
    const y: number | null = evaluateFunction(fn, x);
    if (y === null) {
      continue;
    }
    if (left < 0 && right > 0) {
      result.minima.push(new AnalysisPoint(x, y));
    } else {
      result.maxima.push(new AnalysisPoint(x, y));
    }
  }

  // 拐点：二阶导数分子变号且不在无定义点
  if (!secondNumerator.isZero()) {
    for (let i = 0; i < inflectionRoots.roots.length; i++) {
      const x: number = inflectionRoots.roots[i];
      if (containsPoint(domainPoints, x)) {
        continue;
      }
      const delta: number = sampleDelta(x, boundaries);
      const left: number = secondNumerator.evaluateNumber(x - delta);
      const right: number = secondNumerator.evaluateNumber(x + delta);
      if (!isFinite(left) || !isFinite(right)) {
        continue;
      }
      if ((left < 0 && right > 0) || (left > 0 && right < 0)) {
        const y: number | null = evaluateFunction(fn, x);
        if (y !== null) {
          result.inflections.push(new AnalysisPoint(x, y));
        }
      }
    }
  }

  // 单调区间：以极值点与无定义点为界；一阶导恒为零时各段为常量
  const segments: MonotoneSegment[] = [];
  const bounds: number[] = [Number.NEGATIVE_INFINITY].concat(boundaries);
  bounds.push(Number.POSITIVE_INFINITY);
  for (let i = 0; i + 1 < bounds.length; i++) {
    const low: number = bounds[i];
    const high: number = bounds[i + 1];
    if (low === high) {
      continue;
    }
    let sample: number;
    if (low === Number.NEGATIVE_INFINITY) {
      sample = high - 1;
    } else if (high === Number.POSITIVE_INFINITY) {
      sample = low + 1;
    } else {
      sample = (low + high) / 2;
    }
    if (containsPoint(domainPoints, sample)) {
      continue;
    }
    let direction: string;
    if (derivativeIsZero) {
      direction = MONOTONE_CONSTANT;
    } else {
      const slope: number = firstNumerator.evaluateNumber(sample);
      if (slope > 0) {
        direction = MONOTONE_INCREASING;
      } else if (slope < 0) {
        direction = MONOTONE_DECREASING;
      } else {
        direction = MONOTONE_CONSTANT;
      }
    }
    segments.push(new MonotoneSegment(low, high, direction));
  }
  const merged: MonotoneSegment[] = mergeMonotone(segments, domainPoints);
  for (let i = 0; i < merged.length && i < MAX_MONOTONE_INTERVALS; i++) {
    result.monotone.push(new MonotoneIntervalData(merged[i].low, merged[i].high, merged[i].direction));
  }
  result.monotoneStatus = result.monotone.length > 0 ? MONOTONE_STATUS_OK : MONOTONE_STATUS_UNKNOWN;

  // 值域：仅对多项式给出精确结论（有理函数的分段值域仍由数值路径保留）
  if (denominator.isConstant()) {
    result.range = polynomialRange(fn.numerator, result.minima, result.maxima);
  }
  return result;
}

/** 多项式值域：奇次为 ℝ；偶次由全局极值与两端趋势决定 */
function polynomialRange(polynomial: Polynomial,
  minima: AnalysisPoint[], maxima: AnalysisPoint[]): IntervalSet | null {
  const degree: number = polynomial.degree();
  if (degree <= 1) {
    if (degree === 0) {
      return IntervalSet.point(polynomial.coefficient(0).toNumber());
    }
    return IntervalSet.all();
  }
  if (degree % 2 === 1) {
    return IntervalSet.all();
  }
  const lead = polynomial.leading();
  if (lead === null) {
    return null;
  }
  if (!lead.isNegative()) {
    if (minima.length === 0) {
      return null;
    }
    let minimum: number = minima[0].y;
    for (let i = 1; i < minima.length; i++) {
      minimum = Math.min(minimum, minima[i].y);
    }
    return new IntervalSet([new Interval(minimum, Number.POSITIVE_INFINITY, true, false)]);
  }
  if (maxima.length === 0) {
    return null;
  }
  let maximum: number = maxima[0].y;
  for (let i = 1; i < maxima.length; i++) {
    maximum = Math.max(maximum, maxima[i].y);
  }
  return new IntervalSet([new Interval(Number.NEGATIVE_INFINITY, maximum, false, true)]);
}
