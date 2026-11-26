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
import { limitOfRationalAtInfinity, LimitValue, LIMIT_FINITE, LIMIT_POSITIVE_INFINITY, LIMIT_NEGATIVE_INFINITY } from './Limit';
import { formatApproximate } from './Format';
import { exactPointTexts, ExactRootText, exactRootTexts } from './ExactPointText';
import {
  AnalysisGridRow,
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
  /** 极值/拐点的精确坐标文本；空数组表示保留数值排版 */
  minimaText: string[] = [];
  maximaText: string[] = [];
  inflectionsText: string[] = [];
  /** 单调区间的精确端点文本；空数组表示保留数值排版 */
  monotoneText: AnalysisGridRow[] = [];
  monotone: MonotoneIntervalData[] = [];
  /** 值域：由各单调支的端点极限取并 */
  range: IntervalSet | null = null;
  /** 值域的精确文本（端点含二次根式时非空；否则空串，由页面按数值排版） */
  rangeText: string = '';
  monotoneStatus: string = MONOTONE_STATUS_OK;
}

/** 临界点处值域的精确表达：数值 + 排版文本 */
class ExactEndpoint {
  readonly value: number;
  readonly text: string;

  constructor(value: number, text: string) {
    this.value = value;
    this.text = text;
  }
}

/** α + β√D 形式的代数数（有理函数在二次临界点处的取值） */
class QuadraticValue {
  readonly rational: Rational;
  readonly radical: Rational;

  constructor(rational: Rational, radical: Rational) {
    this.rational = rational;
    this.radical = radical;
  }
}

/** (α + β√D)·(u + w√D)，其中 D 为判别式 */
function quadraticMultiply(value: QuadraticValue, u: Rational, w: Rational,
  discriminant: Rational): QuadraticValue {
  return new QuadraticValue(
    value.rational.multiply(u).add(value.radical.multiply(w).multiply(discriminant)),
    value.rational.multiply(w).add(value.radical.multiply(u)));
}

/** 多项式在 u + w√D 处的值（Horner） */
function polynomialAtQuadratic(polynomial: Polynomial, u: Rational, w: Rational,
  discriminant: Rational): QuadraticValue {
  let value: QuadraticValue = new QuadraticValue(Rational.zero(), Rational.zero());
  for (let index = polynomial.degree(); index >= 0; index--) {
    value = quadraticMultiply(value, u, w, discriminant);
    value = new QuadraticValue(value.rational.add(polynomial.coefficient(index)),
      value.radical);
  }
  return value;
}

/** (α₁ + β₁√D)/(α₂ + β₂√D)：分母有理化 */
function divideQuadratic(numerator: QuadraticValue, denominator: QuadraticValue,
  discriminant: Rational): QuadraticValue | null {
  const norm: Rational = denominator.rational.multiply(denominator.rational)
    .subtract(denominator.radical.multiply(denominator.radical).multiply(discriminant));
  if (norm.isZero()) {
    return null;
  }
  const rational: Rational = numerator.rational.multiply(denominator.rational)
    .subtract(numerator.radical.multiply(denominator.radical).multiply(discriminant))
    .divide(norm);
  const radical: Rational = numerator.radical.multiply(denominator.rational)
    .subtract(numerator.rational.multiply(denominator.radical)).divide(norm);
  return new QuadraticValue(rational, radical);
}

function gcdNumber(left: number, right: number): number {
  let a: number = Math.abs(left);
  let b: number = Math.abs(right);
  while (b !== 0) {
    const remainder: number = a % b;
    a = b;
    b = remainder;
  }
  return a === 0 ? 1 : a;
}

/** 平方因子分解：value = square² · residual（value ≤ 1e9） */
function squareSplitNumber(value: number): SquareSplitNumber {
  let square: number = 1;
  let residual: number = value;
  for (let factor = 2; factor * factor <= residual; factor++) {
    while (residual % (factor * factor) === 0) {
      residual /= factor * factor;
      square *= factor;
    }
  }
  return new SquareSplitNumber(square, residual);
}

