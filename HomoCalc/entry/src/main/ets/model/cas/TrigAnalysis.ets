/**
 * 基础三角函数的解析式分析。
 *
 * 覆盖 sin(kx)、cos(kx)、tan(kx)（k 为正整数）：
 * 给出原版风格的周期族文本（n₁ ∈ ℤ）、精确定义域/值域/奇偶性/周期、
 * 零点、极值、拐点、渐近线与单调区间。k=1 的文本与原版逐字对齐；
 * k>1 使用等价的分数形式（如 π(4n₁ + 1)/(2k)）。其它参数形式回退数值分析。
 */

import { ExprNode, BinaryNode, FunctionNode, NumberNode, VariableNode } from './Ast';
import { Interval, IntervalSet } from './IntervalSet';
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

const MAX_TRIG_SLOPE: number = 12;

function gcd(left: number, right: number): number {
  let a: number = Math.abs(left);
  let b: number = Math.abs(right);
  while (b !== 0) {
    const remainder: number = a % b;
    a = b;
    b = remainder;
  }
  return a;
}

/** 识别 k·x 形式的斜率；不是正整数倍则返回 null */
function linearSlope(node: ExprNode): number | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? 1 : null;
  }
  if (!(node instanceof BinaryNode) || node.operator !== '*') {
    return null;
  }
  let numberNode: NumberNode | null = null;
  if (node.left instanceof NumberNode && node.right instanceof VariableNode
    && node.right.name === 'x') {
    numberNode = node.left;
  } else if (node.right instanceof NumberNode && node.left instanceof VariableNode
    && node.left.name === 'x') {
    numberNode = node.right;
  }
  if (numberNode === null || !numberNode.value.isInteger()) {
    return null;
  }
  const slope: number = Number(numberNode.value.numerator);
  if (!isFinite(slope) || slope < 1 || slope > MAX_TRIG_SLOPE) {
    return null;
  }
  return slope;
}

/** π(an₁ + b)/d 的文本；自动约分并省略不必要的括号 */
function familyText(a: number, b: number, d: number): string {
  let numeratorA: number = a;
  let numeratorB: number = b;
  let denominator: number = d;
  let divisor: number = gcd(gcd(numeratorA, numeratorB), denominator);
  if (divisor === 0) {
    divisor = 1;
  }
  numeratorA /= divisor;
  numeratorB /= divisor;
  denominator /= divisor;
  if (numeratorA === 1 && numeratorB === 0) {
    return denominator === 1 ? 'πn₁' : 'πn₁/' + denominator.toString();
  }
  let expression: string;
  if (numeratorA === 0) {
    expression = numeratorB.toString();
  } else {
    expression = numeratorA === 1 ? 'n₁' : numeratorA.toString() + 'n₁';
    if (numeratorB > 0) {
      expression += ' + ' + numeratorB.toString();
    } else if (numeratorB < 0) {
      expression += ' − ' + Math.abs(numeratorB).toString();
    }
  }
  if (denominator === 1) {
    if (numeratorA !== 0 && numeratorB === 0) {
      return expression === 'n₁' ? 'πn₁' : numeratorA.toString() + 'πn₁';
    }
    return 'π(' + expression + ')';
  }
  return 'π(' + expression + ')/' + denominator.toString();
}

function periodText(slope: number, tan: boolean): string {
  let numerator: number = tan ? 1 : 2;
  let denominator: number = slope;
  const divisor: number = gcd(numerator, denominator);
  numerator /= divisor;
  denominator /= divisor;
  if (numerator === 1 && denominator === 1) {
    return 'π';
  }
  if (denominator === 1) {
    return numerator.toString() + 'π';
  }
  if (numerator === 1) {
    return 'π/' + denominator.toString();
  }
  return numerator.toString() + 'π/' + denominator.toString();
}

function pointText(xText: string, yText: string): string {
  return '(' + xText + ', ' + yText + '), n₁ ∈ ℤ';
}

/** 斜率 k>1 时的周期族数据 */
function buildScaled(name: string, slope: number, data: GraphAnalysisData,
  overrides: AnalysisTextOverrides): void {
  const period: string = periodText(slope, name === 'tan');
  overrides.periodicity = period;
  overrides.domain = name === 'tan'
    ? 'x ≠ ' + familyText(2, 1, 2 * slope) + ', n₁ ∈ ℤ'
    : 'x ∈ ℝ';
  overrides.range = name === 'tan' ? 'y ∈ ℝ' : 'y ∈ [-1, 1]';
  overrides.yIntercepts = [name === 'cos' ? 'y = 1' : 'y = 0'];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  if (name === 'sin') {
    overrides.xIntercepts = ['x = ' + familyText(1, 0, slope) + ', n₁ ∈ ℤ'];
    overrides.minima = [pointText(familyText(4, 3, 2 * slope), '−1')];
    overrides.maxima = [pointText(familyText(4, 1, 2 * slope), '1')];
    overrides.inflections = [pointText(familyText(1, 0, slope), '0')];
    overrides.verticalAsymptotes = [];
    const rows: AnalysisGridRow[] = [];
    rows.push(new AnalysisGridRow('(' + familyText(4, 1, 2 * slope) + ', '
      + familyText(4, 3, 2 * slope) + '), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(' + familyText(4, 3, 2 * slope) + ', '
      + familyText(4, 5, 2 * slope) + '), n₁ ∈ ℤ', MONOTONE_INCREASING));
    overrides.monotoneRows = rows;
    return;
  }

  if (name === 'cos') {
    overrides.xIntercepts = ['x = ' + familyText(2, 1, 2 * slope) + ', n₁ ∈ ℤ'];
    overrides.minima = [pointText(familyText(2, 1, slope), '−1')];
    overrides.maxima = [pointText(familyText(2, 0, slope), '1')];
    overrides.inflections = [pointText(familyText(2, 1, 2 * slope), '0')];
    overrides.verticalAsymptotes = [];
    const rows: AnalysisGridRow[] = [];
    rows.push(new AnalysisGridRow('(' + familyText(2, 0, slope) + ', '
      + familyText(2, 1, slope) + '), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(' + familyText(2, 1, slope) + ', '
      + familyText(2, 2, slope) + '), n₁ ∈ ℤ', MONOTONE_INCREASING));
    overrides.monotoneRows = rows;
    return;
  }

  // tan
  overrides.xIntercepts = ['x = ' + familyText(1, 0, slope) + ', n₁ ∈ ℤ'];
  overrides.minima = [];
  overrides.maxima = [];
  overrides.inflections = [pointText(familyText(1, 0, slope), '0')];
  overrides.verticalAsymptotes = ['x = ' + familyText(2, 1, 2 * slope) + ', n₁ ∈ ℤ'];
  const rows: AnalysisGridRow[] = [];
  rows.push(new AnalysisGridRow('(' + familyText(2, -1, 2 * slope) + ', '
    + familyText(2, 1, 2 * slope) + '), n₁ ∈ ℤ', MONOTONE_INCREASING));
  overrides.monotoneRows = rows;
}

