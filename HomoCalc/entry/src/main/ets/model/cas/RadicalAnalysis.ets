/**
 * 二次根式 sqrt(a x² + b x + c) 的解析式分析。
 *
 * 由判别式与顶点给出精确的定义域、值域、零点、极值、单调区间与奇偶性；
 * 一次/平移参数由 ElementaryAnalysis 处理，更高次或非多项式参数回退数值分析。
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

function polynomialArgument(node: ExprNode): Polynomial | null {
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

function buildResult(): GraphAnalysisData {
  const data: GraphAnalysisData = new GraphAnalysisData();
  data.overrides = new AnalysisTextOverrides();
  data.monotoneStatus = MONOTONE_STATUS_OK;
  return data;
}

/** 归一化 -0，避免面板/测试出现 -0 */
function normalizeZero(value: number): number {
  return value === 0 ? 0 : value;
}

/** sqrt(ax²+bx+c) 的零点同样用求根公式精确排版（x = −√2、±1 …） */
function applyExactZeros(polynomial: Polynomial, zeros: number[],
  overrides: AnalysisTextOverrides): void {
  const texts: string[] | null = exactZeroTextsFor(polynomial, zeros);
  if (texts !== null) {
    overrides.xIntercepts = texts;
  }
}

/** sqrt(二次多项式) 的符号分析；不匹配返回 null */
export function analyzeQuadraticRadical(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode) || node.name !== 'sqrt') {
    return null;
  }
  const polynomial: Polynomial | null = polynomialArgument(node.argument);
  if (polynomial === null || polynomial.degree() !== 2) {
    return null;
  }
  const a: Rational = polynomial.coefficient(2);
  const b: Rational = polynomial.coefficient(1);
  const c: Rational = polynomial.coefficient(0);
  const A: number = a.toNumber();
  const B: number = b.toNumber();
  const C: number = c.toNumber();
  if (A === 0 || !isFinite(A) || !isFinite(B) || !isFinite(C)) {
    return null;
  }
  const discriminant: Rational = b.multiply(b)
    .subtract(new Rational(4n).multiply(a).multiply(c));
  const vertexX: number = normalizeZero(-B / (2 * A));
  const vertexY: number = A * vertexX * vertexX + B * vertexX + C;
  const even: boolean = b.isZero();

  const data: GraphAnalysisData = buildResult();
  const overrides = data.overrides;
  if (overrides === null) {
    return null;
  }

  if (discriminant.isNegative()) {
    if (A < 0) {
      // 被开方式恒负：定义域为空
      data.domain = IntervalSet.empty();
      data.range = IntervalSet.empty();
      data.parity = PARITY_NEITHER;
      overrides.xIntercepts = [];
      overrides.yIntercepts = [];
      data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
      return data;
    }
    const minimum: number = Math.sqrt(Math.max(0, vertexY));
    data.domain = IntervalSet.all();
    data.range = new IntervalSet([
      new Interval(minimum, Number.POSITIVE_INFINITY, true, false),
    ]);
    data.minima = [new AnalysisPoint(vertexX, minimum)];
    data.parity = even ? PARITY_EVEN : PARITY_NEITHER;
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, vertexX, MONOTONE_DECREASING));
    rows.push(new MonotoneIntervalData(vertexX, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    if (C >= 0) {
      data.yIntercept = Math.sqrt(C);
    } else {
      overrides.yIntercepts = [];
    }
    if (data.yIntercept === null) {
      overrides.yIntercepts = [];
    }
    data.xIntercepts = [];
    overrides.xIntercepts = [];
    return data;
  }

  if (discriminant.isZero()) {
    const root: number = normalizeZero(-B / (2 * A));
    if (A < 0) {
      // 只在顶点处有定义
      data.domain = IntervalSet.point(root);
      data.range = IntervalSet.point(0);
      data.xIntercepts = [root];
      applyExactZeros(polynomial, data.xIntercepts, overrides);
      if (root === 0) {
        data.yIntercept = 0;
      } else {
        overrides.yIntercepts = [];
      }
      data.parity = even ? PARITY_EVEN : PARITY_NEITHER;
      data.monotoneStatus = MONOTONE_STATUS_UNKNOWN;
      return data;
    }
    data.domain = IntervalSet.all();
    data.range = new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, true, false)]);
    data.xIntercepts = [root];
      applyExactZeros(polynomial, data.xIntercepts, overrides);
    data.yIntercept = C >= 0 ? Math.sqrt(C) : null;
    if (data.yIntercept === null) {
      overrides.yIntercepts = [];
    }
    data.minima = [new AnalysisPoint(root, 0)];
    data.parity = even ? PARITY_EVEN : PARITY_NEITHER;
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, root, MONOTONE_DECREASING));
    rows.push(new MonotoneIntervalData(root, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  const squareRoot: number = Math.sqrt(discriminant.toNumber());
  const root1: number = normalizeZero((-B - squareRoot) / (2 * A));
  const root2: number = normalizeZero((-B + squareRoot) / (2 * A));
  const lower: number = Math.min(root1, root2);
  const upper: number = Math.max(root1, root2);

  if (A > 0) {
    data.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, lower, false, true),
      new Interval(upper, Number.POSITIVE_INFINITY, true, false),
    ]);
    data.range = new IntervalSet([
      new Interval(0, Number.POSITIVE_INFINITY, true, false),
    ]);
    data.xIntercepts = [lower, upper];
    data.minima = [new AnalysisPoint(lower, 0), new AnalysisPoint(upper, 0)];
    data.parity = even ? PARITY_EVEN : PARITY_NEITHER;
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, lower, MONOTONE_DECREASING));
    rows.push(new MonotoneIntervalData(upper, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
  } else {
    data.domain = new IntervalSet([new Interval(lower, upper, true, true)]);
    const maximum: number = Math.sqrt(Math.max(0, vertexY));
    data.range = new IntervalSet([new Interval(0, maximum, true, true)]);
    data.xIntercepts = [lower, upper];
    data.maxima = [new AnalysisPoint(vertexX, maximum)];
    data.minima = [new AnalysisPoint(lower, 0), new AnalysisPoint(upper, 0)];
    data.parity = even ? PARITY_EVEN : PARITY_NEITHER;
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(lower, vertexX, MONOTONE_INCREASING));
    rows.push(new MonotoneIntervalData(vertexX, upper, MONOTONE_DECREASING));
    data.monotone = rows;
  }
  applyExactZeros(polynomial, data.xIntercepts, overrides);
  if (data.domain.contains(0) && C >= 0) {
    data.yIntercept = Math.sqrt(C);
  } else {
    overrides.yIntercepts = [];
  }
  return data;
}
