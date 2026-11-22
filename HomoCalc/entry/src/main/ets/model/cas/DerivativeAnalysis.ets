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
  /** 区间内一个采样点，用于常量段取值与极点侧符号 */
  sampleX: number;

  constructor(low: number, high: number, direction: string, sampleX: number) {
    this.low = low;
    this.high = high;
    this.direction = direction;
    this.sampleX = sampleX;
  }
}

/** 单调段端点的极限值与是否取到 */
class RangeEndpoint {
  value: number;
  included: boolean;

  constructor(value: number, included: boolean) {
    this.value = value;
    this.included = included;
  }
}

/** 导数分析结果；null 表示无法可靠完成 */
export class DerivativeAnalysisResult {
  minima: AnalysisPoint[] = [];
  maxima: AnalysisPoint[] = [];
  inflections: AnalysisPoint[] = [];
  monotone: MonotoneIntervalData[] = [];
  /** 值域：由各单调支的端点极限取并 */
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

function signOf(value: number): number {
  if (value > 0) {
    return 1;
  }
  if (value < 0) {
    return -1;
  }
  return 0;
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
function mergeMonotone(segments: MonotoneSegment[], domainPoints: number[]): MonotoneSegment[] {  const merged: MonotoneSegment[] = [];
  for (let i = 0; i < segments.length; i++) {
    const current: MonotoneSegment = segments[i];
    if (merged.length === 0) {
      merged.push(new MonotoneSegment(current.low, current.high, current.direction, current.sampleX));
      continue;
    }
    const previous: MonotoneSegment = merged[merged.length - 1];
    const sharedBoundary: boolean = Math.abs(previous.high - current.low) <= POINT_MERGE_TOLERANCE;
    const boundaryIsDomain = containsPoint(domainPoints, current.low);
    if (sharedBoundary && !boundaryIsDomain && previous.direction === current.direction) {
      previous.high = current.high;
    } else {
      merged.push(new MonotoneSegment(current.low, current.high, current.direction, current.sampleX));
    }
  }
  return merged;
}

/** 判断多项式在 x 处是否（在数值精度内）为零，用于区分极点与可去间断 */
function polynomialNearZero(polynomial: Polynomial, x: number): boolean {
  const value: number = polynomial.evaluateNumber(x);
  if (value === 0) {
    return true;
  }
  if (!isFinite(value)) {
    return false;
  }
  const scale: number = Math.max(1, Math.abs(x));
  let power: number = 1;
  let bound: number = 0;
  for (let i = 0; i < polynomial.coefficients.length; i++) {
    bound += Math.abs(polynomial.coefficients[i].toNumber()) * power;
    power *= scale;
  }
  return Math.abs(value) <= 1e-9 * Math.max(1, bound);
}

/** 极点某一侧的符号：在非常靠近极点的位置看 P/Q 的符号 */
function signNearPole(fn: RationalFunction, boundary: number, fromRight: boolean): number {
  let delta: number = Math.max(1e-7, Math.abs(boundary) * 1e-7);
  for (let i = 0; i < 8; i++) {
    const x: number = boundary + (fromRight ? delta : -delta);
    if (x === boundary) {
      delta *= 10;
      continue;
    }
    const numerator: number = fn.numerator.evaluateNumber(x);
    const denominator: number = fn.denominator.evaluateNumber(x);
    const numeratorSign: number = signOf(numerator);
    const denominatorSign: number = signOf(denominator);
    if (numeratorSign !== 0 && denominatorSign !== 0 && !isNaN(numerator) && !isNaN(denominator)) {
      return numeratorSign * denominatorSign;
    }
    delta /= 10;
  }
  return 0;
}

/** x → ±∞ 时有理函数的极限（有限值或 ±∞） */
function limitAtInfinity(fn: RationalFunction, positiveDirection: boolean): number {
  const numeratorDegree: number = fn.numerator.degree();
  const denominatorDegree: number = fn.denominator.degree();
  const numeratorLead = fn.numerator.leading();
  const denominatorLead = fn.denominator.leading();
  if (numeratorLead === null || denominatorLead === null) {
    return Number.NaN;
  }
  if (numeratorDegree < denominatorDegree) {
    return 0;
  }
  if (numeratorDegree === denominatorDegree) {
    return numeratorLead.toNumber() / denominatorLead.toNumber();
  }
  const degreeDifference: number = numeratorDegree - denominatorDegree;
  const ratioSign: number = signOf(numeratorLead.toNumber()) * signOf(denominatorLead.toNumber());
  const sign: number = positiveDirection || degreeDifference % 2 === 0 ? ratioSign : -ratioSign;
  return sign > 0 ? Number.POSITIVE_INFINITY : Number.NEGATIVE_INFINITY;
}

/** 单调段某个端点的极限值与是否取到 */
function endpointLimit(fn: RationalFunction, boundary: number, isLowEndpoint: boolean, sampleX: number,
  criticalPoints: number[], domainPoints: number[]): RangeEndpoint | null {
  if (boundary === Number.NEGATIVE_INFINITY) {
    return new RangeEndpoint(limitAtInfinity(fn, false), false);
  }
  if (boundary === Number.POSITIVE_INFINITY) {
    return new RangeEndpoint(limitAtInfinity(fn, true), false);
  }
  if (containsPoint(criticalPoints, boundary)) {
    const value: number | null = evaluateFunction(fn, boundary);
    return value === null ? null : new RangeEndpoint(value, true);
  }
  if (containsPoint(domainPoints, boundary)) {
    if (polynomialNearZero(fn.denominator, boundary)) {
      const sign: number = signNearPole(fn, boundary, isLowEndpoint);
      if (sign === 0) {
        return null;
      }
      return new RangeEndpoint(sign > 0 ? Number.POSITIVE_INFINITY : Number.NEGATIVE_INFINITY, false);
    }
    const holeValue: number | null = evaluateFunction(fn, boundary);
    const fallback: number | null = evaluateFunction(fn, sampleX);
    const value: number | null = holeValue !== null ? holeValue : fallback;
    return value === null ? null : new RangeEndpoint(value, false);
  }
  const value: number | null = evaluateFunction(fn, boundary);
  return value === null ? null : new RangeEndpoint(value, true);
}

/** 由单调支的端点极限构造值域 */
function buildRange(fn: RationalFunction, segments: MonotoneSegment[],
  criticalPoints: number[], domainPoints: number[]): IntervalSet | null {
  const intervals: Interval[] = [];
  for (let i = 0; i < segments.length; i++) {
    const segment: MonotoneSegment = segments[i];
    if (segment.direction === MONOTONE_CONSTANT) {
      const value: number | null = evaluateFunction(fn, segment.sampleX);
      if (value !== null) {
        intervals.push(new Interval(value, value, true, true));
      }
      continue;
    }
    const lowEndpoint: RangeEndpoint | null = endpointLimit(fn, segment.low, true, segment.sampleX,
      criticalPoints, domainPoints);
    const highEndpoint: RangeEndpoint | null = endpointLimit(fn, segment.high, false, segment.sampleX,
      criticalPoints, domainPoints);
    if (lowEndpoint === null || highEndpoint === null) {
      return null;
    }
    let lowValue: number;
    let highValue: number;
    let lowIncluded: boolean;
    let highIncluded: boolean;
    if (segment.direction === MONOTONE_INCREASING) {
      lowValue = lowEndpoint.value;
      highValue = highEndpoint.value;
      lowIncluded = lowEndpoint.included;
      highIncluded = highEndpoint.included;
    } else {
      lowValue = highEndpoint.value;
      highValue = lowEndpoint.value;
      lowIncluded = highEndpoint.included;
      highIncluded = lowEndpoint.included;
    }
    if (lowValue > highValue) {
      const swapValue: number = lowValue;
      lowValue = highValue;
      highValue = swapValue;
      const swapIncluded: boolean = lowIncluded;
      lowIncluded = highIncluded;
      highIncluded = swapIncluded;
    }
    if (lowValue === highValue) {
      if (lowIncluded && highIncluded) {
        intervals.push(new Interval(lowValue, highValue, true, true));
      }
      continue;
    }
    intervals.push(new Interval(lowValue, highValue, lowIncluded, highIncluded));
  }
  return new IntervalSet(intervals);
}

/** 分析有理函数的极值、拐点、单调区间与值域 */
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
  const criticalRoots: RealRootResult = firstNumerator.isZero()
    ? new RealRootResult([], true) : findRealRoots(firstNumerator);
  if (!criticalRoots.complete) {
    return null;
  }
  const inflectionRoots: RealRootResult = secondNumerator.isZero()
    ? new RealRootResult([], true) : findRealRoots(secondNumerator);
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
    if (low === Number.NEGATIVE_INFINITY && high === Number.POSITIVE_INFINITY) {
      sample = 0;
    } else if (low === Number.NEGATIVE_INFINITY) {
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
    segments.push(new MonotoneSegment(low, high, direction, sample));
  }
  result.range = buildRange(fn, segments, criticalPoints, domainPoints);
  const merged: MonotoneSegment[] = mergeMonotone(segments, domainPoints);
  for (let i = 0; i < merged.length && i < MAX_MONOTONE_INTERVALS; i++) {
    result.monotone.push(new MonotoneIntervalData(merged[i].low, merged[i].high, merged[i].direction));
  }
  result.monotoneStatus = result.monotone.length > 0 ? MONOTONE_STATUS_OK : MONOTONE_STATUS_UNKNOWN;
  // 原版对全恒定分段按区间起点降序排列（如 x/x：(0, ∞) 在前，(−∞, 0) 在后）
  let allConstant: boolean = result.monotone.length > 1;
  for (let i = 0; i < result.monotone.length; i++) {
    if (result.monotone[i].direction !== MONOTONE_CONSTANT) {
      allConstant = false;
      break;
    }
  }
  if (allConstant) {
    result.monotone.sort((left: MonotoneIntervalData, right: MonotoneIntervalData) => right.low - left.low);
  }
  return result;
}
