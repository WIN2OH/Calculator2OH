/**
 * 复合 ln/log/exp 分析（P1 复合参数扩展）。
 *
 * 覆盖两类常见复合：
 *   - ln(g)/log(g)/exp(g)，g 为裸 sin(x) 或 cos(x)（仅弧度制）；
 *   - ln(|x|)/log(|x|)/exp(|x|)。
 * 周期族文本使用 n₁ ∈ ℤ；其它复合形式返回 null，由数值 provider 兜底。
 */

import { ExprNode, FunctionNode, BinaryNode, NumberNode } from './Ast';
import { Rational } from './Rational';
import { parseAffine } from './AffineParameter';
import {
  familyIn,
  periodTextFor,
  GeneralLinear,
  parseGeneralLinear,
} from './TrigAnalysis';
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
 * x = 0 处 sin/cos(π·pi + rad) 的精确有理值：
 * 仅在 rad = 0 且相位为 π 的整数倍或半整数倍时存在（值 ∈ {0, ±1}），否则返回 null。
 */
function exactTrigAtZero(inner: string, pi: Rational, rad: Rational): Rational | null {
  if (!rad.isZero()) {
    return null;
  }
  const value: number = pi.toNumber();
  if (!isFinite(value) || Math.abs(value) > 1000000) {
    return null;
  }
  const floorValue: Rational = new Rational(BigInt(Math.floor(value)));
  const frac: Rational = pi.subtract(floorValue);
  const half: Rational = new Rational(1n, 2n);
  if (frac.isZero()) {
    const parityIsEven: boolean = floorValue.numerator % 2n === 0n;
    return inner === 'sin' ? Rational.zero() : new Rational(parityIsEven ? 1n : -1n);
  }
  if (frac.equals(half)) {
    if (inner === 'cos') {
      return Rational.zero();
    }
    const parityIsEven: boolean = floorValue.numerator % 2n === 0n;
    return new Rational(parityIsEven ? 1n : -1n);
  }
  return null;
}

/** 精确的 ln/log 值文本（y 截距用）；r ≤ 0 时返回 null */
function exactLogValueText(r: Rational, outer: string): string | null {
  if (r.toNumber() <= 0) {
    return null;
  }
  return logValueText(r, outer);
}