class SquareSplitNumber {
  readonly square: number;
  readonly residual: number;

  constructor(square: number, residual: number) {
    this.square = square;
    this.residual = residual;
  }
}

/** 两个无平方因子数的乘积再做平方因子分解（试除各自到 √value） */
function mergeSquareSplit(left: number, right: number): SquareSplitNumber {
  const primes: number[] = [];
  const exponents: number[] = [];
  appendPrimeExponents(left, primes, exponents);
  appendPrimeExponents(right, primes, exponents);
  let square: number = 1;
  let residual: number = 1;
  for (let i = 0; i < primes.length; i++) {
    const half: number = Math.floor(exponents[i] / 2);
    for (let j = 0; j < half; j++) {
      square *= primes[i];
    }
    if (exponents[i] % 2 === 1) {
      residual *= primes[i];
    }
  }
  return new SquareSplitNumber(square, residual);
}

function appendPrimeExponents(value: number, primes: number[], exponents: number[]): void {
  let remaining: number = value;
  for (let factor = 2; factor * factor <= remaining; factor++) {
    if (remaining % factor !== 0) {
      continue;
    }
    let count: number = 0;
    while (remaining % factor === 0) {
      remaining /= factor;
      count++;
    }
    const index: number = primes.indexOf(factor);
    if (index < 0) {
      primes.push(factor);
      exponents.push(count);
    } else {
      exponents[index] += count;
    }
  }
  if (remaining > 1) {
    const index: number = primes.indexOf(remaining);
    if (index < 0) {
      primes.push(remaining);
      exponents.push(1);
    } else {
      exponents[index] += 1;
    }
  }
}

/** 系数·√r 的文本（系数为正）；r = 1 时退化为有理数文本 */
function radicalTermText(coefficient: Rational, radicand: number): string {
  const numerator: number = Number(coefficient.numerator);
  const denominator: number = Number(coefficient.denominator);
  if (!isFinite(numerator) || !isFinite(denominator)
    || numerator > 1e12 || denominator > 1e12) {
    return '';
  }
  if (radicand === 1) {
    return formatApproximate(numerator / denominator);
  }
  const head: string = (numerator === 1 ? '' : numerator.toString())
    + '√' + radicand.toString();
  return denominator === 1 ? head : head + '/' + denominator.toString();
}

/** α + β√D 的精确文本；无法化简时返回 null（调用方使用数值排版） */
function formatQuadraticValue(value: QuadraticValue,
  discriminant: Rational): string | null {
  if (discriminant.isNegative() || discriminant.isZero()) {
    return null;
  }
  const numerator: number = Number(discriminant.numerator);
  const denominator: number = Number(discriminant.denominator);
  if (!isFinite(numerator) || !isFinite(denominator)
    || numerator <= 0 || denominator <= 0
    || numerator > 1e9 || denominator > 1e9) {
    return null;
  }
  const numeratorSplit: SquareSplitNumber = squareSplitNumber(numerator);
  const denominatorSplit: SquareSplitNumber = squareSplitNumber(denominator);
  // √(p/q) = (sp·√rp)/(sq·√rq) = sp/(sq·rq) · √(rp·rq) = sp·st/(sq·rq) · √rt
  const residualSplit: SquareSplitNumber =
    mergeSquareSplit(numeratorSplit.residual, denominatorSplit.residual);
  const coefficient: Rational = value.radical
    .multiply(new Rational(BigInt(numeratorSplit.square * residualSplit.square)))
    .divide(new Rational(BigInt(denominatorSplit.square * denominatorSplit.residual)));
  const radicand: number = residualSplit.residual;
  if (coefficient.isZero()) {
    return formatApproximate(value.rational.toNumber());
  }
  const radicalText: string = radicalTermText(coefficient.abs(), radicand);
  if (radicalText.length === 0) {
    return null;
  }
  if (value.rational.isZero()) {
    return (coefficient.isNegative() ? '-' : '') + radicalText;
  }
  const rationalText: string = formatApproximate(value.rational.toNumber());
  return rationalText + (coefficient.isNegative() ? ' - ' : ' + ') + radicalText;
}

