/**
 * 复合 ln/log/exp 分析（P1 复合参数扩展）。
 *
 * 覆盖两类常见复合：
 *   - ln(g)/log(g)/exp(g)，g 为裸 sin(x) 或 cos(x)（仅弧度制）；
 *   - ln(|x|)/log(|x|)/exp(|x|)。
 * 周期族文本使用 n₁ ∈ ℤ；其它复合形式返回 null，由数值 provider 兜底。
 */

import { ExprNode, FunctionNode, VariableNode, BinaryNode, NumberNode } from './Ast';
import { Rational } from './Rational';
import { parseAffine } from './AffineParameter';
import { familyFrom, piTimesText, dualPhaseOf, DualPhase } from './TrigAnalysis';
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

/** ln/log 复合的精确值文本（r = c + 1 为有理数） */
function logValueText(r: Rational, outer: string): string {
  if (r.equals(Rational.one())) {
    return '0';
  }
  const head: string = outer === 'log' ? 'log' : 'ln';
  if (r.denominator === 1n) {
    return head + ' ' + rationalText(r);
  }
  return head + '(' + rationalText(r) + ')';
}

/** exp 复合的精确值文本 e^r（r = c ± 1 为有理数） */
function expValueText(r: Rational): string {
  if (r.isZero()) {
    return '1';
  }
  if (r.equals(Rational.one())) {
    return 'e';
  }
  if (r.equals(Rational.one().negate())) {
    return '1/e';
  }
  if (r.denominator === 1n) {
    return r.numerator < 0n ? '1/e^' + rationalText(r.negate()) : 'e^' + rationalText(r);
  }
  return 'e^(' + rationalText(r) + ')';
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

function trigLog(inner: string, outer: string, k: Rational, pi: Rational,
  rad: Rational): GraphAnalysisData {
  if (k.equals(Rational.one()) && pi.isZero() && rad.isZero()) {
    return trigLogBare(inner, outer);
  }
  return trigLogScaled(inner, outer, Rational.one().divide(k), pi, rad);
}

function trigLogBare(inner: string, outer: string): GraphAnalysisData {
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

/** ln/log(sin/cos(kx))（k ≠ 1）：周期族按 1/k 缩放 */
/** ln/log(sin/cos(kx + φ))：周期族按 1/k 缩放并平移 −φ/k；k ≠ 1 或 φ ≠ 0 时走此路径 */
function trigLogScaled(inner: string, outer: string, m: Rational, pi: Rational,
  rad: Rational): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.range = new IntervalSet([
    new Interval(Number.NEGATIVE_INFINITY, 0, false, true),
  ]);
  overrides.range = '(-∞, 0]';
  overrides.minima = [];
  overrides.inflections = [];
  const twoM: Rational = m.add(m);
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.periodicity = piTimesText(twoM);

  const half: Rational = new Rational(1n, 2n);
  const zero: Rational = Rational.zero();
  const negMRad: Rational = rad.multiply(m).negate();
  const mPi: Rational = m.multiply(pi);
  if (inner === 'sin') {
    data.parity = PARITY_NEITHER;
    const lower: string = familyFrom(twoM, mPi.negate(), negMRad);
    const upper: string = familyFrom(twoM, m.subtract(mPi), negMRad);
    const peak: string = familyFrom(twoM, half.multiply(m).subtract(mPi), negMRad);
    const vertical: string = familyFrom(m, mPi.negate(), negMRad);
    overrides.domain = lower + ' < x < ' + upper + ', n₁ ∈ ℤ';
    overrides.xIntercepts = ['x = ' + peak + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = ' + vertical + ', n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + upper + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    data.parity = rad.isZero() && pi.denominator === 1n ? PARITY_EVEN : PARITY_NEITHER;
    const lower: string = familyFrom(twoM, half.multiply(m).negate().subtract(mPi), negMRad);
    const upper: string = familyFrom(twoM, half.multiply(m).subtract(mPi), negMRad);
    const peak: string = familyFrom(twoM, mPi.negate(), negMRad);
    const vertical: string = familyFrom(m, half.multiply(m).subtract(mPi), negMRad);
    overrides.domain = lower + ' < x < ' + upper + ', n₁ ∈ ℤ';
    overrides.xIntercepts = ['x = ' + peak + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = ' + vertical + ', n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + upper + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  }
  if (outer === 'log') {
    overrides.range = '(-∞, 0]';
  }
  const innerValue: number = inner === 'sin'
    ? Math.sin(Math.PI * pi.toNumber() + rad.toNumber())
    : Math.cos(Math.PI * pi.toNumber() + rad.toNumber());
  if (innerValue > 1e-12) {
    data.yIntercept = outer === 'log'
      ? Math.log(innerValue) / Math.LN10 : Math.log(innerValue);
    overrides.yIntercepts = null;
  } else {
    data.yIntercept = null;
    overrides.yIntercepts = [];
  }
  return data;
}

/** exp(sin/cos(kx + φ))：值域 [e⁻¹, e]，极值与单调均为周期族（k=1、φ=0 亦走缩放路径） */
function trigExp(inner: string, k: Rational, pi: Rational, rad: Rational): GraphAnalysisData {
  return trigExpScaled(inner, Rational.one().divide(k), pi, rad);
}

/** exp(sin/cos(kx + φ))：值域 [e⁻¹, e]，极值与单调按 1/k 缩放并平移 −φ/k */
function trigExpScaled(inner: string, m: Rational, pi: Rational, rad: Rational): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = IntervalSet.all();
  data.range = new IntervalSet([
    new Interval(Math.exp(-1), Math.E, true, true),
  ]);
  overrides.range = '[1/e, e]';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  const twoM: Rational = m.add(m);
  data.parity = inner === 'cos' && rad.isZero() && pi.denominator === 1n
    ? PARITY_EVEN : PARITY_NEITHER;
  overrides.periodicity = piTimesText(twoM);
  overrides.xIntercepts = [];
  overrides.inflections = [];
  data.verticalAsymptotes = [];
  overrides.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  const half: Rational = new Rational(1n, 2n);
  const zero: Rational = Rational.zero();
  const negMRad: Rational = rad.multiply(m).negate();
  const mPi: Rational = m.multiply(pi);
  if (inner === 'sin') {
    data.yIntercept = Math.exp(Math.sin(Math.PI * pi.toNumber() + rad.toNumber()));
    overrides.yIntercepts = null;
    const peak: string = familyFrom(twoM, half.multiply(m).subtract(mPi), negMRad);
    const valley: string = familyFrom(twoM, new Rational(3n, 2n).multiply(m).subtract(mPi),
      negMRad);
    const lower: string = familyFrom(twoM, half.multiply(m).negate().subtract(mPi), negMRad);
    overrides.maxima = ['(' + peak + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + valley + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    data.yIntercept = Math.exp(Math.cos(Math.PI * pi.toNumber() + rad.toNumber()));
    overrides.yIntercepts = null;
    const peak: string = familyFrom(twoM, mPi.negate(), negMRad);
    const valley: string = familyFrom(twoM, m.subtract(mPi), negMRad);
    const upper: string = familyFrom(twoM, m.add(m).subtract(mPi), negMRad);
    overrides.maxima = ['(' + peak + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + valley + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
      new AnalysisGridRow('(' + valley + ', ' + upper + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
    ];
  }
  return data;
}

/** 内层三角参数 k·x + φ 的有理斜率与双单位相位（0 < k ≤ 12；相位无 e/√n 单位） */
class CompositeLinear {
  readonly k: Rational;
  readonly pi: Rational;
  readonly rad: Rational;

  constructor(k: Rational, pi: Rational, rad: Rational) {
    this.k = k;
    this.pi = pi;
    this.rad = rad;
  }
}

function compositeLinear(node: ExprNode): CompositeLinear | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? new CompositeLinear(Rational.one(),
      Rational.zero(), Rational.zero()) : null;
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    if (node.left instanceof NumberNode && node.right instanceof VariableNode
      && node.right.name === 'x') {
      const k: Rational | null = checkedCompositeSlope(node.left.value);
      return k === null ? null : new CompositeLinear(k, Rational.zero(), Rational.zero());
    }
    if (node.right instanceof NumberNode && node.left instanceof VariableNode
      && node.left.name === 'x') {
      const k: Rational | null = checkedCompositeSlope(node.right.value);
      return k === null ? null : new CompositeLinear(k, Rational.zero(), Rational.zero());
    }
    return null;
  }
  if (node instanceof BinaryNode && node.operator === '/') {
    if (node.left instanceof VariableNode && node.left.name === 'x'
      && node.right instanceof NumberNode && !node.right.value.isZero()) {
      const k: Rational | null = checkedCompositeSlope(node.right.value.reciprocal());
      return k === null ? null : new CompositeLinear(k, Rational.zero(), Rational.zero());
    }
    return null;
  }
  if (node instanceof BinaryNode && (node.operator === '+' || node.operator === '-')) {
    let kxNode: ExprNode | null = null;
    let constNode: ExprNode | null = null;
    let sign: number = 1;
    if (compositeSlope(node.left) !== null) {
      kxNode = node.left;
      constNode = node.right;
      sign = node.operator === '+' ? 1 : -1;
    } else if (node.operator === '+' && compositeSlope(node.right) !== null) {
      kxNode = node.right;
      constNode = node.left;
    }
    if (kxNode === null || constNode === null) {
      return null;
    }
    const k: Rational | null = compositeSlope(kxNode);
    if (k === null) {
      return null;
    }
    const phase: DualPhase | null = dualPhaseOf(constNode);
    if (phase === null || phase.unitKind !== 'none'
      || Math.abs(phase.pi.toNumber()) > 1000000 || phase.pi.denominator > 1000n
      || Math.abs(phase.rad.toNumber()) > 1000000 || phase.rad.denominator > 1000n) {
      return null;
    }
    const pi: Rational = sign === 1 ? phase.pi : phase.pi.negate();
    const rad: Rational = sign === 1 ? phase.rad : phase.rad.negate();
    return new CompositeLinear(k, pi, rad);
  }
  return null;
}

function compositeSlope(node: ExprNode): Rational | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? Rational.one() : null;
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    if (node.left instanceof NumberNode && node.right instanceof VariableNode
      && node.right.name === 'x') {
      return checkedCompositeSlope(node.left.value);
    }
    if (node.right instanceof NumberNode && node.left instanceof VariableNode
      && node.left.name === 'x') {
      return checkedCompositeSlope(node.right.value);
    }
    return null;
  }
  if (node instanceof BinaryNode && node.operator === '/') {
    if (node.left instanceof VariableNode && node.left.name === 'x'
      && node.right instanceof NumberNode && !node.right.value.isZero()) {
      return checkedCompositeSlope(node.right.value.reciprocal());
    }
  }
  return null;
}

