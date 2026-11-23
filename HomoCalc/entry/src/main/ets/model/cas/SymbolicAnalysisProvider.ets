/**
 * 符号分析 provider（M1 第一条垂直切片）。
 *
 * 对有理函数（多项式、分式、整数幂组合）用精确多项式给出：
 *   - 定义域：原表达式所有分母因子的实零点之外；
 *   - 零点：约分后分子的实根；
 *   - 垂直渐近线：约分后分母的实根；
 *   - y 轴截距与奇偶性：精确系数判定。
 *
 * 其余表达式（三角、根式、指数、对数、π/e 参与）仍委托
 * NumericAnalysisProvider，保持与 M0 面板完全一致的行为；数值结果同时作为
 * 值域、单调性、极值、拐点等尚未符号化字段的来源。
 * 对应计划 docs/cas-port-plan.md M1-3/M1-4/M1-5 的第一条切片。
 */

import { CasParser } from './Parser';
import { ExprNode, BinaryNode, UnaryNode, FunctionNode, NumberNode, VariableNode } from './Ast';
import { Rational } from './Rational';
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';
import { limitAtInfinity, LimitValue, LIMIT_FINITE, LIMIT_UNKNOWN } from './Limit';
import { analyzeComposite, CompositeAnalysisResult } from './CompositeAnalysis';
import { detectTrigPeriodicity } from './PeriodicityAnalysis';
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { DerivativeAnalysisResult, analyzeDerivative } from './DerivativeAnalysis';
import { analyzeDomain } from './DomainAnalysis';
import { simplify } from './Simplifier';
import { analyzeSimpleTrig } from './TrigAnalysis';
import { analyzeElementary } from './ElementaryAnalysis';
import { analyzeInverse } from './InverseAnalysis';
import { analyzeQuadraticRadical } from './RadicalAnalysis';
import { analyzeHigherRadical } from './HigherRadicalAnalysis';
import { analyzeQuadraticLogExp } from './LogExpAnalysis';
import { analyzeHighDegreeLogExp } from './HighDegreeLogExpAnalysis';
import { analyzeCompositeLogExp } from './CompositeLogExpAnalysis';
import { analyzeParity } from './ParityAnalysis';
import { FunctionAnalysisProvider } from './AnalysisProvider';
import { NumericAnalysisProvider } from './NumericAnalysisProvider';
import { IntervalSet } from './IntervalSet';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  ObliqueAsymptoteLine,
  ANALYSIS_ERROR_TOO_COMPLEX,
  ANALYSIS_ERROR_NOT_SUPPORTED,
  ANALYSIS_ERROR_VARIABLE_NOT_X,
  FEATURE_ALL,
  FEATURE_MINIMA,
  FEATURE_MAXIMA,
  FEATURE_MONOTONE,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  MONOTONE_CONSTANT,
  MONOTONE_STATUS_OK,
} from './Types';

const ROOT_MATCH_TOLERANCE: number = 1e-6;

/** AST 节点数（预算检查） */
function nodeCount(node: ExprNode): number {
  if (node instanceof UnaryNode) {
    return 1 + nodeCount(node.operand);
  }  if (node instanceof BinaryNode) {
    return 1 + nodeCount(node.left) + nodeCount(node.right);
  }
  if (node instanceof FunctionNode) {
    return 1 + nodeCount(node.argument);
  }
  return 1;
}

/** 分析器只接受 x 作为自变量；含 y/z 等变量时返回 true */
function containsNonXVariable(node: ExprNode): boolean {
  if (node instanceof VariableNode) {
    return node.name !== 'x';
  }
  if (node instanceof UnaryNode) {
    return containsNonXVariable(node.operand);
  }
  if (node instanceof BinaryNode) {
    return containsNonXVariable(node.left) || containsNonXVariable(node.right);
  }
  if (node instanceof FunctionNode) {
    return containsNonXVariable(node.argument);
  }
  return false;
}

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

function containsRoot(roots: number[], value: number): boolean {
  for (let i = 0; i < roots.length; i++) {
    const tolerance: number = ROOT_MATCH_TOLERANCE * Math.max(1, Math.abs(value));
    if (Math.abs(roots[i] - value) <= tolerance) {
      return true;
    }
  }
  return false;
}

function sortRoots(roots: number[]): number[] {
  const sorted: number[] = roots.slice();
  sorted.sort((left: number, right: number) => left - right);
  return sorted;
}

function pushUniqueValue(values: number[], value: number): void {
  const normalized: number = value === 0 ? 0 : value;
  const tolerance: number = ROOT_MATCH_TOLERANCE * Math.max(1, Math.abs(normalized));
  for (let i = 0; i < values.length; i++) {
    if (Math.abs(values[i] - normalized) <= tolerance) {
      return;
    }
  }
  values.push(normalized);
}

export class SymbolicAnalysisProvider implements FunctionAnalysisProvider {
  private numericProvider: NumericAnalysisProvider = new NumericAnalysisProvider();

