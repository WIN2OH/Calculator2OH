/**
 * 三次多项式根式 sqrt(g) 的解析式分析（g 为三次多项式）。
 *
 * 高斯消元式的精确域分析：实根给出定义域边界与零点，导函数实根给出极值；
 * 由于三次多项式在定义域的无界分支上必趋于 +∞，值域恒为 [0, ∞)。
 * 更高次或带参数形式仍回退数值分析。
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
  PARITY_NEITHER,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_UNKNOWN,
} from './Types';

const ROOT_TOLERANCE: number = 1e-9;

function polynomialOf(node: ExprNode): Polynomial | null {
  try {
    const rational: RationalFunction | null = RationalFunction.fromExpr(node);
    if (rational === null || !rational.denominator.isConstant()
      || rational.numerator.degree() !== 3) {
      return null;
    }
    return rational.numerator;
  } catch (error) {
    return null;
  }
}

function evaluate(polynomial: Polynomial, x: number): number {
  let value: number = 0;
  for (let i = polynomial.coefficients.length - 1; i >= 0; i--) {
    value = value * x + polynomial.coefficients[i].toNumber();
  }
  return value;
}

function uniqueSorted(values: number[]): number[] {
  const sorted: number[] = values.slice();
  sorted.sort((left: number, right: number) => left - right);
  const result: number[] = [];
  for (let i = 0; i < sorted.length; i++) {
    if (result.length === 0 || Math.abs(sorted[i] - result[result.length - 1]) > ROOT_TOLERANCE) {
      result.push(sorted[i] === 0 ? 0 : sorted[i]);
    }
  }
  return result;
}

/** 由实根构造 g ≥ 0 的定义域；根本身按相邻符号决定是否计入 */
function buildDomain(polynomial: Polynomial, roots: number[]): IntervalSet {
  if (roots.length === 0) {
    return evaluate(polynomial, 0) >= 0 ? IntervalSet.all() : IntervalSet.empty();
  }
  let domain: IntervalSet = IntervalSet.empty();
  if (evaluate(polynomial, roots[0] - 1) > 0) {
    domain = domain.union(new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, roots[0], false, true),
    ]));
  }
  for (let i = 0; i + 1 < roots.length; i++) {
    if (evaluate(polynomial, (roots[i] + roots[i + 1]) / 2) > 0) {
      domain = domain.union(new IntervalSet([
        new Interval(roots[i], roots[i + 1], true, true),
      ]));
    }
  }
  if (evaluate(polynomial, roots[roots.length - 1] + 1) > 0) {
    domain = domain.union(new IntervalSet([
      new Interval(roots[roots.length - 1], Number.POSITIVE_INFINITY, true, false),
    ]));
  }
  // 偶重根且两侧均为负时，定义域退化为一个点
  for (let i = 0; i < roots.length; i++) {
    if (!domain.contains(roots[i])) {
      domain = domain.union(IntervalSet.point(roots[i]));
    }
  }
  return domain;
}

