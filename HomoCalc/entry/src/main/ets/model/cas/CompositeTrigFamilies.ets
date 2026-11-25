/**
 * 复合三角函数的周期族事实（arctan 型族与继承族）。
 *
 * 数值回退对复合函数只能给出采样单调/截距/极值（噪声很大）；这里对可证明的
 * 复合结构给出与原版「周期族」同风格的精确定义：
 *
 * - 外层 sin/cos/tan/cot ∘ 内层 tan(x)：内层在 (πn₁ − π/2, πn₁ + π/2) 上递增且
 *   取遍 ℝ，外层单调分段端点 u 映射回 x = arctan(u) + πn₁，得到双参数族，如
 *   sin(tan(x))：
 *     上升 (arctan(π(4m₁ − 1)/2) + πn₁, arctan(π(4m₁ + 1)/2) + πn₁)
 *     下降 (arctan(π(4m₁ + 1)/2) + πn₁, arctan(π(4m₁ + 3)/2) + πn₁)
 * - 外层 sin/tan ∘ 有界内层（值域 ⊆ [−π/2, π/2]，如 sin(sin(x))）：外层在该区间
 *   上严格递增，单调区间与内层一致（方向不变），直接继承内层分析的单调行。
 *
 * 外层在 u 上无最值时（tan/cot）给出空极值列表以清掉采样噪声。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import {
  AnalysisGridRow,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
} from './Types';
import { analyzeSimpleTrig, familyText } from './TrigAnalysis';
import { innerRangeOf } from './CompositeRangeAnalysis';
import { Interval, IntervalSet } from './IntervalSet';

const HALF_PI: number = Math.PI / 2;

/** 复合族结果：各项为 null 表示该项不适用（保留数值结果） */
export class CompositeTrigFamiliesResult {
  monotone: AnalysisGridRow[] | null = null;
  zeros: string[] | null = null;
  minima: string[] | null = null;
  maxima: string[] | null = null;
}

/** π(a·m₁ + b)/d 文本 */
function mFamily(a: number, b: number, d: number): string {
  return familyText(a, b, d, 'm₁');
}

/** arctan(u 族) + πn₁（内层 tan 的逆映射） */
function arctanShift(uText: string): string {
  return 'arctan(' + uText + ') + πn₁';
}

/** 单调区间行：双参数后缀 m₁, n₁ ∈ ℤ */
function row(left: string, right: string, direction: string): AnalysisGridRow {
  return new AnalysisGridRow('(' + left + ', ' + right + '), m₁, n₁ ∈ ℤ', direction);
}

function isTanOfX(node: ExprNode): boolean {
  return node instanceof FunctionNode && node.name === 'tan'
    && node.argument instanceof VariableNode && node.argument.name === 'x';
}

function withinHalfPi(set: IntervalSet): boolean {
  const intervals: Interval[] = set.getIntervals();
  if (intervals.length === 0) {
    return false;
  }
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    if (!isFinite(iv.low) || !isFinite(iv.high)) {
      return false;
    }
    if (iv.low < -HALF_PI - 1e-9 || iv.high > HALF_PI + 1e-9) {
      return false;
    }
  }
  return true;
}

/**
 * 外层 sin/cos/tan/cot ∘ 内层 tan(x) 的 arctan 型族。
 * u 为外层单调分段的端点（以 m₁ 参数化），x 边界为 arctan(u) + πn₁。
 */