/**
 * 一阶导数分子为二次多项式时，临界点 x = u ± v√D 处的精确值。
 * 只有含根式的端点会被 buildExactRangeText 使用。
 */
function quadraticExactEndpoints(fn: RationalFunction, firstNumerator: Polynomial,
  criticalPoints: number[]): ExactEndpoint[] {
  if (firstNumerator.degree() !== 2) {
    return [];
  }
  const quadratic: Rational = firstNumerator.coefficient(2);
  if (quadratic.isZero()) {
    return [];
  }
  const linear: Rational = firstNumerator.coefficient(1);
  const constant: Rational = firstNumerator.coefficient(0);
  const discriminant: Rational = linear.multiply(linear)
    .subtract(new Rational(4n).multiply(quadratic).multiply(constant));
  if (discriminant.isNegative() || discriminant.isZero()) {
    return [];
  }
  const twoA: Rational = new Rational(2n).multiply(quadratic);
  const u: Rational = linear.negate().divide(twoA);
  const v: Rational = Rational.one().divide(twoA);
  const uValue: number = u.toNumber();
  const vValue: number = v.toNumber();
  const rootValue: number = Math.sqrt(discriminant.toNumber());
  const plusRoot: number = uValue + vValue * rootValue;
  const minusRoot: number = uValue - vValue * rootValue;

  const endpoints: ExactEndpoint[] = [];
  for (let i = 0; i < criticalPoints.length; i++) {
    const x: number = criticalPoints[i];
    const w: Rational = Math.abs(x - plusRoot) <= Math.abs(x - minusRoot) ? v : v.negate();
    const numeratorValue: QuadraticValue = polynomialAtQuadratic(fn.numerator,
      u, w, discriminant);
    const denominatorValue: QuadraticValue = polynomialAtQuadratic(fn.denominator,
      u, w, discriminant);
    const result: QuadraticValue | null = divideQuadratic(numeratorValue, denominatorValue,
      discriminant);
    if (result === null) {
      continue;
    }
    const text: string | null = formatQuadraticValue(result, discriminant);
    if (text === null) {
      continue;
    }
    const numeric: number | null = evaluateFunction(fn, x);
    if (numeric === null) {
      continue;
    }
    endpoints.push(new ExactEndpoint(numeric, text));
  }
  return endpoints;
}

/** 区间端点 → 精确文本（匹配不到时用 6 位有效数字） */
function endpointTextOf(value: number, endpoints: ExactEndpoint[]): string {
  const scale: number = Math.max(1, Math.abs(value));
  for (let i = 0; i < endpoints.length; i++) {
    if (Math.abs(endpoints[i].value - value) <= 1e-6 * scale) {
      return endpoints[i].text;
    }
  }
  return formatApproximate(value);
}

/**
 * 值域的精确文本：端点含根式时按页面版式拼出（半直线用不等式）；
 * 没有任何根式端点时返回空串，让页面继续使用数值排版。
 */