function checkedCompositeSlope(k: Rational): Rational | null {
  const value: number = k.toNumber();
  if (!isFinite(value) || value <= 0 || value > 12) {
    return null;
  }
  if (k.denominator > 12n || k.numerator > 144n) {
    return null;
  }
  return k;
}

/** 内层 sin/cos(kx + φ) ± c 的匹配结果（c ≠ 0 的有理常数） */
class ShiftedTrig {
  readonly inner: FunctionNode;
  readonly c: Rational;

  constructor(inner: FunctionNode, c: Rational) {
    this.inner = inner;
    this.c = c;
  }
}

/** 识别 sin/cos(...) ± NumberNode（常数可在外层任意一侧） */
function shiftedTrigOf(node: ExprNode): ShiftedTrig | null {
  if (!(node instanceof BinaryNode) || (node.operator !== '+' && node.operator !== '-')) {
    return null;
  }
  if (node.left instanceof FunctionNode && (node.left.name === 'sin' || node.left.name === 'cos')
    && node.right instanceof NumberNode && !node.right.value.isZero()) {
    return new ShiftedTrig(node.left,
      node.operator === '-' ? node.right.value.negate() : node.right.value);
  }
  if (node.operator === '+' && node.right instanceof FunctionNode
    && (node.right.name === 'sin' || node.right.name === 'cos')
    && node.left instanceof NumberNode && !node.left.value.isZero()) {
    return new ShiftedTrig(node.right, node.left.value);
  }
  return null;
}

