/**
 * 高次多项式参数的 ln/log/exp 分析（P1 参数扩展）。
 *
 * 覆盖 ln(g)、log(g)、exp(g)（g 为 3–40 次有理系数多项式）：
 * 用实根隔离得到 g 的定义域/零点/垂直渐近线，用 g′ 的实根给出极值与
 * 单调区间；根隔离不完整或次数过高时返回 null，由数值 provider 兜底。
 */

import { ExprNode, FunctionNode } from './Ast';
import { Rational } from './Rational';
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisPoint,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  PARITY_EVEN,
  PARITY_NEITHER,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_UNKNOWN,
} from './Types';

const MIN_DEGREE: number = 3;
const MAX_DEGREE: number = 40;
const MAX_MONOTONE: number = 12;
const SIGN_EPSILON: number = 1e-9;

class Span {
  low: number;
  high: number;

  constructor(low: number, high: number) {
    this.low = low;
    this.high = high;
  }
}

function signOf(value: number): number {
  if (value > SIGN_EPSILON) {
    return 1;
  }
  if (value < -SIGN_EPSILON) {
    return -1;
  }
  return 0;
}

function safeExp(value: number): number {
  if (value > 709) {
    return Number.POSITIVE_INFINITY;
  }
  return Math.exp(value);
}

function safeLog(base: number, value: number): number {
  if (value <= 0) {
    return Number.NEGATIVE_INFINITY;
  }
  return Math.log(value) / Math.log(base);
}

function polynomialFromExpr(node: ExprNode): Polynomial | null {
  try {
    const rational: RationalFunction | null = RationalFunction.fromExpr(node);
    if (rational === null || !rational.denominator.isConstant()) {
      return null;
    }
    return rational.numerator;
  } catch (error) {
    return null;
  }
}

function evenPolynomial(polynomial: Polynomial): boolean {
  for (let i = 1; i < polynomial.coefficients.length; i += 2) {
    if (!polynomial.coefficients[i].isZero()) {
      return false;
    }
  }
  return true;
}

function rootsOf(polynomial: Polynomial): RealRootResult | null {
  const result: RealRootResult = findRealRoots(polynomial);
  return result.complete ? result : null;
}

function valueAt(polynomial: Polynomial, x: number): number {
  return polynomial.evaluateNumber(x);
}

function criticalType(polynomial: Polynomial, derivative: Polynomial, x: number): string {
  const second: number = valueAt(derivative.derivative(), x);
  if (second > 0) {
    return 'min';
  }
  if (second < 0) {
    return 'max';
  }
  const left: number = signOf(valueAt(derivative, x - 1e-3));
  const right: number = signOf(valueAt(derivative, x + 1e-3));
  if (left < 0 && right > 0) {
    return 'min';
  }
  if (left > 0 && right < 0) {
    return 'max';
  }
  return '';
}

function positiveSpans(polynomial: Polynomial, roots: number[]): Span[] {
  const spans: Span[] = [];
  if (roots.length === 0) {
    if (valueAt(polynomial, 0) > 0) {
      spans.push(new Span(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY));
    }
    return spans;
  }
  for (let i = 0; i <= roots.length; i++) {
    const low: number = i === 0 ? Number.NEGATIVE_INFINITY : roots[i - 1];
    const high: number = i === roots.length ? Number.POSITIVE_INFINITY : roots[i];
    let sample: number;
    if (!isFinite(low)) {
      sample = high - 1;
    } else if (!isFinite(high)) {
      sample = low + 1;
    } else {
      sample = (low + high) / 2;
    }
    if (valueAt(polynomial, sample) > 0) {
      spans.push(new Span(low, high));
    }
  }
  return spans;
}

function criticalPoints(polynomial: Polynomial, derivative: Polynomial,
  roots: number[]): AnalysisPoint[] {
  const result: AnalysisPoint[] = [];
  for (let i = 0; i < roots.length; i++) {
    if (criticalType(polynomial, derivative, roots[i]).length === 0) {
      continue;
    }
    result.push(new AnalysisPoint(roots[i], valueAt(polynomial, roots[i])));
  }
  return result;
}

function criticalInside(roots: number[], low: number, high: number): number[] {
  const result: number[] = [];
  for (let i = 0; i < roots.length; i++) {
    if (roots[i] > low + SIGN_EPSILON && roots[i] < high - SIGN_EPSILON) {
      result.push(roots[i]);
    }
  }
  return result;
}

function directionOn(derivative: Polynomial, low: number, high: number): string {
  let sample: number;
  if (!isFinite(low)) {
    sample = high - 1;
  } else if (!isFinite(high)) {
    sample = low + 1;
  } else {
    sample = (low + high) / 2;
  }
  const value: number = valueAt(derivative, sample);
  if (value > 0) {
    return MONOTONE_INCREASING;
  }
  if (value < 0) {
    return MONOTONE_DECREASING;
  }
  return '';
}