  analyze(expression: string, options: AnalysisOptions): GraphAnalysisData {
    const startedAt: number = Date.now();
    const trimmed: string = expression.trim();
    if (trimmed.indexOf('<') >= 0 || trimmed.indexOf('>') >= 0
      || trimmed.indexOf('≤') >= 0 || trimmed.indexOf('≥') >= 0) {
      const unsupported: GraphAnalysisData = new GraphAnalysisData();
      unsupported.error = ANALYSIS_ERROR_NOT_SUPPORTED;
      return unsupported;
    }
    const parser = new CasParser();
    let node: ExprNode | null = parser.parse(expression);
    if (node === null && trimmed.indexOf('=') >= 0) {
      const unsupported: GraphAnalysisData = new GraphAnalysisData();
      unsupported.error = ANALYSIS_ERROR_NOT_SUPPORTED;
      return unsupported;
    }
    if (node !== null && containsNonXVariable(node)) {
      const variableError: GraphAnalysisData = new GraphAnalysisData();
      variableError.error = ANALYSIS_ERROR_VARIABLE_NOT_X;
      return variableError;
    }
    if (node !== null && (nodeCount(node) > options.maxNodes
      || Date.now() - startedAt > options.maxMillis)) {
      const tooComplex: GraphAnalysisData = new GraphAnalysisData();
      tooComplex.error = ANALYSIS_ERROR_TOO_COMPLEX;
      tooComplex.tooComplex = FEATURE_ALL;
      return tooComplex;
    }
    if (node !== null) {
      try {
        node = simplify(node);
      } catch (error) {
        // 化简失败时用原 AST
      }
    }
    if (node !== null && (nodeCount(node) > options.maxNodes
      || Date.now() - startedAt > options.maxMillis)) {
      const tooComplex: GraphAnalysisData = new GraphAnalysisData();
      tooComplex.error = ANALYSIS_ERROR_TOO_COMPLEX;
      tooComplex.tooComplex = FEATURE_ALL;
      return tooComplex;
    }
    if (node instanceof NumberNode) {
      if (!node.value.isZero()) {
        return this.constantAnalysis(node.value);
      }
      // 零函数的零点是全体实数，交给数值路径保持旧行为
      return this.numericProvider.analyze(expression, options);
    }
    if (node !== null && options.trigUnit === 'rad') {
      const trig: GraphAnalysisData | null = analyzeSimpleTrig(node);
      if (trig !== null) {
        return trig;
      }
    }
    if (node !== null) {
      const elementary: GraphAnalysisData | null = analyzeElementary(node);
      if (elementary !== null) {
        return elementary;
      }
      const inverse: GraphAnalysisData | null = analyzeInverse(node);
      if (inverse !== null) {
        return inverse;
      }
      const radical: GraphAnalysisData | null = analyzeQuadraticRadical(node);
      if (radical !== null) {
        return radical;
      }
      const cubic: GraphAnalysisData | null = analyzeHigherRadical(node);
      if (cubic !== null) {
        return cubic;
      }
      const logExp: GraphAnalysisData | null = analyzeQuadraticLogExp(node);
      if (logExp !== null) {
        return logExp;
      }
      const highLogExp: GraphAnalysisData | null = analyzeHighDegreeLogExp(node);
      if (highLogExp !== null) {
        return highLogExp;
      }
      const compositeLogExp: GraphAnalysisData | null =
        analyzeCompositeLogExp(node, options.trigUnit);
      if (compositeLogExp !== null) {
        return compositeLogExp;
      }
    }
    let rational: RationalFunction | null = null;
    if (node !== null) {
      try {
        rational = RationalFunction.fromExpr(node);
      } catch (error) {
        rational = null;
      }
    }
    if (rational === null || rational.numerator.isZero()) {
      const fallback: GraphAnalysisData = this.numericProvider.analyze(expression, options);
      if (fallback.error.length === 0 && node !== null) {
        try {
          const domain = analyzeDomain(node);
          if (domain !== null) {
            fallback.domain = domain;
          }
          this.applySimpleZeros(node, fallback);
          const parity: string | null = analyzeParity(node);
          if (parity !== null) {
            fallback.parity = parity;
          }
          this.applyLimitHorizontalAsymptotes(node, fallback);
          if (options.trigUnit === 'rad') {
            const periodicity: string | null = detectTrigPeriodicity(node);
            if (periodicity !== null) {
              if (fallback.overrides === null) {
                fallback.overrides = new AnalysisTextOverrides();
              }
              fallback.overrides.periodicity = periodicity;
            }
          }
          if (Date.now() - startedAt <= options.maxMillis) {
            const composite: CompositeAnalysisResult | null = analyzeComposite(node, options);
            if (composite !== null) {
              fallback.minima = composite.minima;
              fallback.maxima = composite.maxima;
              fallback.monotone = composite.monotone;
              fallback.monotoneStatus = composite.monotoneStatus;
            }
          } else {
            fallback.tooComplex |= FEATURE_MINIMA | FEATURE_MAXIMA | FEATURE_MONOTONE;
          }
        } catch (error) {
          // 定义域推导失败时保留数值结果
        }
      }
      return fallback;
    }

    const data: GraphAnalysisData = this.numericProvider.analyze(expression, options);
    if (data.error.length > 0) {
      return data;
    }
    try {
      if (node !== null) {
        this.applySymbolic(rational, node, data);
      }
    } catch (error) {
      // 符号路径失败时保留数值结果，面板不至于是空的
    }
    return data;
  }

