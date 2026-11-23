/**
 * 复合 ln/log/exp 分析（P1 复合参数扩展）。
 *
 * 覆盖两类常见复合：
 *   - ln(g)/log(g)/exp(g)，g 为裸 sin(x) 或 cos(x)（仅弧度制）；
 *   - ln(|x|)/log(|x|)/exp(|x|)。
 * 周期族文本使用 n₁ ∈ ℤ；其它复合形式返回 null，由数值 provider 兜底。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisPoint,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
  MONOTONE_STATUS_OK,
  PARITY_EVEN,
  PARITY_NEITHER,
} from './Types';

function baseData(): GraphAnalysisData {
  const data: GraphAnalysisData = new GraphAnalysisData();
  data.overrides = new AnalysisTextOverrides();
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];
  data.monotoneStatus = MONOTONE_STATUS_OK;
  return data;
}

function addMonotone(data: GraphAnalysisData, low: number, high: number, direction: string): void {
  data.monotone.push(new MonotoneIntervalData(low, high, direction));
}

function absLog(node: ExprNode, outer: string): GraphAnalysisData | null {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = new IntervalSet([
    new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
    new Interval(0, Number.POSITIVE_INFINITY, false, false),
  ]);
  overrides.domain = 'x ≠ 0';
  data.parity = PARITY_EVEN;
  data.verticalAsymptotes = [0];
  overrides.verticalAsymptotes = ['x = 0'];
  addMonotone(data, Number.NEGATIVE_INFINITY, 0, MONOTONE_DECREASING);
  addMonotone(data, 0, Number.POSITIVE_INFINITY, MONOTONE_INCREASING);

  if (outer === 'ln' || outer === 'log') {
    data.range = IntervalSet.all();
    overrides.range = 'ℝ';
    data.xIntercepts = [-1, 1];
    overrides.xIntercepts = ['x = −1', 'x = 1'];
    overrides.yIntercepts = [];
  } else {
    data.range = new IntervalSet([
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    overrides.range = '[1, ∞)';
    data.yIntercept = 1;
    overrides.yIntercepts = ['y = 1'];
    data.minima.push(new AnalysisPoint(0, 1));
  }
  return data;
}

function trigLog(node: ExprNode, inner: string, outer: string): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.range = new IntervalSet([
    new Interval(Number.NEGATIVE_INFINITY, 0, false, true),
  ]);
  overrides.range = '(-∞, 0]';
  overrides.minima = [];
  overrides.inflections = [];
  overrides.periodicity = '2π';
  data.monotoneStatus = MONOTONE_STATUS_OK;

  if (inner === 'sin') {
    data.parity = PARITY_NEITHER;
    overrides.domain = '2πn₁ < x < 2πn₁ + π, n₁ ∈ ℤ';
    overrides.xIntercepts = ['x = π/2 + 2πn₁, n₁ ∈ ℤ'];
    overrides.yIntercepts = [];
    overrides.maxima = ['(π/2 + 2πn₁, 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = πn₁, n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(2πn₁ + π/2, 2πn₁ + π), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    data.parity = PARITY_EVEN;
    overrides.domain = '2πn₁ − π/2 < x < 2πn₁ + π/2, n₁ ∈ ℤ';
    overrides.xIntercepts = ['x = 2πn₁, n₁ ∈ ℤ'];
    overrides.yIntercepts = ['y = 0'];
    overrides.maxima = ['(2πn₁, 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = π/2 + πn₁, n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(2πn₁ − π/2, 2πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  }

  if (outer === 'log') {
    // 底数 10 只改变中间值，0/极值不变
    overrides.range = '(-∞, 0]';
  }
  return data;
}

/** ln/log/exp 的 sin/cos/abs 复合；不匹配返回 null */
export function analyzeCompositeLogExp(node: ExprNode, trigUnit: string): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const outer: string = node.name;
  if (outer !== 'ln' && outer !== 'log' && outer !== 'exp') {
    return null;
  }
  if (node.argument instanceof FunctionNode && node.argument.name === 'abs'
    && node.argument.argument instanceof VariableNode) {
    return absLog(node, outer);
  }
  if (outer === 'exp' || trigUnit !== 'rad') {
    return null;
  }
  if (!(node.argument instanceof FunctionNode)
    || (node.argument.name !== 'sin' && node.argument.name !== 'cos')
    || !(node.argument.argument instanceof VariableNode)) {
    return null;
  }
  return trigLog(node, node.argument.name, outer);
}