/** sqrt(三次多项式) 的符号分析；不匹配返回 null */
export function analyzeCubicRadical(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode) || node.name !== 'sqrt') {
    return null;
  }
  const polynomial: Polynomial | null = polynomialOf(node.argument);
  if (polynomial === null) {
    return null;
  }
  const rootResult: RealRootResult = findRealRoots(polynomial);
  if (!rootResult.complete) {
    return null;
  }
  const roots: number[] = uniqueSorted(rootResult.roots);
  const derivative: Polynomial = polynomial.derivative();
  const secondDerivative: Polynomial = derivative.derivative();
  const criticalResult: RealRootResult = findRealRoots(derivative);
  if (!criticalResult.complete) {
    return null;
  }
  const critical: number[] = uniqueSorted(criticalResult.roots);

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];
  data.domain = buildDomain(polynomial, roots);
  if (data.domain.intervalCount() === 0) {
    data.range = IntervalSet.empty();
    data.parity = PARITY_NEITHER;
    data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
    overrides.xIntercepts = [];
    overrides.yIntercepts = [];
    return data;
  }

  data.range = new IntervalSet([
    new Interval(0, Number.POSITIVE_INFINITY, true, false),
  ]);
  data.xIntercepts = roots;
  data.parity = PARITY_NEITHER;
  if (roots.length === 0) {
    overrides.xIntercepts = [];
  }
  const constant: number = evaluate(polynomial, 0);
  if (data.domain.contains(0) && constant >= 0) {
    data.yIntercept = Math.sqrt(constant);
  } else {
    overrides.yIntercepts = [];
  }

  // 根处的极小值
  const minima: AnalysisPoint[] = [];
  for (let i = 0; i < roots.length; i++) {
    minima.push(new AnalysisPoint(roots[i], 0));
  }
  // 内部临界点处的极值
  for (let i = 0; i < critical.length; i++) {
    const x: number = critical[i];
    if (!data.domain.contains(x)) {
      continue;
    }
    const value: number = evaluate(polynomial, x);
    if (value <= ROOT_TOLERANCE) {
      continue;
    }
    const curvature: number = evaluate(secondDerivative, x);
    if (curvature > ROOT_TOLERANCE) {
      minima.push(new AnalysisPoint(x, Math.sqrt(value)));
    } else if (curvature < -ROOT_TOLERANCE) {
      data.maxima.push(new AnalysisPoint(x, Math.sqrt(value)));
    }
  }
  data.minima = minima;
  if (minima.length === 0) {
    overrides.minima = [];
  }
  if (data.maxima.length === 0) {
    overrides.maxima = [];
  }

  // 单调性：在每个定义域分支内按临界点切分并采样导函数符号
  const rows: MonotoneIntervalData[] = [];
  const intervals: Interval[] = data.domain.getIntervals();
  for (let i = 0; i < intervals.length; i++) {
    const interval: Interval = intervals[i];
    const breakpoints: number[] = [];
    if (isFinite(interval.low)) {
      breakpoints.push(interval.low);
    }
    for (let j = 0; j < critical.length; j++) {
      if (critical[j] > interval.low + ROOT_TOLERANCE
        && critical[j] < interval.high - ROOT_TOLERANCE) {
        breakpoints.push(critical[j]);
      }
    }
    if (isFinite(interval.high)) {
      breakpoints.push(interval.high);
    }
    const addRow = (low: number, high: number, sample: number): void => {
      const slope: number = evaluate(derivative, sample);
      rows.push(new MonotoneIntervalData(low, high,
        slope >= 0 ? MONOTONE_INCREASING : MONOTONE_DECREASING));
    };
    if (breakpoints.length === 0) {
      addRow(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY, 0);
      continue;
    }
    if (!isFinite(interval.low)) {
      addRow(Number.NEGATIVE_INFINITY, breakpoints[0], breakpoints[0] - 1);
    }
    for (let j = 0; j + 1 < breakpoints.length; j++) {
      addRow(breakpoints[j], breakpoints[j + 1],
        (breakpoints[j] + breakpoints[j + 1]) / 2);
    }
    if (!isFinite(interval.high)) {
      addRow(breakpoints[breakpoints.length - 1], Number.POSITIVE_INFINITY,
        breakpoints[breakpoints.length - 1] + 1);
    }
  }
  const merged: MonotoneIntervalData[] = [];
  for (let i = 0; i < rows.length; i++) {
    const last: MonotoneIntervalData | null = merged.length > 0
      ? merged[merged.length - 1] : null;
    if (last !== null && last.direction === rows[i].direction
      && Math.abs(last.high - rows[i].low) <= ROOT_TOLERANCE) {
      last.high = rows[i].high;
    } else {
      merged.push(rows[i]);
    }
  }
  data.monotone = merged;
  if (merged.length === 0) {
    data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
  }
  return data;
}