  /** 化简后为常数：定义域 ℝ、值域单点、恒为偶函数且单调性为恒定 */
  private constantAnalysis(value: Rational): GraphAnalysisData {
    const data: GraphAnalysisData = new GraphAnalysisData();
    const number: number = value.toNumber();
    data.domain = IntervalSet.all();
    data.range = IntervalSet.point(number);
    data.yIntercept = number;
    data.parity = PARITY_EVEN;
    const monotone: MonotoneIntervalData[] = [];
    monotone.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_CONSTANT));
    data.monotone = monotone;
    data.monotoneStatus = MONOTONE_STATUS_OK;
    return data;
  }

  private applySymbolic(fn: RationalFunction, node: ExprNode, data: GraphAnalysisData): void {
    const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
    data.overrides = overrides;
    const domainRoots: RealRootResult = findRealRoots(fn.domainDenominator);
    const denominatorRoots: RealRootResult = findRealRoots(fn.denominator);
    const numeratorRoots: RealRootResult = findRealRoots(fn.numerator);

    if (domainRoots.complete) {
      data.domain = this.domainExcluding(domainRoots.roots);
    }
    if (numeratorRoots.complete && domainRoots.complete) {
      const zeros: number[] = [];
      for (let i = 0; i < numeratorRoots.roots.length; i++) {
        if (!containsRoot(domainRoots.roots, numeratorRoots.roots[i])) {
          zeros.push(numeratorRoots.roots[i]);
        }
      }
      data.xIntercepts = sortRoots(zeros);
    }
    if (denominatorRoots.complete) {
      data.verticalAsymptotes = sortRoots(denominatorRoots.roots);
    }
    this.applyAsymptotes(node, fn, data);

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
    }
  }

  /** 水平/斜渐近线：水平方向统一走极限引擎，斜线仍用精确带余除法 */
  private applyAsymptotes(node: ExprNode, fn: RationalFunction, data: GraphAnalysisData): void {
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

  /** 非有理表达式：只发布极限引擎能证明的水平渐近线；未知时不覆盖 null */
  private applyLimitHorizontalAsymptotes(node: ExprNode, data: GraphAnalysisData): void {
    const left: LimitValue = limitAtInfinity(node, false);
    const right: LimitValue = limitAtInfinity(node, true);
    if (left.kind !== LIMIT_FINITE && right.kind !== LIMIT_FINITE) {
      if (left.kind === LIMIT_UNKNOWN || right.kind === LIMIT_UNKNOWN) {
        return;
      }
      data.horizontalAsymptotes = [];
      return;
    }
    const horizontal: number[] = [];
    if (left.kind === LIMIT_FINITE) {
      pushUniqueValue(horizontal, left.value);
    }
    if (right.kind === LIMIT_FINITE) {
      pushUniqueValue(horizontal, right.value);
    }
    data.horizontalAsymptotes = horizontal;
  }

  /**
   * 根式/对数表达式的零点：sqrt(g)/abs(g) 解 g=0，ln(g)/log(g) 解 g=1。
   * 仅处理函数整体作为表达式的情况；更一般的复合表达式仍用数值结果。
   */
  private applySimpleZeros(node: ExprNode, data: GraphAnalysisData): void {
    if (!(node instanceof FunctionNode)) {
      return;
    }
    const argument: Polynomial | null = this.polynomialOf(node.argument);
    if (argument === null) {
      return;
    }
    let target: Polynomial;
    if (node.name === 'sqrt' || node.name === 'abs') {
      target = argument;
    } else if (node.name === 'ln' || node.name === 'log') {
      target = argument.subtract(Polynomial.one());
    } else {
      return;
    }
    const roots: RealRootResult = findRealRoots(target);
    if (!roots.complete) {
      return;
    }
    const zeros: number[] = [];
    for (let i = 0; i < roots.roots.length; i++) {
      if (data.domain === null || data.domain.contains(roots.roots[i])) {
        zeros.push(roots.roots[i]);
      }
    }
    data.xIntercepts = sortRoots(zeros);
  }

  private polynomialOf(node: ExprNode): Polynomial | null {
    const rational: RationalFunction | null = RationalFunction.fromExpr(node);
    if (rational === null || !rational.denominator.isConstant()) {
      return null;
    }
    return rational.numerator;
  }

  /** 实数集去掉有限个点：(-∞, r1) ∪ (r1, r2) ∪ … ∪ (rn, ∞) */
  private domainExcluding(points: number[]): IntervalSet {
    if (points.length === 0) {
      return IntervalSet.all();
    }
    let excluded: IntervalSet = IntervalSet.empty();
    for (let i = 0; i < points.length; i++) {
      excluded = excluded.union(IntervalSet.point(points[i]));
    }
    return excluded.complement();
  }
}
