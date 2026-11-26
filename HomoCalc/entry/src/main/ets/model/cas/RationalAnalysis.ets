/**
 * 有理函数（多项式、分式、整数幂组合）的精确分析。
 *
 * 对约分后的 P/Q 给出：
 *   - 定义域：原表达式所有分母因子的实零点之外；
 *   - 零点：约分后分子的实根（剔除定义域外的可去间断点）；
 *   - 垂直渐近线：约分后分母的实根；
 *   - y 轴截距与奇偶性：精确系数判定；
 *   - 水平/斜渐近线：水平方向走极限引擎，斜线用精确带余除法；
 *   - 极值/拐点/单调性：DerivativeAnalysis。
 *
 * 本模块从 SymbolicAnalysisProvider 迁出（阶段 1），保持行为不变；
 * 数值结果作为底稿，符号结果覆盖其上。
 */

import { ExprNode } from './Ast';
import { Rational } from './Rational';
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';
import { limitAtInfinity, LimitValue, LIMIT_FINITE } from './Limit';
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { DerivativeAnalysisResult, analyzeDerivative } from './DerivativeAnalysis';
import { exactZeroTextsFor } from './QuadraticRoots';
import { IntervalSet } from './IntervalSet';
import { containsRoot, pushUniqueValue, sortRoots } from './AnalysisMath';
import { NumericAnalysisProvider } from './NumericAnalysisProvider';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  ObliqueAsymptoteLine,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
} from './Types';

/** 系数的奇偶性：全是偶次项 → even，全是奇次项 → odd，混合 → neither */
function polynomialParity(polynomial: Polynomial): string {
  if (polynomial.isZero()) {
    return PARITY_EVEN;
  }
  let even: boolean = true;
  let odd: boolean = true;
  for (let i = 0; i < polynomial.coefficients.length; i++) {
    if (polynomial.coefficients[i].isZero()) {
      continue;
    }
    if (i % 2 === 0) {
      odd = false;
    } else {
      even = false;
    }
  }
  if (even) {
    return PARITY_EVEN;
  }
  if (odd) {
    return PARITY_ODD;
  }
  return PARITY_NEITHER;
}

/**
 * 有理函数的奇偶性。
 *
 * 定义域必须对称：domainDenominator 的奇偶性为 neither 时直接判为非奇非偶
 * （例如 (x²-1)/(x-1) 约分后是 x+1，但定义域缺 1）。
 * 约分后 P/Q 与 Q 同奇偶 → 偶；异奇偶 → 奇。
 */
function rationalParity(fn: RationalFunction): string {
  const domainParity: string = polynomialParity(fn.domainDenominator);
  if (domainParity === PARITY_NEITHER) {
    return PARITY_NEITHER;
  }
  const numeratorParity: string = polynomialParity(fn.numerator);
  const denominatorParity: string = polynomialParity(fn.denominator);
  if (numeratorParity === PARITY_NEITHER || denominatorParity === PARITY_NEITHER) {
    return PARITY_NEITHER;
  }
  return numeratorParity === denominatorParity ? PARITY_EVEN : PARITY_ODD;
}

/** 实数集去掉有限个点：(-∞, r1) ∪ (r1, r2) ∪ … ∪ (rn, ∞) */
function domainExcluding(points: number[]): IntervalSet {
  if (points.length === 0) {
    return IntervalSet.all();
  }
  let excluded: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < points.length; i++) {
    excluded = excluded.union(IntervalSet.point(points[i]));
  }
  return excluded.complement();
}

/** 水平/斜渐近线：水平方向统一走极限引擎，斜线仍用精确带余除法 */
function applyAsymptotes(node: ExprNode, fn: RationalFunction, data: GraphAnalysisData): void {
  const horizontal: number[] = [];
  const left: LimitValue = limitAtInfinity(node, false);
  const right: LimitValue = limitAtInfinity(node, true);
  if (left.kind === LIMIT_FINITE) {
    pushUniqueValue(horizontal, left.value);
  }
  if (right.kind === LIMIT_FINITE) {
    pushUniqueValue(horizontal, right.value);
  }
  data.horizontalAsymptotes = horizontal;

  const numeratorDegree: number = fn.numerator.degree();
  const denominatorDegree: number = fn.denominator.degree();
  if (horizontal.length > 0 || numeratorDegree !== denominatorDegree + 1) {
    data.obliqueAsymptotes = [];
    return;
  }
  const quotient = fn.numerator.divideWithRemainder(fn.denominator).quotient;
  if (quotient.degree() === 1) {
    data.obliqueAsymptotes = [new ObliqueAsymptoteLine(
      quotient.coefficient(1).toNumber(), quotient.coefficient(0).toNumber())];
    return;
  }
  data.obliqueAsymptotes = [];
}