function buildExactRangeText(range: IntervalSet | null,
  endpoints: ExactEndpoint[]): string {
  if (range === null || endpoints.length === 0) {
    return '';
  }
  const intervals: Interval[] = range.getIntervals();
  const parts: string[] = [];
  let usedRadical: boolean = false;
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const lowText: string = iv.low === Number.NEGATIVE_INFINITY ? '−∞'
      : endpointTextOf(iv.low, endpoints);
    const highText: string = iv.high === Number.POSITIVE_INFINITY ? '∞'
      : endpointTextOf(iv.high, endpoints);
    if (lowText.indexOf('√') >= 0 || highText.indexOf('√') >= 0) {
      usedRadical = true;
    }
    if (iv.isPoint()) {
      parts.push('{' + lowText + '}');
      continue;
    }
    parts.push((iv.lowClosed ? '[' : '(') + lowText + ', ' + highText
      + (iv.highClosed ? ']' : ')'));
  }
  if (!usedRadical) {
    return '';
  }
  if (intervals.length === 1 && !intervals[0].isPoint()) {
    const single: Interval = intervals[0];
    if (single.low === Number.NEGATIVE_INFINITY) {
      const highText: string = endpointTextOf(single.high, endpoints);
      return 'y ' + (single.highClosed ? '≤' : '<') + ' ' + highText;
    }
    if (single.high === Number.POSITIVE_INFINITY) {
      const lowText: string = endpointTextOf(single.low, endpoints);
      return 'y ' + (single.lowClosed ? '≥' : '>') + ' ' + lowText;
    }
  }
  return 'y ∈ ' + parts.join(' ∪ ');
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
  const value: LimitValue = limitOfRationalAtInfinity(fn, positiveDirection);
  if (value.kind === LIMIT_FINITE) {
    return value.value;
  }
  if (value.kind === LIMIT_POSITIVE_INFINITY) {
    return Number.POSITIVE_INFINITY;
  }
  if (value.kind === LIMIT_NEGATIVE_INFINITY) {
    return Number.NEGATIVE_INFINITY;
  }
  return Number.NaN;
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

/** 单调区间端点的精确文本：临界点或极点的根式形式，无穷写 ±∞ */
function findBoundaryText(value: number, criticalTexts: ExactRootText[],
  poleTexts: ExactRootText[]): string | null {
  if (value === Number.NEGATIVE_INFINITY) {
    return '−∞';
  }
  if (value === Number.POSITIVE_INFINITY) {
    return '∞';
  }
  const scale: number = Math.max(1, Math.abs(value));
  for (let i = 0; i < criticalTexts.length; i++) {
    if (Math.abs(criticalTexts[i].value - value) <= POINT_MERGE_TOLERANCE * scale) {
      return criticalTexts[i].text;
    }
  }
  for (let i = 0; i < poleTexts.length; i++) {
    if (Math.abs(poleTexts[i].value - value) <= POINT_MERGE_TOLERANCE * scale) {
      return poleTexts[i].text;
    }
  }
  return null;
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
  // 二次临界点处的精确值（端点含根式时用于值域文本）
  const exactEndpoints: ExactEndpoint[] = quadraticExactEndpoints(fn, firstNumerator,
    criticalPoints);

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
  // 极值坐标的精确文本（有理根 / 二次根式）
  const minimaText: string[] | null = exactPointTexts(fn, firstNumerator,
    criticalRoots.roots, result.minima);
  if (minimaText !== null) {
    result.minimaText = minimaText;
  }
  const maximaText: string[] | null = exactPointTexts(fn, firstNumerator,
    criticalRoots.roots, result.maxima);
  if (maximaText !== null) {
    result.maximaText = maximaText;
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
  const inflectionTexts: string[] | null = exactPointTexts(fn, secondNumerator,
    inflectionRoots.roots, result.inflections);
  if (inflectionTexts !== null) {
    result.inflectionsText = inflectionTexts;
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
  result.rangeText = buildExactRangeText(result.range, exactEndpoints);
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
  // 单调区间端点的精确文本（临界点 1±√2、极点 1 等）
  const criticalTexts: ExactRootText[] | null = exactRootTexts(firstNumerator, criticalRoots.roots);
  const poleTexts: ExactRootText[] | null = exactRootTexts(fn.domainDenominator, domainRoots.roots);
  if (criticalTexts !== null && poleTexts !== null) {
    const rows: AnalysisGridRow[] = [];
    let complete: boolean = true;
    for (let i = 0; i < result.monotone.length; i++) {
      const lowText: string | null = findBoundaryText(result.monotone[i].low, criticalTexts, poleTexts);
      const highText: string | null = findBoundaryText(result.monotone[i].high, criticalTexts, poleTexts);
      if (lowText === null || highText === null) {
        complete = false;
        break;
      }
      rows.push(new AnalysisGridRow('(' + lowText + ', ' + highText + ')',
        result.monotone[i].direction));
    }
    if (complete && rows.length > 0) {
      result.monotoneText = rows;
    }
  }
  return result;
}