/** exp 复合接受任意有理 c（数值规模守卫） */
function checkedShiftConstant(c: Rational): boolean {
  const value: number = c.toNumber();
  if (!isFinite(value) || Math.abs(value) > 100) {
    return false;
  }
  return c.denominator <= 1000n;
}

/** ln/log 复合仅 c ∈ {−1/2, 1/2, 1, 2} 有精确族 */
function isExactLogShiftConstant(c: Rational): boolean {
  return c.equals(Rational.one()) || c.equals(Rational.one().add(Rational.one()))
    || c.equals(new Rational(1n, 2n)) || c.equals(new Rational(1n, 2n).negate());
}

/**
 * ln/log(sin/cos(kx + φ) + c)，c ∈ {−1/2, 1/2, 1, 2}：
 *   c = 1：定义域去掉 fn(θ) = −1 的孤立点（即垂直渐近线），零点 fn(θ) = 0（周期 π）；
 *   c = 2：定义域 ℝ，零点/极小 fn(θ) = −1（值 0），拐点 fn(θ) = −1/2；
 *   c = 1/2：定义域 fn(θ) > −1/2，零点 fn(θ) = 1/2，渐近线 fn(θ) = −1/2；
 *   c = −1/2：定义域 fn(θ) > 1/2，无零点，渐近线 fn(θ) = 1/2。
 * 外层单调增，单调方向跟随内层导数符号；θ = kx + φ 映射回 x 经 familyFrom。
 */