/**
 * 二次分子的零点用求根公式的精确形式排版（x = −√2、(1 ± √3)/2 …）；
 * 数值零点与公式根不能一一对应（如数值求根遗漏）时保留数值排版。
 */
function applyExactQuadraticZeros(numerator: Polynomial, zeros: number[],
  overrides: AnalysisTextOverrides): void {
  if (zeros.length === 0) {
    return;
  }
  const texts: string[] | null = exactZeroTextsFor(numerator, zeros);
  if (texts !== null) {
    overrides.xIntercepts = texts;
  }
}

function applySymbolic(fn: RationalFunction, node: ExprNode, data: GraphAnalysisData): void {
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  const domainRoots: RealRootResult = findRealRoots(fn.domainDenominator);
  const denominatorRoots: RealRootResult = findRealRoots(fn.denominator);
  const numeratorRoots: RealRootResult = findRealRoots(fn.numerator);

  if (domainRoots.complete) {
    data.domain = domainExcluding(domainRoots.roots);
  }
  if (numeratorRoots.complete && domainRoots.complete) {
    const zeros: number[] = [];
    for (let i = 0; i < numeratorRoots.roots.length; i++) {
      if (!containsRoot(domainRoots.roots, numeratorRoots.roots[i])) {
        zeros.push(numeratorRoots.roots[i]);
      }
    }
    data.xIntercepts = sortRoots(zeros);
    // 二次分子：零点用求根公式的精确形式（x = −√2、(1 ± √3)/2 …）
    applyExactQuadraticZeros(fn.numerator, data.xIntercepts, overrides);
  }
  if (denominatorRoots.complete) {
    data.verticalAsymptotes = sortRoots(denominatorRoots.roots);
  }
  applyAsymptotes(node, fn, data);

  const zero: Rational = Rational.zero();
  const denominatorAtZero: Rational = fn.denominator.evaluate(zero);
  const domainAtZero: Rational = fn.domainDenominator.evaluate(zero);
  if (denominatorAtZero.isZero() || domainAtZero.isZero()) {
    data.yIntercept = null;
  } else {
    data.yIntercept = fn.numerator.evaluate(zero).divide(denominatorAtZero).toNumber();
  }
  data.parity = rationalParity(fn);

  if (data.xIntercepts.length === 0) {
    overrides.xIntercepts = [];
  }
  if (data.yIntercept === null) {
    overrides.yIntercepts = [];
  }

  const derivative: DerivativeAnalysisResult | null = analyzeDerivative(fn);
  if (derivative !== null) {
    data.minima = derivative.minima;
    data.maxima = derivative.maxima;
    data.inflections = derivative.inflections;
    data.monotone = derivative.monotone;
    data.monotoneStatus = derivative.monotoneStatus;
    if (derivative.range !== null) {
      data.range = derivative.range;
    }
    // 值域端点含二次根式（如 (x²+1)/(x−1) → [2+2√2, ∞)）时用精确文本覆盖
    if (derivative.rangeText.length > 0) {
      overrides.range = derivative.rangeText;
    }
  }
}

/**
 * 尝试按有理函数分析。
 *
 * 返回 null 表示「不是有理函数，或约分后分子为零」——调用方应继续走数值兜底；
 * 返回非 null（含 error 非空）表示本路径已给出最终结果。
 */
export function analyzeRationalExpression(node: ExprNode, expression: string,
  options: AnalysisOptions, numericProvider: NumericAnalysisProvider): GraphAnalysisData | null {
  let rational: RationalFunction | null = null;
  try {
    rational = RationalFunction.fromExpr(node);
  } catch (error) {
    rational = null;
  }
  if (rational === null || rational.numerator.isZero()) {
    return null;
  }
  const data: GraphAnalysisData = numericProvider.analyze(expression, options);
  if (data.error.length > 0) {
    return data;
  }
  try {
    applySymbolic(rational, node, data);
  } catch (error) {
    // 符号路径失败时保留数值结果，面板不至于是空的
  }
  return data;
}