function addMonotone(rows: MonotoneIntervalData[], derivative: Polynomial, low: number, high: number): void {
  if (rows.length >= MAX_MONOTONE || !(high > low)) {
    return;
  }
  const direction: string = directionOn(derivative, low, high);
  if (direction.length === 0) {
    return;
  }
  if (rows.length > 0) {
    const last: MonotoneIntervalData = rows[rows.length - 1];
    if (last.direction === direction && Math.abs(last.high - low) < 1e-6) {
      last.high = high;
      return;
    }
  }
  rows.push(new MonotoneIntervalData(low, high, direction));
}

function maxValueOn(polynomial: Polynomial, derivativeRoots: number[], span: Span): number {
  let maximum: number = Math.max(valueAt(polynomial, span.low), valueAt(polynomial, span.high));
  for (let i = 0; i < derivativeRoots.length; i++) {
    if (derivativeRoots[i] > span.low && derivativeRoots[i] < span.high) {
      maximum = Math.max(maximum, valueAt(polynomial, derivativeRoots[i]));
    }
  }
  return maximum;
}

function minValueOn(polynomial: Polynomial, derivativeRoots: number[], span: Span): number {
  let minimum: number = Number.POSITIVE_INFINITY;
  if (isFinite(span.low)) {
    minimum = Math.min(minimum, valueAt(polynomial, span.low));
  }
  if (isFinite(span.high)) {
    minimum = Math.min(minimum, valueAt(polynomial, span.high));
  }
  for (let i = 0; i < derivativeRoots.length; i++) {
    if (derivativeRoots[i] > span.low && derivativeRoots[i] < span.high) {
      minimum = Math.min(minimum, valueAt(polynomial, derivativeRoots[i]));
    }
  }
  return minimum;
}

