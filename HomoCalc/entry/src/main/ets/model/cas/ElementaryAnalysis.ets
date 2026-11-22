/**
 * 初等函数解析式分析（sqrt / ln / log / exp / abs）。
 *
 * 支持参数形式 x、x + c（c 为有理常数），给出精确的定义域、值域、零点、
 * 极值、渐近线、奇偶性与单调区间；更一般的参数形式仍回退数值分析。
 */

import { ExprNode, BinaryNode, FunctionNode, NumberNode, VariableNode } from './Ast';
import { Rational } from './Rational';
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
} from './Types';

/** 识别 x + c 中的常数 c；裸 x 返回 0，其它形式返回 null */
function affineShift(node: ExprNode): Rational | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? Rational.zero() : null;
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  const leftVariable: boolean = node.left instanceof VariableNode
    && node.left.name === 'x';
  const rightVariable: boolean = node.right instanceof VariableNode
    && node.right.name === 'x';
  if (leftVariable && node.right instanceof NumberNode) {
    if (node.operator === '+') {
      return node.right.value;
    }
    if (node.operator === '-') {
      return node.right.value.negate();
    }
    return null;
  }
  if (rightVariable && node.left instanceof NumberNode && node.operator === '+') {
    return node.left.value;
  }
  return null;
}

function positiveHalfLine(closedAtZero: boolean): IntervalSet {
  return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, closedAtZero, false)]);
}

/** sqrt/ln/log/exp/abs 的参数形式分析；不匹配返回 null */
export function analyzeElementary(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'sqrt' && name !== 'ln' && name !== 'log' && name !== 'exp' && name !== 'abs') {
    return null;
  }
  const shift: Rational | null = affineShift(node.argument);
  if (shift === null) {
    return null;
  }
  const offset: number = shift.toNumber();
  const lower: number = offset === 0 ? 0 : -offset;

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  if (name === 'sqrt') {
    data.domain = new IntervalSet([new Interval(lower, Number.POSITIVE_INFINITY, true, false)]);
    data.range = positiveHalfLine(true);
    data.xIntercepts = [lower];
    data.minima = [new AnalysisPoint(lower, 0)];
    data.parity = PARITY_NEITHER;
    if (offset >= 0) {
      data.yIntercept = Math.sqrt(offset);
    } else {
      overrides.yIntercepts = [];
    }
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(lower, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'ln' || name === 'log') {
    data.domain = new IntervalSet([new Interval(lower, Number.POSITIVE_INFINITY, false, false)]);
    data.range = IntervalSet.all();
    data.xIntercepts = [1 - offset];
    data.verticalAsymptotes = [lower];
    data.parity = PARITY_NEITHER;
    if (offset > 0) {
      data.yIntercept = Math.log(offset);
    } else {
      overrides.yIntercepts = [];
    }
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(lower, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'exp') {
    data.domain = IntervalSet.all();
    data.range = positiveHalfLine(false);
    data.yIntercept = Math.exp(offset);
    data.horizontalAsymptotes = [0];
    data.parity = PARITY_NEITHER;
    overrides.xIntercepts = [];
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  // abs
  data.domain = IntervalSet.all();
  data.range = positiveHalfLine(true);
  data.xIntercepts = [lower];
  data.yIntercept = Math.abs(offset);
  data.minima = [new AnalysisPoint(lower, 0)];
  data.parity = offset === 0 ? PARITY_EVEN : PARITY_NEITHER;
  const rows: MonotoneIntervalData[] = [];
  rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, lower, MONOTONE_DECREASING));
  rows.push(new MonotoneIntervalData(lower, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
  data.monotone = rows;
  return data;
}