function trigLogShift(inner: string, outer: string, k: Rational, pi: Rational,
  rad: Rational, c: Rational): GraphAnalysisData | null {
  const m: Rational = Rational.one().divide(k);
  const twoM: Rational = m.add(m);
  const negMRad: Rational = rad.multiply(m).negate();
  const half: Rational = new Rational(1n, 2n);
  const isSin: boolean = inner === 'sin';
  const fam2 = (a: Rational): string =>
    familyFrom(twoM, m.multiply(a.subtract(pi)), negMRad);
  const fam1 = (a: Rational): string =>
    familyFrom(m, m.multiply(a.subtract(pi)), negMRad);
  const upperR: Rational = c.add(Rational.one());
  const valueText: string = logValueText(upperR, outer);
  const upperNum: number = outer === 'log'
    ? Math.log(upperR.toNumber()) / Math.LN10
    : Math.log(upperR.toNumber());
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.periodicity = piTimesText(twoM);
  overrides.minima = [];
  overrides.inflections = [];
  const peak: string = fam2(isSin ? half : Rational.zero());
  const two: Rational = Rational.one().add(Rational.one());
  const firstDir: string = isSin ? MONOTONE_INCREASING : MONOTONE_DECREASING;
  const secondDir: string = isSin ? MONOTONE_DECREASING : MONOTONE_INCREASING;

  if (c.equals(Rational.one())) {
    const hole: string = isSin ? fam2(half.negate()) : fam2(Rational.one());
    data.domain = IntervalSet.all();
    overrides.domain = 'x ≠ ' + hole + ', n₁ ∈ ℤ';
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, upperNum, false, true),
    ]);
    overrides.range = '(-∞, ' + valueText + ']';
    data.verticalAsymptotes = [];
    overrides.verticalAsymptotes = ['x = ' + hole + ', n₁ ∈ ℤ'];
    data.xIntercepts = [];
    overrides.xIntercepts = [isSin
      ? 'x = ' + fam1(Rational.zero()) + ', n₁ ∈ ℤ'
      : 'x = ' + fam1(half) + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', ' + valueText + '), n₁ ∈ ℤ'];
    const lo: string = isSin ? fam2(half.negate()) : fam2(Rational.zero());
    const mid: string = isSin ? fam2(half) : fam2(Rational.one());
    const hi: string = isSin ? fam2(new Rational(3n, 2n)) : fam2(two);
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lo + ', ' + mid + '), n₁ ∈ ℤ', firstDir),
      new AnalysisGridRow('(' + mid + ', ' + hi + '), n₁ ∈ ℤ', secondDir),
    ];
  } else if (c.equals(two)) {
    data.domain = IntervalSet.all();
    data.range = new IntervalSet([new Interval(0, upperNum, true, true)]);
    overrides.range = '[0, ' + valueText + ']';
    data.verticalAsymptotes = [];
    overrides.verticalAsymptotes = [];
    data.xIntercepts = [];
    const valley: string = isSin ? fam2(half.negate()) : fam2(Rational.one());
    overrides.xIntercepts = ['x = ' + valley + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', ' + valueText + '), n₁ ∈ ℤ'];
    overrides.minima = ['(' + valley + ', 0), n₁ ∈ ℤ'];
    overrides.inflections = isSin
      ? ['(' + fam2(new Rational(-1n, 6n)) + ', 0), n₁ ∈ ℤ',
        '(' + fam2(new Rational(7n, 6n)) + ', 0), n₁ ∈ ℤ']
      : ['(' + fam2(new Rational(2n, 3n)) + ', 0), n₁ ∈ ℤ',
        '(' + fam2(new Rational(4n, 3n)) + ', 0), n₁ ∈ ℤ'];
    const lo: string = isSin ? fam2(half.negate()) : fam2(Rational.zero());
    const mid: string = isSin ? fam2(half) : fam2(Rational.one());
    const hi: string = isSin ? fam2(new Rational(3n, 2n)) : fam2(two);
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lo + ', ' + mid + '), n₁ ∈ ℤ', firstDir),
      new AnalysisGridRow('(' + mid + ', ' + hi + '), n₁ ∈ ℤ', secondDir),
    ];
  } else if (c.equals(half)) {
    const lower: string = isSin ? fam2(half.negate().divide(new Rational(3n)))
      : fam2(new Rational(-2n, 3n));
    const upper: string = isSin ? fam2(new Rational(7n, 6n)) : fam2(new Rational(2n, 3n));
    overrides.domain = lower + ' < x < ' + upper + ', n₁ ∈ ℤ';
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, upperNum, false, true),
    ]);
    overrides.range = '(-∞, ' + valueText + ']';
    data.verticalAsymptotes = [];
    overrides.verticalAsymptotes = isSin
      ? ['x = ' + lower + ', n₁ ∈ ℤ', 'x = ' + upper + ', n₁ ∈ ℤ']
      : ['x = ' + fam2(new Rational(2n, 3n)) + ', n₁ ∈ ℤ',
        'x = ' + fam2(new Rational(4n, 3n)) + ', n₁ ∈ ℤ'];
    data.xIntercepts = [];
    overrides.xIntercepts = isSin
      ? ['x = ' + fam2(new Rational(1n, 6n)) + ', n₁ ∈ ℤ',
        'x = ' + fam2(new Rational(5n, 6n)) + ', n₁ ∈ ℤ']
      : ['x = ' + fam2(new Rational(-1n, 3n)) + ', n₁ ∈ ℤ',
        'x = ' + fam2(new Rational(1n, 3n)) + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', ' + valueText + '), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', firstDir),
      new AnalysisGridRow('(' + peak + ', ' + upper + '), n₁ ∈ ℤ', secondDir),
    ];
  } else if (c.equals(half.negate())) {
    const lower: string = isSin ? fam2(new Rational(1n, 6n)) : fam2(new Rational(-1n, 3n));
    const upper: string = isSin ? fam2(new Rational(5n, 6n)) : fam2(new Rational(1n, 3n));
    overrides.domain = lower + ' < x < ' + upper + ', n₁ ∈ ℤ';
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, upperNum, false, true),
    ]);
    overrides.range = '(-∞, ' + valueText + ']';
    data.verticalAsymptotes = [];
    overrides.verticalAsymptotes = ['x = ' + lower + ', n₁ ∈ ℤ', 'x = ' + upper + ', n₁ ∈ ℤ'];
    data.xIntercepts = [];
    overrides.xIntercepts = [];
    overrides.maxima = ['(' + peak + ', ' + valueText + '), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', firstDir),
      new AnalysisGridRow('(' + peak + ', ' + upper + '), n₁ ∈ ℤ', secondDir),
    ];
  } else {
    return null;
  }

  const phiNum: number = Math.PI * pi.toNumber() + rad.toNumber();
  const innerValue: number = (isSin ? Math.sin(phiNum) : Math.cos(phiNum)) + c.toNumber();
  if (innerValue > 1e-12) {
    data.yIntercept = outer === 'log'
      ? Math.log(innerValue) / Math.LN10 : Math.log(innerValue);
    overrides.yIntercepts = null;
  } else {
    data.yIntercept = null;
    overrides.yIntercepts = [];
  }
  data.parity = !isSin && rad.isZero() && pi.denominator === 1n
    ? PARITY_EVEN : PARITY_NEITHER;
  return data;
}