/** 高次（3–8 次）多项式的 ln/log/exp 分析；不匹配返回 null */
export function analyzeHighDegreeLogExp(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'ln' && name !== 'log' && name !== 'exp') {
    return null;
  }
  const polynomial: Polynomial | null = polynomialFromExpr(node.argument);
  if (polynomial === null) {
    return null;
  }
  const degree: number = polynomial.degree();
  if (degree < MIN_DEGREE || degree > MAX_DEGREE) {
    return null;
  }
  const rootsResult: RealRootResult | null = rootsOf(polynomial);
  if (rootsResult === null) {
    return null;
  }
  const derivative: Polynomial = polynomial.derivative();
  const criticalResult: RealRootResult | null = rootsOf(derivative);
  if (criticalResult === null) {
    return null;
  }
  const roots: number[] = rootsResult.roots;
  const criticalRoots: number[] = criticalResult.roots;

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.parity = evenPolynomial(polynomial) ? PARITY_EVEN : PARITY_NEITHER;

  const base: number = name === 'log' ? 10 : Math.E;
  if (name === 'exp') {
    data.domain = IntervalSet.all();
    data.yIntercept = safeExp(valueAt(polynomial, 0));
    overrides.xIntercepts = [];
    const points: AnalysisPoint[] = criticalPoints(polynomial, derivative, criticalRoots);
    for (let i = 0; i < points.length; i++) {
      const kind: string = criticalType(polynomial, derivative, points[i].x);
      const y: number = safeExp(points[i].y);
      if (kind === 'min') {
        data.minima.push(new AnalysisPoint(points[i].x, y));
      } else if (kind === 'max') {
        data.maxima.push(new AnalysisPoint(points[i].x, y));
      }
    }
    if (points.length === 0 || data.minima.length === 0) {
      overrides.minima = [];
    }
    if (points.length === 0 || data.maxima.length === 0) {
      overrides.maxima = [];
    }

    const leading = polynomial.leading();
    const leadingPositive: boolean = leading !== null && !leading.isNegative();
    const odd: boolean = degree % 2 === 1;
    if (!odd && leadingPositive) {
      let minimum: number = Number.POSITIVE_INFINITY;
      for (let i = 0; i < points.length; i++) {
        minimum = Math.min(minimum, points[i].y);
      }
      data.range = new IntervalSet([
        new Interval(safeExp(minimum), Number.POSITIVE_INFINITY, true, false),
      ]);
    } else {
      let upper: number = Number.POSITIVE_INFINITY;
      if (!odd && !leadingPositive) {
        let maximum: number = Number.NEGATIVE_INFINITY;
        for (let i = 0; i < points.length; i++) {
          maximum = Math.max(maximum, points[i].y);
        }
        upper = safeExp(maximum);
        data.horizontalAsymptotes = [0];
      } else {
        data.horizontalAsymptotes = [0];
      }
      // upper 为 +∞ 时区间必须在 +∞ 处开；偶数次且首项为负时 upper 是有限值
      data.range = new IntervalSet([
        new Interval(0, upper, false, upper !== Number.POSITIVE_INFINITY),
      ]);
    }

    let boundaries: number[] = [Number.NEGATIVE_INFINITY];
    for (let i = 0; i < criticalRoots.length; i++) {
      boundaries.push(criticalRoots[i]);
    }
    boundaries.push(Number.POSITIVE_INFINITY);
    boundaries.sort((left: number, right: number) => left - right);
    for (let i = 0; i + 1 < boundaries.length; i++) {
      addMonotone(data.monotone, derivative, boundaries[i], boundaries[i + 1]);
    }
    return data;
  }

  // ln / log：定义域 g > 0
  const spans: Span[] = positiveSpans(polynomial, roots);
  if (spans.length === 0) {
    data.domain = IntervalSet.empty();
    data.range = IntervalSet.empty();
    overrides.xIntercepts = [];
    overrides.yIntercepts = [];
    overrides.minima = [];
    overrides.maxima = [];
    overrides.verticalAsymptotes = [];
    overrides.horizontalAsymptotes = [];
    data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
    return data;
  }
  const domainIntervals: Interval[] = [];
  for (let i = 0; i < spans.length; i++) {
    domainIntervals.push(new Interval(spans[i].low, spans[i].high,
      false, false));
  }
  data.domain = new IntervalSet(domainIntervals);

  // 垂直渐近线：定义域边界的 g 零点
  data.verticalAsymptotes = roots.slice();
  if (roots.length === 0) {
    overrides.verticalAsymptotes = [];
  }

  // 零点：g = 1
  const zeroPolynomial: Polynomial = polynomial.subtract(Polynomial.constant(Rational.one()));
  const zeroResult: RealRootResult | null = rootsOf(zeroPolynomial);
  if (zeroResult !== null) {
    for (let i = 0; i < zeroResult.roots.length; i++) {
      if (data.domain.contains(zeroResult.roots[i])) {
        data.xIntercepts.push(zeroResult.roots[i]);
      }
    }
  }
  if (data.xIntercepts.length === 0) {
    overrides.xIntercepts = [];
  }

  const y0: number = valueAt(polynomial, 0);
  if (y0 > 0) {
    data.yIntercept = safeLog(base, y0);
  } else {
    overrides.yIntercepts = [];
  }

  // 极值：g′ = 0 且 g > 0
  for (let i = 0; i < criticalRoots.length; i++) {
    const x: number = criticalRoots[i];
    if (!data.domain.contains(x)) {
      continue;
    }
    const value: number = valueAt(polynomial, x);
    if (value <= 0) {
      continue;
    }
    const kind: string = criticalType(polynomial, derivative, x);
    if (kind === 'min') {
      data.minima.push(new AnalysisPoint(x, safeLog(base, value)));
    } else if (kind === 'max') {
      data.maxima.push(new AnalysisPoint(x, safeLog(base, value)));
    }
  }
  if (data.minima.length === 0) {
    overrides.minima = [];
  }
  if (data.maxima.length === 0) {
    overrides.maxima = [];
  }

  // 单调区间：每个正定义域段再按临界点切分
  for (let i = 0; i < spans.length; i++) {
    const inside: number[] = criticalInside(criticalRoots, spans[i].low, spans[i].high);
    let low: number = spans[i].low;
    for (let j = 0; j < inside.length; j++) {
      addMonotone(data.monotone, derivative, low, inside[j]);
      low = inside[j];
    }
    addMonotone(data.monotone, derivative, low, spans[i].high);
  }
  if (data.monotone.length === 0) {
    data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
  }

  // 值域：逐正定义域段取 log 的像，再合并
  if (spans.length === 1 && !isFinite(spans[0].low) && !isFinite(spans[0].high)) {
    const minimum: number = minValueOn(polynomial, criticalRoots, spans[0]);
    data.range = new IntervalSet([
      new Interval(safeLog(base, minimum), Number.POSITIVE_INFINITY, true, false),
    ]);
  } else {
    let hasUnbounded = false;
    let maximum: number = Number.NEGATIVE_INFINITY;
    for (let i = 0; i < spans.length; i++) {
      if (!isFinite(spans[i].low) || !isFinite(spans[i].high)) {
        hasUnbounded = true;
      } else {
        const spanMax: number = maxValueOn(polynomial, criticalRoots, spans[i]);
        maximum = Math.max(maximum, safeLog(base, spanMax));
      }
    }
    if (hasUnbounded) {
      data.range = IntervalSet.all();
    } else {
      data.range = new IntervalSet([
        new Interval(Number.NEGATIVE_INFINITY, maximum, false, true),
      ]);
    }
  }
  overrides.horizontalAsymptotes = [];
  overrides.verticalAsymptotes = roots.length === 0 ? [] : null;
  return data;
}
