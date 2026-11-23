/**
 * 复合 ln/log/exp 分析（P1 复合参数扩展）。
 *
 * 覆盖两类常见复合：
 *   - ln(g)/log(g)/exp(g)，g 为裸 sin(x) 或 cos(x)（仅弧度制）；
 *   - ln(|x|)/log(|x|)/exp(|x|)。
 * 周期族文本使用 n₁ ∈ ℤ；其它复合形式返回 null，由数值 provider 兜底。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import { Rational } from './Rational';
import { parseAffine } from './AffineParameter';
import { familyText } from './TrigAnalysis';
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

/** 有理数 → 面板文本（− 号、分数按 a/b） */
function rationalText(value: Rational): string {
  const text: string = value.toString();
  if (text.startsWith('-')) {
    return '−' + text.slice(1);
  }
  return text;
}

/** 有理数列表 → 升序去重数值 */
function rationalRoots(first: Rational, second: Rational): number[] {
  const a: number = first.toNumber();
  const b: number = second.toNumber();
  const roots: number[] = [];
  if (isFinite(a)) {
    roots.push(a);
  }
  if (isFinite(b)) {
    roots.push(b);
  }
  roots.sort((left: number, right: number) => left - right);
  return roots;
}

/**
 * abs(kx+c) 的 ln/log/exp：精确仿射变换。
 * kink 在 x₀ = −c/k；|kx+c|=1 的零点为 x = (±1−c)/k（ln/log 相同）。
 * k<0 时单调方向反转；仅 c=0 时为偶函数。
 */
function absLog(outer: string, innerArg: ExprNode): GraphAnalysisData | null {
  const affine = parseAffine(innerArg);
  if (affine === null) {
    return null;
  }
  const kNum: number = affine.slope.toNumber();
  if (!isFinite(kNum) || Math.abs(kNum) > 12) {
    return null;
  }
  const kink: Rational = affine.offset.negate().divide(affine.slope);
  const kinkText: string = rationalText(kink);
  const isBareX: boolean = affine.offset.isZero() && affine.slope.equals(Rational.one());
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  const inc: string = kNum > 0 ? MONOTONE_INCREASING : MONOTONE_DECREASING;
  const dec: string = kNum > 0 ? MONOTONE_DECREASING : MONOTONE_INCREASING;

  data.parity = isBareX ? PARITY_EVEN : PARITY_NEITHER;
  addMonotone(data, Number.NEGATIVE_INFINITY, kink.toNumber(), dec);
  addMonotone(data, kink.toNumber(), Number.POSITIVE_INFINITY, inc);
  overrides.monotoneRows = [
    new AnalysisGridRow('(−∞, ' + kinkText + ')', dec),
    new AnalysisGridRow('(' + kinkText + ', ∞)', inc),
  ];

  if (outer === 'ln' || outer === 'log') {
    data.range = IntervalSet.all();
    overrides.range = 'ℝ';
    data.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, kink.toNumber(), false, false),
      new Interval(kink.toNumber(), Number.POSITIVE_INFINITY, false, false),
    ]);
    overrides.domain = 'x ≠ ' + kinkText;
    data.verticalAsymptotes = [kink.toNumber()];
    overrides.verticalAsymptotes = ['x = ' + kinkText];
    // |kx+c| = 1 → x = (1−c)/k 或 x = (−1−c)/k
    const plus: Rational = Rational.one().subtract(affine.offset).divide(affine.slope);
    const minus: Rational = Rational.one().negate().subtract(affine.offset).divide(affine.slope);
    data.xIntercepts = rationalRoots(minus, plus);
    overrides.xIntercepts = ['x = ' + rationalText(minus), 'x = ' + rationalText(plus)];
    data.yIntercept = null;
    overrides.yIntercepts = [];
  } else {
    // exp(|kx+c|)：值域 [1, ∞)，极小 (x₀, 1)；无零点
    data.range = new IntervalSet([
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    overrides.range = '[1, ∞)';
    data.domain = IntervalSet.all();
    data.yIntercept = Math.exp(affine.offset.toNumber());
    data.minima.push(new AnalysisPoint(kink.toNumber(), 1));
    overrides.minima = ['(' + kinkText + ', 1)'];
    overrides.xIntercepts = [];
    data.verticalAsymptotes = [];
    overrides.verticalAsymptotes = [];
  }
  return data;
}

function trigLog(inner: string, outer: string): GraphAnalysisData {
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

/** exp(sin/cos(kx+c))：值域 [e⁻¹, e]，极值与单调均为周期族 */
function trigExp(inner: string): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = IntervalSet.all();
  data.range = new IntervalSet([
    new Interval(Math.exp(-1), Math.E, true, true),
  ]);
  overrides.range = '[1/e, e]';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.parity = inner === 'cos' ? PARITY_EVEN : PARITY_NEITHER;
  overrides.periodicity = '2π';
  overrides.xIntercepts = [];
  overrides.inflections = [];
  data.verticalAsymptotes = [];
  overrides.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  if (inner === 'sin') {
    data.yIntercept = 1;
    overrides.yIntercepts = ['y = 1'];
    overrides.maxima = ['(' + familyText(4, 1, 4) + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + familyText(4, 3, 4) + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + familyText(2, -1, 2) + ', '
        + familyText(2, 1, 2) + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + familyText(2, 1, 2) + ', '
        + familyText(2, 3, 2) + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    data.yIntercept = Math.E;
    overrides.yIntercepts = ['y = e'];
    overrides.maxima = ['(' + familyText(2, 0, 2) + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + familyText(2, 1, 2) + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + familyText(2, 1, 2) + ', '
        + familyText(2, 2, 2) + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + familyText(2, 0, 2) + ', '
        + familyText(2, 1, 2) + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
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
  if (node.argument instanceof FunctionNode && node.argument.name === 'abs') {
    return absLog(outer, node.argument.argument);
  }
  if (trigUnit !== 'rad') {
    return null;
  }
  if (!(node.argument instanceof FunctionNode)
    || (node.argument.name !== 'sin' && node.argument.name !== 'cos')
    || !(node.argument.argument instanceof VariableNode)) {
    return null;
  }
  if (outer === 'exp') {
    return trigExp(node.argument.name);
  }
  return trigLog(node.argument.name, outer);
}
