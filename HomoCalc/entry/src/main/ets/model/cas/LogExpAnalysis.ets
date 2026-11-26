/**
 * 对数 / 指数函数的二次参数分析。
 *
 * 覆盖 ln(g)、log(g)、exp(g)（g = ax² + bx + c，a ≠ 0）：
 * 由判别式、顶点与 g 的符号给出定义域、值域、零点、极值、渐近线、
 * 奇偶性与单调区间；一次参数由 ElementaryAnalysis 处理，更高次回退数值。
 */

import { ExprNode, FunctionNode } from './Ast';
import { Rational } from './Rational';
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';
import { exactZeroTextsFor } from './QuadraticRoots';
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

class QuadraticCoefficients {
  a: Rational;
  b: Rational;
  c: Rational;

  constructor(a: Rational, b: Rational, c: Rational) {
    this.a = a;
    this.b = b;
    this.c = c;
  }
}

function coefficients(node: ExprNode): QuadraticCoefficients | null {
  try {
    const rational: RationalFunction | null = RationalFunction.fromExpr(node);
    if (rational === null || !rational.denominator.isConstant()
      || rational.numerator.degree() !== 2) {
      return null;
    }
    const polynomial: Polynomial = rational.numerator;
    return new QuadraticCoefficients(
      polynomial.coefficient(2), polynomial.coefficient(1), polynomial.coefficient(0));
  } catch (error) {
    return null;
  }
}

function finite(value: number): boolean {
  return isFinite(value);
}

function normalizeZero(value: number): number {
  return value === 0 ? 0 : value;
}

/** 二次方程 ax² + bx + c = 0 的实根（升序）；判别式必须由外部保证非负 */
function realRoots(a: number, b: number, c: number): number[] {
  const discriminant: number = b * b - 4 * a * c;
  if (!finite(discriminant) || discriminant < 0) {
    return [];
  }
  if (Math.abs(discriminant) < 1e-15) {
    const root: number = normalizeZero(-b / (2 * a));
    return [root];
  }
  const squareRoot: number = Math.sqrt(discriminant);
  const first: number = normalizeZero((-b - squareRoot) / (2 * a));
  const second: number = normalizeZero((-b + squareRoot) / (2 * a));
  return [Math.min(first, second), Math.max(first, second)];
}

function logValue(base: number, value: number): number {
  return Math.log(value) / Math.log(base);
}