/** sec/csc/cot 的周期族数据（裸 x） */
function buildReciprocal(name: string, data: GraphAnalysisData, overrides: AnalysisTextOverrides): void {
  data.domain = null;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.verticalAsymptotes = [];
  if (name === 'sec') {
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    data.yIntercept = 1;
    data.parity = PARITY_EVEN;
    overrides.domain = 'x ≠ π/2 + πn₁, n₁ ∈ ℤ';
    overrides.range = 'y ∈ (-∞, -1] ∪ [1, ∞)';
    overrides.xIntercepts = [];
    overrides.yIntercepts = ['y = 1'];
    overrides.minima = ['(2πn₁, 1), n₁ ∈ ℤ'];
    overrides.maxima = ['(2πn₁ + π, −1), n₁ ∈ ℤ'];
    overrides.inflections = [];
    overrides.verticalAsymptotes = ['x = π/2 + πn₁, n₁ ∈ ℤ'];
    const rows: AnalysisGridRow[] = [];
    rows.push(new AnalysisGridRow('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ', MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + π/2, 2πn₁ + π), n₁ ∈ ℤ', MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + π, 2πn₁ + 3π/2), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + 3π/2, 2πn₁ + 2π), n₁ ∈ ℤ', MONOTONE_DECREASING));
    overrides.monotoneRows = rows;
    overrides.periodicity = '2π';
    return;
  }
  if (name === 'csc') {
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    data.parity = PARITY_ODD;
    overrides.domain = 'x ≠ πn₁, n₁ ∈ ℤ';
    overrides.range = 'y ∈ (-∞, -1] ∪ [1, ∞)';
    overrides.xIntercepts = [];
    overrides.yIntercepts = [];
    overrides.minima = ['(2πn₁ + 3π/2, −1), n₁ ∈ ℤ'];
    overrides.maxima = ['(2πn₁ + π/2, 1), n₁ ∈ ℤ'];
    overrides.inflections = [];
    overrides.verticalAsymptotes = ['x = πn₁, n₁ ∈ ℤ'];
    const rows: AnalysisGridRow[] = [];
    rows.push(new AnalysisGridRow('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ', MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + π/2, 2πn₁ + π), n₁ ∈ ℤ', MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + π, 2πn₁ + 3π/2), n₁ ∈ ℤ', MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow('(2πn₁ + 3π/2, 2πn₁ + 2π), n₁ ∈ ℤ', MONOTONE_DECREASING));
    overrides.monotoneRows = rows;
    overrides.periodicity = '2π';
    return;
  }
  // cot
  data.range = IntervalSet.all();
  data.parity = PARITY_ODD;
  overrides.domain = 'x ≠ πn₁, n₁ ∈ ℤ';
  overrides.range = 'y ∈ ℝ';
  overrides.xIntercepts = ['x = π/2 + πn₁, n₁ ∈ ℤ'];
  overrides.yIntercepts = [];
  overrides.minima = [];
  overrides.maxima = [];
  overrides.inflections = ['(π/2 + πn₁, 0), n₁ ∈ ℤ'];
  overrides.verticalAsymptotes = ['x = πn₁, n₁ ∈ ℤ'];
  const rows: AnalysisGridRow[] = [];
  rows.push(new AnalysisGridRow('(πn₁, πn₁ + π), n₁ ∈ ℤ', MONOTONE_DECREASING));
  overrides.monotoneRows = rows;
  overrides.periodicity = 'π';
}

/** 三角函数解析式分析；不匹配返回 null */
export function analyzeSimpleTrig(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'sin' && name !== 'cos' && name !== 'tan'
    && name !== 'sec' && name !== 'csc' && name !== 'cot') {
    return null;
  }
  const slope: number | null = linearSlope(node.argument);
  if (slope === null) {
    return null;
  }

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;

  if (name === 'sec' || name === 'csc' || name === 'cot') {
    if (slope !== 1) {
      return null;
    }
    buildReciprocal(name, data, overrides);
    return data;
  }

  data.parity = name === 'cos' ? PARITY_EVEN : PARITY_ODD;
  data.yIntercept = name === 'cos' ? 1 : 0;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  if (slope > 1) {
    buildScaled(name, slope, data, overrides);
    if (name === 'tan') {
      data.domain = null;
      data.range = IntervalSet.all();
    } else {
      data.domain = IntervalSet.all();
      data.range = IntervalSet.closed(-1, 1);
    }
    return data;
  }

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