function arctanFamilies(outer: string): CompositeTrigFamiliesResult {
  const result: CompositeTrigFamiliesResult = new CompositeTrigFamiliesResult();
  if (outer === 'sin') {
    result.monotone = [
      row(arctanShift(mFamily(4, -1, 2)), arctanShift(mFamily(4, 1, 2)), MONOTONE_INCREASING),
      row(arctanShift(mFamily(4, 1, 2)), arctanShift(mFamily(4, 3, 2)), MONOTONE_DECREASING),
    ];
    result.zeros = ['x = ' + arctanShift(mFamily(1, 0, 1)) + ', m₁, n₁ ∈ ℤ'];
    result.maxima = ['(' + arctanShift(mFamily(4, 1, 2)) + ', 1), m₁, n₁ ∈ ℤ'];
    result.minima = ['(' + arctanShift(mFamily(4, 3, 2)) + ', −1), m₁, n₁ ∈ ℤ'];
    return result;
  }
  if (outer === 'cos') {
    result.monotone = [
      row(arctanShift(mFamily(2, 0, 1)), arctanShift(mFamily(2, 1, 1)), MONOTONE_DECREASING),
      row(arctanShift(mFamily(2, 1, 1)), arctanShift(mFamily(2, 2, 1)), MONOTONE_INCREASING),
    ];
    result.zeros = ['x = ' + arctanShift(mFamily(2, 1, 2)) + ', m₁, n₁ ∈ ℤ'];
    result.maxima = ['(' + arctanShift(mFamily(2, 0, 1)) + ', 1), m₁, n₁ ∈ ℤ'];
    result.minima = ['(' + arctanShift(mFamily(2, 1, 1)) + ', −1), m₁, n₁ ∈ ℤ'];
    return result;
  }
  if (outer === 'tan') {
    result.monotone = [
      row(arctanShift(mFamily(2, -1, 2)), arctanShift(mFamily(2, 1, 2)), MONOTONE_INCREASING),
    ];
    result.zeros = ['x = ' + arctanShift(mFamily(1, 0, 1)) + ', m₁, n₁ ∈ ℤ'];
    // tan 在 u 上无最值：空列表清掉采样噪声
    result.minima = [];
    result.maxima = [];
    return result;
  }
  // cot：每个 u 分支递减
  result.monotone = [
    row(arctanShift(mFamily(1, 0, 1)), arctanShift(mFamily(1, 1, 1)), MONOTONE_DECREASING),
  ];
  result.zeros = ['x = ' + arctanShift(mFamily(2, 1, 2)) + ', m₁, n₁ ∈ ℤ'];
  result.minima = [];
  result.maxima = [];
  return result;
}

/**
 * 外层在 (−π/2, π/2) 上严格递增（sin/tan）∘ 有界内层：继承内层单调行。
 */
function boundedInnerFamilies(node: FunctionNode): CompositeTrigFamiliesResult | null {
  const range: IntervalSet | null = innerRangeOf(node.argument);
  if (range === null || !withinHalfPi(range)) {
    return null;
  }
  const innerAnalysis = analyzeSimpleTrig(node.argument);
  let rows: AnalysisGridRow[] | null = null;
  let zeros: string[] | null = null;
  if (innerAnalysis !== null && innerAnalysis.overrides !== null) {
    rows = innerAnalysis.overrides.monotoneRows;
    zeros = innerAnalysis.overrides.xIntercepts;
  }
  if (rows === null) {
    const nested: CompositeTrigFamiliesResult | null = analyzeCompositeTrigFamilies(node.argument);
    if (nested !== null) {
      rows = nested.monotone;
      zeros = nested.zeros;
    }
  }
  if (rows === null) {
    return null;
  }
  // 外层零点只在 u = 0；内层值域不含 0 时不能继承零点族
  if (zeros !== null && !range.contains(0)) {
    zeros = null;
  }
  const result: CompositeTrigFamiliesResult = new CompositeTrigFamiliesResult();
  result.monotone = rows;
  result.zeros = zeros;
  return result;
}

/**
 * 复合三角函数的周期族事实；不适用时返回 null（调用方保留数值结果）。
 * 无最值的外层（tan/cot）返回空极值列表，用于清掉采样极值。
 */
export function analyzeCompositeTrigFamilies(node: ExprNode): CompositeTrigFamiliesResult | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'sin' && name !== 'cos' && name !== 'tan' && name !== 'cot') {
    return null;
  }
  if (isTanOfX(node.argument)) {
    return arctanFamilies(name);
  }
  if (name === 'sin' || name === 'tan') {
    return boundedInnerFamilies(node);
  }
  return null;
}