/** ln/log/exp 的二次参数分析；不匹配返回 null */
export function analyzeQuadraticLogExp(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'ln' && name !== 'log' && name !== 'exp') {
    return null;
  }
  const coefficientsValue: QuadraticCoefficients | null = coefficients(node.argument);
  if (coefficientsValue === null) {
    return null;
  }
  const aRational: Rational = coefficientsValue.a;
  const bRational: Rational = coefficientsValue.b;
  const cRational: Rational = coefficientsValue.c;
  const A: number = aRational.toNumber();
  const B: number = bRational.toNumber();
  const C: number = cRational.toNumber();
  if (A === 0 || !finite(A) || !finite(B) || !finite(C)) {
    return null;
  }
  const vertexX: number = normalizeZero(-B / (2 * A));
  const vertexY: number = A * vertexX * vertexX + B * vertexX + C;
  const discriminant: Rational = bRational.multiply(bRational)
    .subtract(new Rational(4n).multiply(aRational).multiply(cRational));

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];

  if (name === 'exp') {
    data.domain = IntervalSet.all();
    data.yIntercept = Math.exp(C);
    data.parity = bRational.isZero() ? PARITY_EVEN : PARITY_NEITHER;
    if (A > 0) {
      data.range = new IntervalSet([
        new Interval(Math.exp(vertexY), Number.POSITIVE_INFINITY, true, false),
      ]);
      data.minima = [new AnalysisPoint(vertexX, Math.exp(vertexY))];
      data.monotone = [
        new MonotoneIntervalData(Number.NEGATIVE_INFINITY, vertexX, MONOTONE_DECREASING),
        new MonotoneIntervalData(vertexX, Number.POSITIVE_INFINITY, MONOTONE_INCREASING),
      ];
    } else {
      data.range = new IntervalSet([new Interval(0, Math.exp(vertexY), false, true)]);
      data.maxima = [new AnalysisPoint(vertexX, Math.exp(vertexY))];
      data.monotone = [
        new MonotoneIntervalData(Number.NEGATIVE_INFINITY, vertexX, MONOTONE_INCREASING),
        new MonotoneIntervalData(vertexX, Number.POSITIVE_INFINITY, MONOTONE_DECREASING),
      ];
      data.horizontalAsymptotes = [0];
    }
    overrides.xIntercepts = [];
    return data;
  }

  const base: number = name === 'log' ? 10 : Math.E;
  const roots: number[] = discriminant.isNegative() ? [] : realRoots(A, B, C);
  // 定义域：g > 0
  if (discriminant.isNegative()) {
    if (A > 0) {
      data.domain = IntervalSet.all();
    } else {
      data.domain = IntervalSet.empty();
    }
  } else if (discriminant.isZero()) {
    if (A > 0) {
      const root: number = roots.length > 0 ? roots[0] : vertexX;
      data.domain = new IntervalSet([
        new Interval(Number.NEGATIVE_INFINITY, root, false, false),
        new Interval(root, Number.POSITIVE_INFINITY, false, false),
      ]);
    } else {
      data.domain = IntervalSet.empty();
    }
  } else if (A > 0) {
    data.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, roots[0], false, false),
      new Interval(roots[1], Number.POSITIVE_INFINITY, false, false),
    ]);
  } else {
    data.domain = new IntervalSet([new Interval(roots[0], roots[1], false, false)]);
  }

  if (data.domain.intervalCount() === 0) {
    data.range = IntervalSet.empty();
    data.parity = PARITY_NEITHER;
    data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
    overrides.xIntercepts = [];
    overrides.yIntercepts = [];
    overrides.minima = [];
    overrides.maxima = [];
    return data;
  }

  // 零点：g = 1
  const zeroRoots: number[] = realRoots(A, B, C - 1);
  const zeros: number[] = [];
  for (let i = 0; i < zeroRoots.length; i++) {
    if (data.domain.contains(zeroRoots[i])) {
      zeros.push(zeroRoots[i]);
    }
  }
  data.xIntercepts = zeros;
  if (zeros.length === 0) {
    overrides.xIntercepts = [];
  } else {
    // ln(g)=0 的零点解 g=1（二次）：用求根公式精确排版（ln(x²−2) → x = ±√3）
    const zeroPolynomial: Polynomial = new Polynomial([
      cRational.subtract(Rational.one()), bRational, aRational,
    ]);
    const exactTexts: string[] | null = exactZeroTextsFor(zeroPolynomial, zeros);
    if (exactTexts !== null) {
      overrides.xIntercepts = exactTexts;
    }
  }

  // 垂直渐近线：g = 0
  data.verticalAsymptotes = roots;
  if (roots.length === 0) {
    overrides.verticalAsymptotes = [];
  }

  // y 轴截距
  if (data.domain.contains(0) && C > 0) {
    data.yIntercept = logValue(base, C);
  } else {
    overrides.yIntercepts = [];
  }

  // 奇偶性：g 为偶函数且定义域对称
  data.parity = bRational.isZero() ? PARITY_EVEN : PARITY_NEITHER;

  // 极值与单调性
  const hasVertexExtremum: boolean = A > 0
    ? discriminant.isNegative()
    : !discriminant.isNegative() && !discriminant.isZero();
  if (hasVertexExtremum && data.domain.contains(vertexX)) {
    if (A > 0) {
      data.minima = [new AnalysisPoint(vertexX, logValue(base, vertexY))];
    } else {
      data.maxima = [new AnalysisPoint(vertexX, logValue(base, vertexY))];
    }
  } else {
    overrides.minima = [];
    overrides.maxima = [];
  }

  const rows: MonotoneIntervalData[] = [];
  if (A > 0) {
    if (!discriminant.isNegative() && !discriminant.isZero()) {
      rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, roots[0], MONOTONE_DECREASING));
      rows.push(new MonotoneIntervalData(roots[1], Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    } else if (discriminant.isZero()) {
      rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, vertexX, MONOTONE_DECREASING));
      rows.push(new MonotoneIntervalData(vertexX, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    } else {
      rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, vertexX, MONOTONE_DECREASING));
      rows.push(new MonotoneIntervalData(vertexX, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    }
  } else {
    rows.push(new MonotoneIntervalData(roots[0], vertexX, MONOTONE_INCREASING));
    rows.push(new MonotoneIntervalData(vertexX, roots[1], MONOTONE_DECREASING));
  }
  data.monotone = rows;

  // 值域：a>0 且定义域无界 → ℝ；a<0 有界 → (-∞, log(顶点值)]
  if (A > 0) {
    if (discriminant.isNegative()) {
      data.range = new IntervalSet([
        new Interval(logValue(base, vertexY), Number.POSITIVE_INFINITY, true, false),
      ]);
    } else {
      data.range = IntervalSet.all();
    }
  } else {
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, logValue(base, vertexY), false, true),
    ]);
  }

  // 修正空值域/无顶点极值的状态
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  return data;
}
