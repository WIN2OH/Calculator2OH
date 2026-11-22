/**
 * 基础三角函数的解析式分析。
 *
 * 覆盖 sin(x)、cos(x)、tan(x)：给出原版风格的周期族文本（n₁ ∈ ℤ），
 * 以及精确的定义域、值域、奇偶性、周期、零点、极值、拐点、渐近线与单调区间。
 * 其他参数形式（sin(2x)、sin(x+π/6) 等）仍回退数值分析。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import { IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  PARITY_EVEN,
  PARITY_ODD,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

/** 裸函数形式 sin(x)/cos(x)/tan(x) 的符号分析；不匹配返回 null */
export function analyzeSimpleTrig(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  if (!(node.argument instanceof VariableNode) || node.argument.name !== 'x') {
    return null;
  }
  const name: string = node.name;
  if (name !== 'sin' && name !== 'cos' && name !== 'tan') {
    return null;
  }

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.parity = name === 'cos' ? PARITY_EVEN : PARITY_ODD;
  data.yIntercept = name === 'cos' ? 1 : 0;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  if (name === 'tan') {
    data.domain = null; // 周期型排除点无法用有限区间并集表达
    data.range = IntervalSet.all();
    overrides.domain = 'x ≠ π/2 + πn₁, n₁ ∈ ℤ';
    overrides.range = 'y ∈ ℝ';
    overrides.xIntercepts = ['x = πn₁, n₁ ∈ ℤ'];
    overrides.yIntercepts = ['y = 0'];
    overrides.minima = [];
    overrides.maxima = [];
    overrides.inflections = ['(πn₁, 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = π/2 + πn₁, n₁ ∈ ℤ'];
    const rows: AnalysisGridRow[] = [];
    rows.push(new AnalysisGridRow('(πn₁ − π/2, πn₁ + π/2), n₁ ∈ ℤ', MONOTONE_INCREASING));
    overrides.monotoneRows = rows;
    overrides.periodicity = 'π';
    return data;
  }

  data.domain = IntervalSet.all();
  data.range = IntervalSet.closed(-1, 1);
  overrides.domain = 'x ∈ ℝ';
  overrides.range = 'y ∈ [-1, 1]';
  overrides.yIntercepts = [name === 'cos' ? 'y = 1' : 'y = 0'];
  overrides.verticalAsymptotes = [];
  overrides.periodicity = '2π';

  const minima: string[] = [];
  const maxima: string[] = [];
  const rows: AnalysisGridRow[] = [];
  if (name === 'sin') {
    minima.push('(2πn₁ + 3π/2, −1), n₁ ∈ ℤ');
    maxima.push('(2πn₁ + π/2, 1), n₁ ∈ ℤ');
    overrides.xIntercepts = ['x = πn₁, n₁ ∈ ℤ'];
    overrides.inflections = ['(πn₁, 0), n₁ ∈ ℤ'];
    // 原版顺序：下降段在上升段之前
    rows.push(new AnalysisGridRow('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + 3π/2, 2πn₁ + 5π/2), n₁ ∈ ℤ', MONOTONE_INCREASING));
  } else {
    minima.push('(2πn₁ + π, −1), n₁ ∈ ℤ');
    maxima.push('(2πn₁, 1), n₁ ∈ ℤ');
    overrides.xIntercepts = ['x = π/2 + πn₁, n₁ ∈ ℤ'];
    overrides.inflections = ['(πn₁ + π/2, 0), n₁ ∈ ℤ'];
    rows.push(new AnalysisGridRow('(2πn₁, 2πn₁ + π), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + π, 2πn₁ + 2π), n₁ ∈ ℤ', MONOTONE_INCREASING));
  }
  overrides.minima = minima;
  overrides.maxima = maxima;
  overrides.monotoneRows = rows;
  return data;
}