/** 精确的 exp 值文本（y 截距用） */
function exactExpValueText(r: Rational): string {
  return expValueText(r);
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

function trigLog(inner: string, outer: string, lin: CompositeLinear): GraphAnalysisData {
  if (lin.isBare()) {
    return trigLogBare(inner, outer);
  }
  return trigLogScaled(inner, outer, lin);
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

/** ln/log(sin/cos(kx + φ))：周期族按 1/k 缩放并平移 −φ/k；λ = π 时族文本落在纯数字空间 */
function trigLogScaled(inner: string, outer: string, lin: CompositeLinear): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.range = new IntervalSet([
    new Interval(Number.NEGATIVE_INFINITY, 0, false, true),
  ]);
  overrides.range = '(-∞, 0]';
  overrides.minima = [];
  overrides.inflections = [];
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.periodicity = lin.period();

  const half: Rational = new Rational(1n, 2n);
  const zero: Rational = Rational.zero();
  if (inner === 'sin') {
    data.parity = PARITY_NEITHER;
    const lower: string = lin.fam2(zero);
    const upper: string = lin.fam2(Rational.one());
    const peak: string = lin.fam2(half);
    const vertical: string = lin.fam1(zero);
    overrides.domain = lower + ' < x < ' + upper + ', n₁ ∈ ℤ';
    overrides.xIntercepts = ['x = ' + peak + ', n₁ ∈ ℤ'];
    overrides.maxima = ['(' + peak + ', 0), n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = ' + vertical + ', n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + upper + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    data.parity = lin.isEvenPhase() ? PARITY_EVEN : PARITY_NEITHER;
    const lower: string = lin.fam2(half.negate());
    const upper: string = lin.fam2(half);
    const peak: string = lin.fam2(zero);
    const vertical: string = lin.fam1(half);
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
  const trigAtZero: Rational | null = exactTrigAtZero(inner, lin.pi, lin.rad);
  if (trigAtZero !== null) {
    const exactText: string | null = exactLogValueText(trigAtZero, outer);
    if (exactText !== null) {
      data.yIntercept = outer === 'log'
        ? Math.log(trigAtZero.toNumber()) / Math.LN10 : Math.log(trigAtZero.toNumber());
      overrides.yIntercepts = ['y = ' + exactText];
    } else {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    }
    return data;
  }
  const innerValue: number = inner === 'sin'
    ? Math.sin(Math.PI * lin.pi.toNumber() + lin.rad.toNumber())
    : Math.cos(Math.PI * lin.pi.toNumber() + lin.rad.toNumber());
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

/** exp(sin/cos(kx + φ))：值域 [e⁻¹, e]，极值与单调按 1/k 缩放并平移 −φ/k（k=1、φ=0 亦走缩放路径） */
function trigExp(inner: string, lin: CompositeLinear): GraphAnalysisData {
  return trigExpScaled(inner, lin);
}

function trigExpScaled(inner: string, lin: CompositeLinear): GraphAnalysisData {
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = IntervalSet.all();
  data.range = new IntervalSet([
    new Interval(Math.exp(-1), Math.E, true, true),
  ]);
  overrides.range = '[1/e, e]';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.parity = inner === 'cos' && lin.isEvenPhase() ? PARITY_EVEN : PARITY_NEITHER;
  overrides.periodicity = lin.period();
  overrides.xIntercepts = [];
  overrides.inflections = [];
  data.verticalAsymptotes = [];
  overrides.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];

  const half: Rational = new Rational(1n, 2n);
  const zero: Rational = Rational.zero();
  const trigAtZero: Rational | null = exactTrigAtZero(inner, lin.pi, lin.rad);
  if (trigAtZero !== null) {
    data.yIntercept = Math.exp(trigAtZero.toNumber());
    overrides.yIntercepts = ['y = ' + exactExpValueText(trigAtZero)];
  } else {
    data.yIntercept = Math.exp(inner === 'sin'
      ? Math.sin(Math.PI * lin.pi.toNumber() + lin.rad.toNumber())
      : Math.cos(Math.PI * lin.pi.toNumber() + lin.rad.toNumber()));
    overrides.yIntercepts = null;
  }
  if (inner === 'sin') {
    const peak: string = lin.fam2(half);
    const valley: string = lin.fam2(new Rational(3n, 2n));
    const lower: string = lin.fam2(half.negate());
    overrides.maxima = ['(' + peak + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + valley + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + lower + ', ' + peak + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
  } else {
    const peak: string = lin.fam2(zero);
    const valley: string = lin.fam2(Rational.one());
    const upper: string = lin.fam2(Rational.one().add(Rational.one()));
    overrides.maxima = ['(' + peak + ', e), n₁ ∈ ℤ'];
    overrides.minima = ['(' + valley + ', 1/e), n₁ ∈ ℤ'];
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + peak + ', ' + valley + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
      new AnalysisGridRow('(' + valley + ', ' + upper + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
    ];
  }
  return data;
}
/**
 * 复合模块的内层线性参数：k·x + φ（斜率可为有理数/π 倍数/e/√n；相位可带一个 e/√n 项）。
 * λ = π 时 π 被吸收，族文本落在纯数字空间（如 sin(πx) 的零点 x = n₁）。
 */
class CompositeLinear {
  readonly lambdaIsPi: boolean;
  readonly unitKind: string;
  readonly unitIndex: number;
  readonly k: Rational;
  readonly pi: Rational;
  readonly rad: Rational;
  readonly phaseUnitKind: string;
  readonly phaseUnitIndex: number;
  readonly phaseUnitCoeff: Rational;
  readonly m: Rational;

  constructor(lin: GeneralLinear) {
    this.lambdaIsPi = lin.lambdaIsPi;
    this.unitKind = lin.unitKind;
    this.unitIndex = lin.unitIndex;
    this.k = lin.k;
    this.pi = lin.pi;
    this.rad = lin.rad;
    this.phaseUnitKind = lin.phaseUnitKind;
    this.phaseUnitIndex = lin.phaseUnitIndex;
    this.phaseUnitCoeff = lin.phaseUnitCoeff;
    this.m = Rational.one().divide(lin.k);
  }

  /** θ = π·(2n₁ + offset) 的族映射回 x */
  fam2(offset: Rational): string {
    return familyIn(this.lambdaIsPi, this.unitKind, this.unitIndex, this.m, this.pi, this.rad,
      new Rational(2n), offset, this.phaseUnitKind, this.phaseUnitIndex, this.phaseUnitCoeff);
  }

  /** θ = π·(n₁ + offset) 的族映射回 x */
  fam1(offset: Rational): string {
    return familyIn(this.lambdaIsPi, this.unitKind, this.unitIndex, this.m, this.pi, this.rad,
      Rational.one(), offset, this.phaseUnitKind, this.phaseUnitIndex, this.phaseUnitCoeff);
  }

  /** 周期 2/k 的文本（λ = π 时为纯数字） */
  period(): string {
    return periodTextFor(this.lambdaIsPi, this.unitKind, this.unitIndex,
      this.m.add(this.m));
  }

  /** 角频率为 1 且相位为 0 的裸 sin/cos（走手写文本） */
  isBare(): boolean {
    return !this.lambdaIsPi && this.unitKind === 'none' && this.k.equals(Rational.one())
      && this.pi.isZero() && this.rad.isZero() && this.phaseUnitKind === 'none';
  }

  /** cos(kx + φ) 为偶函数：相位为 π 的整数倍 */
  isEvenPhase(): boolean {
    return this.phaseUnitKind === 'none' && this.rad.isZero() && this.pi.denominator === 1n;
  }
}

/** 内层线性参数匹配（0 < 斜率 ≤ 12；相位无单位） */
function compositeLinear(node: ExprNode): CompositeLinear | null {
  const lin: GeneralLinear | null = parseGeneralLinear(node);
  if (lin === null) {
    return null;
  }
  const unitScale: number = lin.unitKind === 'e' ? Math.E
    : lin.unitKind === 'sqrt' ? Math.sqrt(lin.unitIndex) : 1;
  const slopeValue: number = (lin.lambdaIsPi ? Math.PI * lin.k.toNumber() : lin.k.toNumber())
    * unitScale;
  if (!isFinite(slopeValue) || slopeValue <= 0 || slopeValue > 12) {
    return null;
  }
  return new CompositeLinear(lin);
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
 * 外层单调增，单调方向跟随内层导数符号；θ = π·(系数·n₁ + offset) 经 lin 映射回 x。
 */
function trigLogShift(inner: string, outer: string, lin: CompositeLinear,
  c: Rational): GraphAnalysisData | null {
  const half: Rational = new Rational(1n, 2n);
  const isSin: boolean = inner === 'sin';
  const fam2 = (a: Rational): string => lin.fam2(a);
  const fam1 = (a: Rational): string => lin.fam1(a);
  const upperR: Rational = c.add(Rational.one());
  const valueText: string = logValueText(upperR, outer);
  const upperNum: number = outer === 'log'
    ? Math.log(upperR.toNumber()) / Math.LN10
    : Math.log(upperR.toNumber());
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.periodicity = lin.period();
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

  const trigAtZero: Rational | null = exactTrigAtZero(inner, lin.pi, lin.rad);
  if (trigAtZero !== null) {
    const exactValue: Rational = trigAtZero.add(c);
    const exactText: string | null = exactLogValueText(exactValue, outer);
    if (exactText !== null) {
      data.yIntercept = outer === 'log'
        ? Math.log(exactValue.toNumber()) / Math.LN10 : Math.log(exactValue.toNumber());
      overrides.yIntercepts = ['y = ' + exactText];
    } else {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    }
  } else {
    const phiNum: number = Math.PI * lin.pi.toNumber() + lin.rad.toNumber();
    const innerValue: number = (isSin ? Math.sin(phiNum) : Math.cos(phiNum)) + c.toNumber();
    if (innerValue > 1e-12) {
      data.yIntercept = outer === 'log'
        ? Math.log(innerValue) / Math.LN10 : Math.log(innerValue);
      overrides.yIntercepts = null;
    } else {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    }
  }
  data.parity = !isSin && lin.isEvenPhase() ? PARITY_EVEN : PARITY_NEITHER;
  return data;
}

/**
 * exp(sin/cos(kx + φ) + c)，任意有理 c：定义域 ℝ，无零点/渐近线/拐点，
 * 值域 [e^(c−1), e^(c+1)]，极值位于内层极值点，单调跟随内层方向。
 */
function trigExpShift(inner: string, lin: CompositeLinear, c: Rational): GraphAnalysisData {
  const half: Rational = new Rational(1n, 2n);
  const isSin: boolean = inner === 'sin';
  const fam2 = (a: Rational): string => lin.fam2(a);
  const data: GraphAnalysisData = baseData();
  const overrides: AnalysisTextOverrides = data.overrides as AnalysisTextOverrides;
  data.domain = IntervalSet.all();
  data.range = new IntervalSet([
    new Interval(Math.exp(c.toNumber() - 1), Math.exp(c.toNumber() + 1), true, true),
  ]);
  overrides.range = '[' + expValueText(c.subtract(Rational.one())) + ', '
    + expValueText(c.add(Rational.one())) + ']';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.parity = !isSin && lin.isEvenPhase() ? PARITY_EVEN : PARITY_NEITHER;
  overrides.periodicity = lin.period();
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
  const trigAtZero: Rational | null = exactTrigAtZero(inner, lin.pi, lin.rad);
  if (trigAtZero !== null) {
    const exactValue: Rational = trigAtZero.add(c);
    data.yIntercept = Math.exp(exactValue.toNumber());
    overrides.yIntercepts = ['y = ' + exactExpValueText(exactValue)];
  } else {
    const phiNum: number = Math.PI * lin.pi.toNumber() + lin.rad.toNumber();
    data.yIntercept = Math.exp((isSin ? Math.sin(phiNum) : Math.cos(phiNum)) + c.toNumber());
    overrides.yIntercepts = null;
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
      return trigExpShift(shift.inner.name, shiftLinear, shift.c);
    }
    if (isExactLogShiftConstant(shift.c)) {
      return trigLogShift(shift.inner.name, outer, shiftLinear, shift.c);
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
    return trigExp(node.argument.name, linear);
  }
  return trigLog(node.argument.name, outer, linear);
}
