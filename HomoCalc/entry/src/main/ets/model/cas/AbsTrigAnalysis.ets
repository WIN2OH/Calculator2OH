/**
 * |sin x| / |cos x| / |tan x| / |cot x| / |sec x| / |csc x| 的精确分析。
 *
 * 数值兜底对 abs(sin(x)) 只能给出 8 个采样极值点与带误差的值域；绝对值把
 * 负半周期折到正半轴，周期减半、极值变成 0 与 1（或 1 与 +∞），这些都是
 * 可直接写出的周期族。这里只接管裸 x 的参数形式（abs(sin(2x)) 等仍走采样），
 * 由 FallbackEnrichment 在数值结果之后调用。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  PARITY_EVEN,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

/** 一族绝对值三角函数的固定文本与区间 */
class AbsTrigSpec {
  readonly domain: string;
  readonly verticals: string[];
  readonly zeros: string[];
  readonly minima: string[];
  readonly maxima: string[];
  readonly rows: AnalysisGridRow[];
  readonly rangeLow: number;
  readonly rangeLowClosed: boolean;
  readonly rangeHigh: number;
  readonly rangeHighClosed: boolean;
  readonly yIntercepts: string[];
  readonly yInterceptValue: number | null;

  constructor(domain: string, verticals: string[], zeros: string[], minima: string[], maxima: string[],
    rows: AnalysisGridRow[], rangeLow: number, rangeLowClosed: boolean,
    rangeHigh: number, rangeHighClosed: boolean, yIntercepts: string[], yInterceptValue: number | null) {
    this.domain = domain;
    this.verticals = verticals;
    this.zeros = zeros;
    this.minima = minima;
    this.maxima = maxima;
    this.rows = rows;
    this.rangeLow = rangeLow;
    this.rangeLowClosed = rangeLowClosed;
    this.rangeHigh = rangeHigh;
    this.rangeHighClosed = rangeHighClosed;
    this.yIntercepts = yIntercepts;
    this.yInterceptValue = yInterceptValue;
  }
}

function row(interval: string, direction: string): AnalysisGridRow {
  return new AnalysisGridRow(interval, direction);
}

const INFINITY: number = Number.POSITIVE_INFINITY;

/** 每族：零点/极值/单调区间都是周期 π 的族（绝对值把负半周期折上来） */
function specOf(name: string): AbsTrigSpec | null {
  if (name === 'sin') {
    return new AbsTrigSpec('x ∈ ℝ', [], ['x = πn₁, n₁ ∈ ℤ'],
      ['(πn₁, 0), n₁ ∈ ℤ'], ['(π/2 + πn₁, 1), n₁ ∈ ℤ'],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
      ],
      0, true, 1, true, ['y = 0'], 0);
  }
  if (name === 'cos') {
    return new AbsTrigSpec('x ∈ ℝ', [], ['x = π/2 + πn₁, n₁ ∈ ℤ'],
      ['(π/2 + πn₁, 0), n₁ ∈ ℤ'], ['(πn₁, 1), n₁ ∈ ℤ'],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
      ],
      0, true, 1, true, ['y = 1'], 1);
  }
  if (name === 'tan') {
    return new AbsTrigSpec('x ≠ π/2 + πn₁, n₁ ∈ ℤ', ['x = π/2 + πn₁, n₁ ∈ ℤ'],
      ['x = πn₁, n₁ ∈ ℤ'], ['(πn₁, 0), n₁ ∈ ℤ'], [],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
      ],
      0, true, INFINITY, false, ['y = 0'], 0);
  }
  if (name === 'cot') {
    return new AbsTrigSpec('x ≠ πn₁, n₁ ∈ ℤ', ['x = πn₁, n₁ ∈ ℤ'],
      ['x = π/2 + πn₁, n₁ ∈ ℤ'], ['(π/2 + πn₁, 0), n₁ ∈ ℤ'], [],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
      ],
      0, true, INFINITY, false, [], null);
  }
  if (name === 'sec') {
    return new AbsTrigSpec('x ≠ π/2 + πn₁, n₁ ∈ ℤ', ['x = π/2 + πn₁, n₁ ∈ ℤ'],
      [], ['(πn₁, 1), n₁ ∈ ℤ'], [],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
      ],
      1, true, INFINITY, false, ['y = 1'], 1);
  }
  if (name === 'csc') {
    return new AbsTrigSpec('x ≠ πn₁, n₁ ∈ ℤ', ['x = πn₁, n₁ ∈ ℤ'],
      [], ['(π/2 + πn₁, 1), n₁ ∈ ℤ'], [],
      [
        row('(πn₁, π/2 + πn₁), n₁ ∈ ℤ', MONOTONE_DECREASING),
        row('(π/2 + πn₁, π + πn₁), n₁ ∈ ℤ', MONOTONE_INCREASING),
      ],
      1, true, INFINITY, false, [], null);
  }
  return null;
}

/** |trig(x)| 的精确分析；不匹配返回 null */
export function analyzeAbsTrig(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode) || node.name !== 'abs') {
    return null;
  }
  const inner: ExprNode = node.argument;
  if (!(inner instanceof FunctionNode)) {
    return null;
  }
  // 只接管裸 x：abs(sin(2x)) 的族文本需要按斜率重排，暂交给采样
  if (!(inner.argument instanceof VariableNode) || inner.argument.name !== 'x') {
    return null;
  }
  const spec: AbsTrigSpec | null = specOf(inner.name);
  if (spec === null) {
    return null;
  }
  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.parity = PARITY_EVEN;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.range = new IntervalSet([
    new Interval(spec.rangeLow, spec.rangeHigh, spec.rangeLowClosed, spec.rangeHighClosed),
  ]);
  data.yIntercept = spec.yInterceptValue;
  data.domain = spec.verticals.length > 0 ? null : IntervalSet.all();
  overrides.domain = spec.domain;
  overrides.range = '';
  overrides.xIntercepts = spec.zeros;
  overrides.yIntercepts = spec.yIntercepts;
  overrides.minima = spec.minima;
  overrides.maxima = spec.maxima;
  overrides.inflections = [];
  overrides.verticalAsymptotes = spec.verticals;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.monotoneRows = spec.rows;
  overrides.periodicity = 'π';
  return data;
}