/**
 * exp(sin/cos(kx + φ) + c)，任意有理 c：定义域 ℝ，无零点/渐近线/拐点，
 * 值域 [e^(c−1), e^(c+1)]，极值位于内层极值点，单调跟随内层方向。
 */
function trigExpShift(inner: string, k: Rational, pi: Rational,
  rad: Rational, c: Rational): GraphAnalysisData {
  const m: Rational = Rational.one().divide(k);
  const twoM: Rational = m.add(m);
  const negMRad: Rational = rad.multiply(m).negate();
  const half: Rational = new Rational(1n, 2n);
  const isSin: boolean = inner === 'sin';
  const fam2 = (a: Rational): string =>
    familyFrom(twoM, m.multiply(a.subtract(pi)), negMRad);
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = IntervalSet.all();
  data.range = new IntervalSet([
    new Interval(Math.exp(c.toNumber() - 1), Math.exp(c.toNumber() + 1), true, true),
  ]);
  overrides.range = '[' + expValueText(c.subtract(Rational.one())) + ', '
    + expValueText(c.add(Rational.one())) + ']';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.parity = !isSin && rad.isZero() && pi.denominator === 1n
    ? PARITY_EVEN : PARITY_NEITHER;
  overrides.periodicity = piTimesText(twoM);
  overrides.xIntercepts = [];
  overrides.inflections = [];
  data.verticalAsymptotes = [];
  overrides.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  const peak: string = fam2(isSin ? half : Rational.zero());
  const valley: string = fam2(isSin ? new Rational(3n, 2n) : Rational.one());
  overrides.maxima = ['(' + peak + ', ' + expValueText(c.add(Rational.one())) + '), n₁ ∈ ℤ'];
  overrides.minima = ['(' + valley + ', '
    + expValueText(c.subtract(Rational.one())) + '), n₁ ∈ ℤ'];
  if (isSin) {
    const lo: string = fam2(half.negate());
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lo + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    const up: string = fam2(Rational.one().add(Rational.one()));
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
      new AnalysisGridRow('(' + valley + ', ' + up + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
    ];
  }
  const phiNum: number = Math.PI * pi.toNumber() + rad.toNumber();
  data.yIntercept = Math.exp((isSin ? Math.sin(phiNum) : Math.cos(phiNum)) + c.toNumber());
  overrides.yIntercepts = null;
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
  if (node.argument instanceof BinaryNode) {
    // 一般嵌套：sin/cos(kx + φ) ± c
    const shift: ShiftedTrig | null = shiftedTrigOf(node.argument);
    if (shift === null || !checkedShiftConstant(shift.c)) {
      return null;
    }
    const shiftLinear: CompositeLinear | null = compositeLinear(shift.inner.argument);
    if (shiftLinear === null) {
      return null;
    }
    if (outer === 'exp') {
      return trigExpShift(shift.inner.name, shiftLinear.k, shiftLinear.pi, shiftLinear.rad,
        shift.c);
    }
    if (isExactLogShiftConstant(shift.c)) {
      return trigLogShift(shift.inner.name, outer, shiftLinear.k, shiftLinear.pi, shiftLinear.rad,
        shift.c);
    }
    return null;
  }
  if (!(node.argument instanceof FunctionNode)
    || (node.argument.name !== 'sin' && node.argument.name !== 'cos')) {
    return null;
  }
  const linear: CompositeLinear | null = compositeLinear(node.argument.argument);
  if (linear === null) {
    return null;
  }
  if (outer === 'exp') {
    return trigExp(node.argument.name, linear.k, linear.pi, linear.rad);
  }
  return trigLog(node.argument.name, outer, linear.k, linear.pi, linear.rad);
}
