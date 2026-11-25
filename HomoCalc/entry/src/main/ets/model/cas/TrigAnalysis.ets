/**
 * 基础三角函数的解析式分析。
 *
 * 覆盖 sin(kx)、cos(kx)、tan(kx)（k 为正整数）：
 * 给出原版风格的周期族文本（n₁ ∈ ℤ）、精确定义域/值域/奇偶性/周期、
 * 零点、极值、拐点、渐近线与单调区间。k=1 的文本与原版逐字对齐；
 * k>1 使用等价的分数形式（如 π(4n₁ + 1)/(2k)）。其它参数形式回退数值分析。
 */

import { ExprNode, BinaryNode, FunctionNode, NumberNode, VariableNode, ConstantNode, UnaryNode } from './Ast';
import { Rational } from './Rational';
import { parseAffine, AffineParameter } from './AffineParameter';
import { formatApproximate } from './Format';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

const MAX_TRIG_SLOPE: number = 12;
const MAX_PHASE_DENOMINATOR: number = 1000;

/** 线性参数：k·x + φ，φ 以 π 为单位（φ = phase·π） */
class TrigLinear {
  slope: number;
  phase: Rational;

  constructor(slope: number, phase: Rational) {
    this.slope = slope;
    this.phase = phase;
  }
}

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

/** 常数项 φ 的系数（单位为 π）；支持 π/6、2π/3、−π/4 等 */
function phaseCoefficient(node: ExprNode): Rational | null {
  if (node instanceof ConstantNode) {
    return node.name === 'pi' ? Rational.one() : null;
  }
  if (node instanceof NumberNode) {
    return node.value.isZero() ? Rational.zero() : null;
  }
  if (node instanceof UnaryNode) {
    const operand: Rational | null = phaseCoefficient(node.operand);
    if (operand === null) {
      return null;
    }
    if (node.operator === '-') {
      return operand.negate();
    }
    return node.operator === '+' ? operand : null;
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  if (node.operator === '+' || node.operator === '-') {
    const left: Rational | null = phaseCoefficient(node.left);
    const right: Rational | null = phaseCoefficient(node.right);
    if (left === null || right === null) {
      return null;
    }
    return node.operator === '+' ? left.add(right) : left.subtract(right);
  }
  if (node.operator === '*') {
    const leftPhase: Rational | null = phaseCoefficient(node.left);
    const rightPhase: Rational | null = phaseCoefficient(node.right);
    if (leftPhase !== null && node.right instanceof NumberNode) {
      return leftPhase.multiply(node.right.value);
    }
    if (rightPhase !== null && node.left instanceof NumberNode) {
      return rightPhase.multiply(node.left.value);
    }
    return null;
  }
  if (node.operator === '/' && node.right instanceof NumberNode) {
    const left: Rational | null = phaseCoefficient(node.left);
    if (left === null || node.right.value.isZero()) {
      return null;
    }
    return left.divide(node.right.value);
  }
  return null;
}

/** 拆出 k·x + φ；不支持负斜率或无法精确表达的常数项 */
function linearPhase(node: ExprNode): TrigLinear | null {
  const direct: number | null = linearSlope(node);
  if (direct !== null) {
    return new TrigLinear(direct, Rational.zero());
  }
  if (!(node instanceof BinaryNode) || (node.operator !== '+' && node.operator !== '-')) {
    return null;
  }
  const leftSlope: number | null = linearSlope(node.left);
  const rightSlope: number | null = linearSlope(node.right);
  if (leftSlope !== null && rightSlope === null) {
    const phase: Rational | null = phaseCoefficient(node.right);
    if (phase === null) {
      return null;
    }
    return new TrigLinear(leftSlope, node.operator === '+' ? phase : phase.negate());
  }
  if (rightSlope !== null && leftSlope === null && node.operator === '+') {
    const phase: Rational | null = phaseCoefficient(node.left);
    if (phase !== null) {
      return new TrigLinear(rightSlope, phase);
    }
  }
  return null;
}

/** φ 对 1 取模，结果落在 [0, 1) */
function phaseModuloOne(phase: Rational): Rational {
  let numerator: bigint = phase.numerator % phase.denominator;
  if (numerator < 0n) {
    numerator += phase.denominator;
  }
  return new Rational(numerator, phase.denominator);
}

/** φ 对 2 取模（π 单位），结果落在 [0, 2)：sin/cos/sec/csc 周期为 2π，
 *  相位差 π 会翻转符号，极值族必须按 2π 归一 */
function phaseModuloTwo(phase: Rational): Rational {
  const modulus: bigint = phase.denominator * 2n;
  let numerator: bigint = phase.numerator % modulus;
  if (numerator < 0n) {
    numerator += modulus;
  }
  return new Rational(numerator, phase.denominator);
}

function phaseDenominator(phase: Rational): number {
  const value: number = Number(phase.denominator);
  if (!isFinite(value) || value <= 0 || value > MAX_PHASE_DENOMINATOR) {
    return 0;
  }
  return value;
}

function phaseNumerator(phase: Rational): number {
  return Number(phase.numerator);
}

function phaseIsMultipleOfPi(phase: Rational): boolean {
  return phaseModuloOne(phase).isZero();
}

function phaseIsHalfPiOdd(phase: Rational): boolean {
  const modulo: Rational = phaseModuloOne(phase);
  return modulo.numerator * 2n === modulo.denominator;
}

/** 三角数值文本：近零归零，其余走近似格式化（供幂次/复合模块复用） */
export function formatTrigValue(value: number): string {
  if (Math.abs(value) < 1e-12) {
    return '0';
  }
  const text: string = formatApproximate(value);
  return text.length === 0 ? '0' : text;
}

function lcm(left: number, right: number): number {
  return left / gcd(left, right) * right;
}

/** 周期族 π(an₁ + b)/d 的非约分形式；区间两端共用同一个 n₁ 时使用 */
function rawFamily(a: number, b: number, d: number): string {
  if (b === 0) {
    const divisor: number = gcd(a, d);
    const numerator: number = a / divisor;
    const denominator: number = d / divisor;
    const head: string = numerator === 1 ? 'πn₁' : numerator.toString() + 'πn₁';
    return denominator === 1 ? head : head + '/' + denominator.toString();
  }
  if (d === 1 && a === 1) {
    const sign: string = b > 0 ? ' + ' : ' − ';
    return 'πn₁' + sign + Math.abs(b).toString() + 'π';
  }
  let expression: string = a === 1 ? 'n₁' : a.toString() + 'n₁';
  if (b > 0) {
    expression += ' + ' + b.toString();
  } else {
    expression += ' − ' + Math.abs(b).toString();
  }
  if (d === 1) {
    return 'π(' + expression + ')';
  }
  return 'π(' + expression + ')/' + d.toString();
}

/** 两个相位端点之间的一个周期区间；a 为 n₁ 系数（2π 族为 2，π 族为 1） */
function shiftedIntervalText(lower: Rational, upper: Rational, a: number, slope: number): string {
  const lowerDen: number = phaseDenominator(lower);
  const upperDen: number = phaseDenominator(upper);
  if (lowerDen === 0 || upperDen === 0) {
    return '';
  }
  const commonDen: number = lcm(lowerDen, upperDen);
  const lowerNumerator: number = phaseNumerator(lower) * (commonDen / lowerDen);
  const upperNumerator: number = phaseNumerator(upper) * (commonDen / upperDen);
  const coefficient: number = a * commonDen;
  const denominator: number = commonDen * slope;
  return '(' + rawFamily(coefficient, lowerNumerator, denominator) + ', '
    + rawFamily(coefficient, upperNumerator, denominator) + '), n₁ ∈ ℤ';
}

/** φ 对应的 x = π(an₁ + q)/k 文本 */
function shiftedFamily(q: Rational, a: number, slope: number): string {
  const denominator: number = phaseDenominator(q);
  if (denominator === 0) {
    return '';
  }
  return familyText(a * denominator, phaseNumerator(q), denominator * slope);
}

/**
 * 极点周期族文本（供复合定义域分析复用）。
 *
 * tan/sec 的极点在 u = π/2 + πn，cot/csc 在 u = πn；对仿射参数 u = kx + φπ
 * 解出 x 族文本。k=1 且 φ=0 时采用原版复合面板拼写（πn₁ + π/2，∀n₁ ∈ ℤ）；
 * 其余情形与三角周期族约定一致（familyText 拼写）。无法精确表达时返回 null。
 */
export function poleDomainFamily(name: string, argument: ExprNode): string | null {
  const halfPiOdd: boolean = name === 'tan' || name === 'sec';
  const base: boolean = name === 'cot' || name === 'csc';
  if (!halfPiOdd && !base) {
    return null;
  }

  const linear: TrigLinear | null = linearPhase(argument);
  if (linear !== null) {
    const slope: number = linear.slope;
    const phase: Rational = linear.phase;
    if (slope === 1 && phase.isZero()) {
      return halfPiOdd ? 'x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ' : 'x ≠ πn₁, ∀n₁ ∈ ℤ';
    }
    const r: Rational = phaseModuloOne(phase);
    const r2: Rational = phaseModuloTwo(phase);
    const half: Rational = new Rational(1n, 2n);
    const asymptotePhase: Rational = halfPiOdd ? half.subtract(r2) : r.negate();
    const text: string = shiftedFamily(asymptotePhase, 1, slope);
    return text.length > 0 ? 'x ≠ ' + text + ', ∀n₁ ∈ ℤ' : null;
  }

  // 纯有理斜率 k（无相位）：x = π(n + c)/k，c = 1/2（tan/sec）或 0（cot/csc）
  const affine: AffineParameter | null = parseAffine(argument);
  if (affine !== null && affine.offset.isZero()) {
    const slopeValue: number = affine.slope.toNumber();
    if (isFinite(slopeValue) && slopeValue > 0 && slopeValue <= MAX_TRIG_SLOPE
      && affine.slope.denominator <= 12n && affine.slope.numerator <= 144n) {
      // k = p/q：x = π·q·(n + c)/p；c = a₁/b₁ → 文本 π(q·b₁·n + q·a₁)/(b₁·p)
      const p: number = Number(affine.slope.numerator);
      const q: number = Number(affine.slope.denominator);
      const constNum: number = halfPiOdd ? q : 0;          // q·a₁，c = 1/2 或 0
      const constDen: number = halfPiOdd ? 2 : 1;          // b₁
      const familyDen: number = constDen * p;              // b₁·p
      const text: string = familyText(q * constDen, constNum, familyDen);
      return text.length > 0 ? 'x ≠ ' + text + ', ∀n₁ ∈ ℤ' : null;
    }
  }

  // 更一般的精确系数斜率（e、√n、π 吸收或组合系数；相位可带 e/√n 项）
  const general: GeneralLinear | null = parseGeneralLinear(argument);
  if (general === null) {
    return null;
  }
  const mValue: Rational = Rational.one().divide(general.k);
  const halfPi: Rational = new Rational(1n, 2n);
  const family: string = familyIn(general.lambdaIsPi, general.unitKind, general.unitIndex,
    mValue, general.pi, general.rad, Rational.one(), halfPiOdd ? halfPi : Rational.zero(),
    general.phaseUnitKind, general.phaseUnitIndex, general.phaseUnitCoeff);
  return family.length > 0 ? 'x ≠ ' + family + ', ∀n₁ ∈ ℤ' : null;
}

/** π(an₁ + b)/d 的文本；自动约分并省略不必要的括号（供复合模块复用）。
 *  variable 为族变量名（默认 n₁；复合 arctan 族用 m₁ 等）。 */
export function familyText(a: number, b: number, d: number, variable: string = 'n₁'): string {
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
    return denominator === 1 ? 'π' + variable : 'π' + variable + '/' + denominator.toString();
  }
  if (numeratorA !== 0 && numeratorB === 0) {
    const head: string = numeratorA.toString() + 'π' + variable;
    return denominator === 1 ? head : head + '/' + denominator.toString();
  }
  let expression: string;
  if (numeratorA === 0) {
    expression = numeratorB.toString();
  } else {
    expression = numeratorA === 1 ? variable : numeratorA.toString() + variable;
    if (numeratorB > 0) {
      expression += ' + ' + numeratorB.toString();
    } else if (numeratorB < 0) {
      expression += ' − ' + Math.abs(numeratorB).toString();
    }
  }
  if (denominator === 1) {
    if (numeratorA !== 0 && numeratorB === 0) {
      return expression === variable ? 'π' + variable : numeratorA.toString() + 'π' + variable;
    }
    return 'π(' + expression + ')';
  }
  return 'π(' + expression + ')/' + denominator.toString();
}

/** sin/cos 周期 2π/k、tan 周期 π/k 的文本（供复合模块复用） */
export function periodText(slope: number, tan: boolean): string {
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

/** sec/csc/cot 的 k·x + φ 周期族数据 */
function buildReciprocalScaled(name: string, slope: number, phase: Rational,
  data: GraphAnalysisData, overrides: AnalysisTextOverrides): void {
  const r: Rational = phaseModuloOne(phase);
  const r2: Rational = phaseModuloTwo(phase);
  const half: Rational = new Rational(1n, 2n);
  const one: Rational = Rational.one();
  const cot: boolean = name === 'cot';
  data.domain = null;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.periodicity = periodText(slope, cot);

  if (cot) {
    data.range = IntervalSet.all();
    data.parity = phaseIsMultipleOfPi(phase) || phaseIsHalfPiOdd(phase)
      ? PARITY_ODD : PARITY_NEITHER;
    overrides.range = 'y ∈ ℝ';
  } else {
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    if (name === 'sec') {
      data.parity = phaseIsMultipleOfPi(phase) ? PARITY_EVEN
        : phaseIsHalfPiOdd(phase) ? PARITY_ODD : PARITY_NEITHER;
    } else {
      data.parity = phaseIsMultipleOfPi(phase) ? PARITY_ODD
        : phaseIsHalfPiOdd(phase) ? PARITY_EVEN : PARITY_NEITHER;
    }
    overrides.range = 'y ∈ (-∞, -1] ∪ [1, ∞)';
  }

  const asymptotePhase: Rational = cot ? r.negate()
    : (name === 'sec' ? half.subtract(r2) : r2.negate());
  const asymptoteText: string = shiftedFamily(asymptotePhase, 1, slope);
  overrides.domain = 'x ≠ ' + asymptoteText + ', n₁ ∈ ℤ';
  overrides.verticalAsymptotes = ['x = ' + asymptoteText + ', n₁ ∈ ℤ'];

  if (cot) {
    overrides.xIntercepts = ['x = ' + shiftedFamily(half.subtract(r), 1, slope) + ', n₁ ∈ ℤ'];
    overrides.inflections = [pointText(shiftedFamily(half.subtract(r), 1, slope), '0')];
    overrides.minima = [];
    overrides.maxima = [];
    overrides.monotoneRows = [
      new AnalysisGridRow(shiftedIntervalText(r.negate(), one.subtract(r), 1, slope),
        MONOTONE_DECREASING),
    ];
    const sine: number = Math.sin(Math.PI * phase.toNumber());
    data.yIntercept = Math.abs(sine) < 1e-12 ? null : Math.cos(Math.PI * phase.toNumber()) / sine;
    if (data.yIntercept === null) {
      overrides.yIntercepts = [];
    } else {
      overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    }
    return;
  }

  overrides.xIntercepts = [];
  overrides.inflections = [];
  overrides.minima = [];
  overrides.maxima = [];
  const rows: AnalysisGridRow[] = [];
  if (name === 'sec') {
    overrides.minima = [pointText(shiftedFamily(r2.negate(), 2, slope), '1')];
    overrides.maxima = [pointText(shiftedFamily(one.subtract(r2), 2, slope), '−1')];
    rows.push(new AnalysisGridRow(shiftedIntervalText(r2.negate(), half.subtract(r2), 2, slope),
      MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(half.subtract(r2), one.subtract(r2), 2, slope),
      MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(one.subtract(r2),
      new Rational(3n, 2n).subtract(r2), 2, slope), MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(new Rational(3n, 2n).subtract(r2),
      new Rational(2n).subtract(r2), 2, slope), MONOTONE_DECREASING));
  } else {
    overrides.minima = [pointText(shiftedFamily(half.subtract(r2), 2, slope), '1')];
    overrides.maxima = [pointText(shiftedFamily(new Rational(3n, 2n).subtract(r2), 2, slope), '−1')];
    rows.push(new AnalysisGridRow(shiftedIntervalText(r2.negate(), half.subtract(r2), 2, slope),
      MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(half.subtract(r2), one.subtract(r2), 2, slope),
      MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(one.subtract(r2),
      new Rational(3n, 2n).subtract(r2), 2, slope), MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow(shiftedIntervalText(new Rational(3n, 2n).subtract(r2),
      new Rational(2n).subtract(r2), 2, slope), MONOTONE_DECREASING));
  }
  overrides.monotoneRows = rows;

  if (name === 'sec') {
    const cosine: number = Math.cos(Math.PI * phase.toNumber());
    if (Math.abs(cosine) < 1e-12) {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    } else {
      data.yIntercept = 1 / cosine;
      overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    }
  } else {
    const sine: number = Math.sin(Math.PI * phase.toNumber());
    if (Math.abs(sine) < 1e-12) {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    } else {
      data.yIntercept = 1 / sine;
      overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    }
  }
}

/** k·x + φ（φ ≠ 0）的周期族数据 */
function buildPhaseShifted(name: string, slope: number, phase: Rational,
  data: GraphAnalysisData, overrides: AnalysisTextOverrides): void {
  const r: Rational = phaseModuloOne(phase);
  const half: Rational = new Rational(1n, 2n);
  const one: Rational = Rational.one();
  const tan: boolean = name === 'tan';
  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.periodicity = periodText(slope, tan);

  if (tan) {
    data.domain = null;
    data.range = IntervalSet.all();
    data.parity = phaseIsMultipleOfPi(phase) || phaseIsHalfPiOdd(phase) ? PARITY_ODD : PARITY_NEITHER;
    const asymptotePhase: Rational = half.subtract(r);
    const asymptoteText: string = shiftedFamily(asymptotePhase, 1, slope);
    overrides.domain = 'x ≠ ' + asymptoteText + ', n₁ ∈ ℤ';
    overrides.range = 'y ∈ ℝ';
    overrides.xIntercepts = ['x = ' + shiftedFamily(r.negate(), 1, slope) + ', n₁ ∈ ℤ'];
    overrides.verticalAsymptotes = ['x = ' + asymptoteText + ', n₁ ∈ ℤ'];
    overrides.inflections = [pointText(shiftedFamily(r.negate(), 1, slope), '0')];
    overrides.minima = [];
    overrides.maxima = [];
    const lower: Rational = new Rational(-1n, 2n).subtract(r);
    overrides.monotoneRows = [
      new AnalysisGridRow(shiftedIntervalText(lower, asymptotePhase, 1, slope), MONOTONE_INCREASING),
    ];
    if (phaseIsHalfPiOdd(phase)) {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    } else {
      const value: number = Math.tan(Math.PI * phase.toNumber());
      data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
      overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
    }
    return;
  }

  // sin/cos 周期 2π：相位按 mod 2 归一，避免相位 ≥ π 时极值翻转丢失
  const r2: Rational = phaseModuloTwo(phase);
  data.domain = IntervalSet.all();
  data.range = IntervalSet.closed(-1, 1);
  overrides.domain = 'x ∈ ℝ';
  overrides.range = 'y ∈ [-1, 1]';
  overrides.verticalAsymptotes = [];
  if (name === 'sin') {
    const zero: Rational = r2.negate();
    const maximum: Rational = half.subtract(r2);
    const minimum: Rational = new Rational(3n, 2n).subtract(r2);
    overrides.xIntercepts = ['x = ' + shiftedFamily(zero, 1, slope) + ', n₁ ∈ ℤ'];
    overrides.maxima = [pointText(shiftedFamily(maximum, 2, slope), '1')];
    overrides.minima = [pointText(shiftedFamily(minimum, 2, slope), '−1')];
    overrides.inflections = [pointText(shiftedFamily(zero, 1, slope), '0')];
    overrides.monotoneRows = [
      new AnalysisGridRow(shiftedIntervalText(maximum, minimum, 2, slope), MONOTONE_DECREASING),
      new AnalysisGridRow(shiftedIntervalText(minimum, maximum.add(new Rational(2n)), 2, slope),
        MONOTONE_INCREASING),
    ];
    data.parity = phaseIsMultipleOfPi(phase) ? PARITY_ODD
      : phaseIsHalfPiOdd(phase) ? PARITY_EVEN : PARITY_NEITHER;
    const value: number = Math.sin(Math.PI * phase.toNumber());
    data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
    overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
    return;
  }

  // cos
  const maximum: Rational = r2.negate();
  const minimum: Rational = one.subtract(r2);
  const zero: Rational = half.subtract(r2);
  overrides.xIntercepts = ['x = ' + shiftedFamily(zero, 1, slope) + ', n₁ ∈ ℤ'];
  overrides.maxima = [pointText(shiftedFamily(maximum, 2, slope), '1')];
  overrides.minima = [pointText(shiftedFamily(minimum, 2, slope), '−1')];
  overrides.inflections = [pointText(shiftedFamily(zero, 1, slope), '0')];
  overrides.monotoneRows = [
    new AnalysisGridRow(shiftedIntervalText(maximum, minimum, 2, slope), MONOTONE_DECREASING),
    new AnalysisGridRow(shiftedIntervalText(minimum, maximum.add(new Rational(2n)), 2, slope),
      MONOTONE_INCREASING),
  ];
  data.parity = phaseIsMultipleOfPi(phase) ? PARITY_EVEN
    : phaseIsHalfPiOdd(phase) ? PARITY_ODD : PARITY_NEITHER;
  const value: number = Math.cos(Math.PI * phase.toNumber());
  data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
  overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
}

/** 双单位常数相位：φ = π·pi + rad */
/** 双单位标量：值 = unit·(π·pi + rad)；unit 为 1、e 或 √n（基础无理数） */
export class DualPhase {
  readonly unitKind: string;
  readonly unitIndex: number;
  readonly pi: Rational;
  readonly rad: Rational;

  constructor(unitKind: string, unitIndex: number, pi: Rational, rad: Rational) {
    this.unitKind = unitKind;
    this.unitIndex = unitIndex;
    this.pi = pi;
    this.rad = rad;
  }
}

/** 广义线性参数 k·x + φ；斜率 k = unit·λ·K（λ 为 π 或 1），
 *  φ = π·pi + rad + phaseUnit·phaseUnitCoeff（相位可带一个 e/√n 项） */
export class GeneralLinear {
  readonly lambdaIsPi: boolean;
  readonly unitKind: string;
  readonly unitIndex: number;
  readonly k: Rational;
  readonly pi: Rational;
  readonly rad: Rational;
  readonly phaseUnitKind: string;
  readonly phaseUnitIndex: number;
  readonly phaseUnitCoeff: Rational;

  constructor(lambdaIsPi: boolean, unitKind: string, unitIndex: number, k: Rational,
    pi: Rational, rad: Rational, phaseUnitKind: string = 'none',
    phaseUnitIndex: number = 0, phaseUnitCoeff: Rational = Rational.zero()) {
    this.lambdaIsPi = lambdaIsPi;
    this.unitKind = unitKind;
    this.unitIndex = unitIndex;
    this.k = k;
    this.pi = pi;
    this.rad = rad;
    this.phaseUnitKind = phaseUnitKind;
    this.phaseUnitIndex = phaseUnitIndex;
    this.phaseUnitCoeff = phaseUnitCoeff;
  }
}

function isIntegerRational(value: Rational): boolean {
  return value.denominator === 1n;
}

/** π·r 的文本（r > 0）：π、nπ、π/d、nπ/d（供复合模块复用） */
export function piTimesText(r: Rational): string {
  const numerator: number = Number(r.numerator);
  const denominator: number = Number(r.denominator);
  if (denominator === 1) {
    return numerator === 1 ? 'π' : numerator.toString() + 'π';
  }
  if (numerator === 1) {
    return 'π/' + denominator.toString();
  }
  return numerator.toString() + 'π/' + denominator.toString();
}

function bigAbs(value: bigint): bigint {
  return value < 0n ? -value : value;
}

function bigGcdPair(a: bigint, b: bigint): bigint {
  let x: bigint = bigAbs(a);
  let y: bigint = bigAbs(b);
  while (y !== 0n) {
    const t: bigint = x % y;
    x = y;
    y = t;
  }
  return x;
}

/**
 * x = π·coeffA·n₁ + π·offsetPi + offsetRad 的族文本（供复合模块复用）。
 * offsetRad 是弧度制常数（如 sin(x+1) 的 −1），非零时追加 " + c" / " − c"。
 */
export function familyFrom(coeffA: Rational, offsetPi: Rational, offsetRad: Rational): string {
  const commonDen: bigint = coeffA.denominator
    / bigGcdPair(coeffA.denominator, offsetPi.denominator) * offsetPi.denominator;
  const a: number = Number(coeffA.numerator * (commonDen / coeffA.denominator));
  const b: number = Number(offsetPi.numerator * (commonDen / offsetPi.denominator));
  const d: number = Number(commonDen);
  if (!isFinite(a) || !isFinite(b) || !isFinite(d)) {
    return '';
  }
  const base: string = familyText(a, b, d);
  if (offsetRad.isZero()) {
    return base;
  }
  const sign: string = offsetRad.numerator < 0n ? ' − ' : ' + ';
  return base + sign + offsetRad.abs().toString();
}

export function plainRationalText(value: Rational): string {
  const text: string = value.toString();
  return text.startsWith('-') ? '−' + text.slice(1) : text;
}

function unitValue(kind: string, index: number): number {
  if (kind === 'e') {
    return Math.E;
  }
  if (kind === 'sqrt') {
    return Math.sqrt(index);
  }
  return 1;
}

/** 相位在 x = 0 处的数值：π·pi + rad + U·phaseUnitCoeff */
function phaseNumber(pi: Rational, rad: Rational, phaseUnitKind: string,
  phaseUnitIndex: number, phaseUnitCoeff: Rational): number {
  return Math.PI * pi.toNumber() + rad.toNumber()
    + unitValue(phaseUnitKind, phaseUnitIndex) * phaseUnitCoeff.toNumber();
}

/**
 * 项文本：值 = [coeff]·[π?]·[√n?]·[n₁?] / [e?] 或 / [n]。
 * coeff 分子进分子、分母进分母；√n 有理化进分子（分母乘 n）；e 留在分母。
 * 有理系数与单位分母一起约分（如 2π√2/2 → π√2）。
 */
function termText(hasPi: boolean, unitKind: string, unitIndex: number,
  coeff: Rational, hasN: boolean): string {
  const rawNum: number = Number(coeff.numerator);
  const rawDen: number = Number(coeff.denominator);
  if (!isFinite(rawNum) || !isFinite(rawDen) || rawDen === 0) {
    return '';
  }
  const unitDen: number = unitKind === 'sqrt' ? unitIndex : 1;
  const divisor: number = gcd(Math.abs(rawNum), rawDen * unitDen);
  const cNum: number = rawNum / divisor;
  const cDen: number = (rawDen * unitDen) / divisor;
  const numParts: string[] = [];
  const numWouldBeEmpty: boolean = !hasPi && unitKind !== 'sqrt' && !hasN;
  if (cNum !== 1 || numWouldBeEmpty) {
    numParts.push(cNum.toString());
  }
  if (hasPi) {
    numParts.push('π');
  }
  if (unitKind === 'sqrt') {
    numParts.push('√' + unitIndex.toString());
  }
  if (hasN) {
    numParts.push('n₁');
  }
  const num: string = numParts.join('');
  const denParts: string[] = [];
  if (unitKind === 'e') {
    if (cDen !== 1) {
      denParts.push(cDen.toString());
    }
    denParts.push('e');
  } else if (cDen !== 1) {
    denParts.push(cDen.toString());
  }
  if (denParts.length === 0) {
    return num;
  }
  const denText: string = denParts.join('');
  return num + '/' + (denParts.length > 1 ? '(' + denText + ')' : denText);
}

/** 相位单位项文本：coeff·U（U = e 或 √n），如 'e'、'e/2'、'2√2' */
function phaseUnitText(unitKind: string, unitIndex: number, coeff: Rational): string {
  if (unitKind === 'none') {
    return plainRationalText(coeff);
  }
  const cNum: number = Number(coeff.numerator);
  const cDen: number = Number(coeff.denominator);
  if (!isFinite(cNum) || !isFinite(cDen) || cDen === 0) {
    return '';
  }
  const unit: string = unitKind === 'e' ? 'e' : '√' + unitIndex.toString();
  if (cNum === 1 && cDen === 1) {
    return unit;
  }
  if (cNum === 1) {
    return unit + '/' + cDen.toString();
  }
  if (cDen === 1) {
    return cNum.toString() + unit;
  }
  return cNum.toString() + unit + '/' + cDen.toString();
}

/** λ = π 时斜率吸收 π，族文本落在纯数字空间：x = a·n₁ + b（a,b 为有理数） */
function plainFamilyFrom(coeff: Rational, offset: Rational): string {
  const numerator: number = Number(coeff.numerator);
  const denominator: number = Number(coeff.denominator);
  const base: string = denominator === 1
    ? (numerator === 1 ? 'n₁' : numerator.toString() + 'n₁')
    : (numerator === 1 ? 'n₁/' + denominator.toString()
      : numerator.toString() + 'n₁/' + denominator.toString());
  if (offset.isZero()) {
    return base;
  }
  const sign: string = offset.numerator < 0n ? ' − ' : ' + ';
  return base + sign + plainRationalText(offset.abs());
}

/**
 * θ 空间族 θ = coeffTheta·n₁ + offsetTheta 映射到 x = (θ − φ)/(unit·λ·K)：
 * unit = 1 → λ=1 走 familyFrom（π 族 + 弧度偏移）、λ=π 走 plainFamilyFrom；
 * unit = e/√n → λ=π 要求 R = 0（上游保证）；λ=1 时弧度偏移 −R/(unit·K) 作为无 π 的第三项。
 */
export function familyIn(lambdaIsPi: boolean, unitKind: string, unitIndex: number, m: Rational,
  pi: Rational, rad: Rational, coeffTheta: Rational, offsetTheta: Rational,
  phaseUnitKind: string = 'none', phaseUnitIndex: number = 0,
  phaseUnitCoeff: Rational = Rational.zero()): string {
  const a: Rational = m.multiply(coeffTheta);
  const b: Rational = m.multiply(offsetTheta.subtract(pi));
  let text: string;
  if (unitKind === 'none') {
    if (lambdaIsPi) {
      // λ = π 时相位单位项已被 generalLinearFrom 拒绝
      return plainFamilyFrom(a, b);
    }
    text = familyFrom(a, b, rad.multiply(m).negate());
  } else {
    const hasPi: boolean = !lambdaIsPi;
    text = termText(hasPi, unitKind, unitIndex, a, true);
    if (!b.isZero()) {
      text += b.numerator < 0n ? ' − ' : ' + ';
      text += termText(hasPi, unitKind, unitIndex, b.abs(), false);
    }
    const radTerm: Rational = rad.multiply(m);
    if (!radTerm.isZero()) {
      text += radTerm.numerator < 0n ? ' + ' : ' − ';
      text += termText(false, unitKind, unitIndex, radTerm.abs(), false);
    }
  }
  return appendPhaseUnitText(text, m, unitKind, unitIndex,
    phaseUnitKind, phaseUnitIndex, phaseUnitCoeff);
}

/** 追加相位单位项 −U·C·m；斜率单位与相位单位相同时退化为有理偏移（e/(e·k) = 1/k） */
function appendPhaseUnitText(text: string, m: Rational, unitKind: string, unitIndex: number,
  phaseUnitKind: string, phaseUnitIndex: number, phaseUnitCoeff: Rational): string {
  if (phaseUnitKind === 'none' || phaseUnitCoeff.isZero()) {
    return text;
  }
  const term: Rational = m.multiply(phaseUnitCoeff);
  if (term.isZero()) {
    return text;
  }
  const sign: string = term.numerator < 0n ? ' + ' : ' − ';
  if (unitKind === phaseUnitKind && unitIndex === phaseUnitIndex) {
    return text + sign + plainRationalText(term.abs());
  }
  return text + sign + phaseUnitText(phaseUnitKind, phaseUnitIndex, term.abs());
}

/** 周期文本：λ=π → 纯数字或带 √n；λ=1 → π 族或 π/unit */
export function periodTextFor(lambdaIsPi: boolean, unitKind: string, unitIndex: number,
  value: Rational): string {
  if (unitKind === 'none') {
    return lambdaIsPi ? plainRationalText(value) : piTimesText(value);
  }
  return termText(!lambdaIsPi, unitKind, unitIndex, value, false);
}

/** 校验双单位斜率：π 倍数与弧度系数不得同时出现；0 < k ≤ 12；√n 指数 2..99 */
function validSlopeDual(k: DualPhase): boolean {
  if (!k.pi.isZero() && !k.rad.isZero()) {
    return false;
  }
  const value: number = unitValue(k.unitKind, k.unitIndex)
    * (Math.PI * k.pi.toNumber() + k.rad.toNumber());
  if (!isFinite(value) || value <= 0 || value > MAX_TRIG_SLOPE) {
    return false;
  }
  if (k.unitKind === 'sqrt' && (k.unitIndex < 2 || k.unitIndex > 99)) {
    return false;
  }
  if (k.pi.denominator > 12n || bigAbs(k.pi.numerator) > 48n) {
    return false;
  }
  if (k.rad.denominator > 12n || bigAbs(k.rad.numerator) > 144n) {
    return false;
  }
  return true;
}

/** 识别 k·x / x·k / x/k / (π/2)·x / πx / 2πx 等线性斜率（双单位标量 × x） */
function kxDualPart(node: ExprNode): DualPhase | null {
  if (node instanceof VariableNode) {
    return node.name === 'x'
      ? new DualPhase('none', 0, Rational.zero(), Rational.one()) : null;
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    if (node.right instanceof VariableNode && node.right.name === 'x') {
      const scalar: DualPhase | null = dualPhaseOf(node.left);
      if (scalar !== null) {
        return scalar;
      }
    }
    if (node.left instanceof VariableNode && node.left.name === 'x') {
      const scalar: DualPhase | null = dualPhaseOf(node.right);
      if (scalar !== null) {
        return scalar;
      }
    }
    return null;
  }
  if (node instanceof BinaryNode && node.operator === '/') {
    if (node.right instanceof NumberNode && !node.right.value.isZero()) {
      const left: DualPhase | null = kxDualPart(node.left);
      if (left === null) {
        return null;
      }
      return new DualPhase(left.unitKind, left.unitIndex,
        left.pi.divide(node.right.value), left.rad.divide(node.right.value));
    }
  }
  return null;
}

/** 常数表达式 → 双单位标量（π 倍数部分 + 弧度部分 + e/√n 单位；供复合模块复用） */
export function dualPhaseOf(node: ExprNode): DualPhase | null {
  if (node instanceof ConstantNode) {
    if (node.name === 'pi') {
      return new DualPhase('none', 0, Rational.one(), Rational.zero());
    }
    if (node.name === 'e') {
      return new DualPhase('e', 0, Rational.zero(), Rational.one());
    }
    return null;
  }
  if (node instanceof NumberNode) {
    return new DualPhase('none', 0, Rational.zero(), node.value);
  }
  if (node instanceof FunctionNode && node.name === 'sqrt') {
    // √n（n 为 2..99 的非完全平方数整数）作为无理数单位
    if (!(node.argument instanceof NumberNode)) {
      return null;
    }
    const n: number = Number(node.argument.value.numerator);
    if (!isFinite(n) || !Number.isInteger(n) || n < 2 || n > 99
      || node.argument.value.denominator !== 1n) {
      return null;
    }
    const root: number = Math.round(Math.sqrt(n));
    if (root * root === n) {
      return null;
    }
    return new DualPhase('sqrt', n, Rational.zero(), Rational.one());
  }
  if (node instanceof UnaryNode) {
    const inner: DualPhase | null = dualPhaseOf(node.operand);
    if (inner === null) {
      return null;
    }
    if (node.operator === '-') {
      return new DualPhase(inner.unitKind, inner.unitIndex,
        inner.pi.negate(), inner.rad.negate());
    }
    return node.operator === '+' ? inner : null;
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  if (node.operator === '+' || node.operator === '-') {
    const left: DualPhase | null = dualPhaseOf(node.left);
    const right: DualPhase | null = dualPhaseOf(node.right);
    if (left === null || right === null || left.unitKind !== right.unitKind
      || left.unitIndex !== right.unitIndex) {
      return null;
    }
    const pi: Rational = node.operator === '+'
      ? left.pi.add(right.pi) : left.pi.subtract(right.pi);
    const rad: Rational = node.operator === '+'
      ? left.rad.add(right.rad) : left.rad.subtract(right.rad);
    return new DualPhase(left.unitKind, left.unitIndex, pi, rad);
  }
  if (node.operator === '*') {
    const left: DualPhase | null = dualPhaseOf(node.left);
    const right: DualPhase | null = dualPhaseOf(node.right);
    if (left === null || right === null) {
      return null;
    }
    if (left.unitKind !== 'none' && right.unitKind !== 'none') {
      return null;
    }
    if (!left.pi.isZero() && !right.pi.isZero()) {
      return null;
    }
    const unitKind: string = left.unitKind === 'none' ? right.unitKind : left.unitKind;
    const unitIndex: number = left.unitKind === 'none' ? right.unitIndex : left.unitIndex;
    const pi: Rational = left.pi.multiply(right.rad).add(right.pi.multiply(left.rad));
    return new DualPhase(unitKind, unitIndex, pi, left.rad.multiply(right.rad));
  }
  if (node.operator === '/') {
    const left: DualPhase | null = dualPhaseOf(node.left);
    const right: DualPhase | null = dualPhaseOf(node.right);
    if (left === null || right === null || right.unitKind !== 'none'
      || !right.pi.isZero() || right.rad.isZero()) {
      return null;
    }
    return new DualPhase(left.unitKind, left.unitIndex,
      left.pi.divide(right.rad), left.rad.divide(right.rad));
  }
  return null;
}

/** 相位须无单位（π 分数与弧度常数可混合），或带一个不含 π 的 e/√n 项 */
function validPhase(phase: DualPhase): boolean {
  if (phase.unitKind === 'none') {
    return Math.abs(phase.pi.toNumber()) <= 1000000 && phase.pi.denominator <= 1000n
      && Math.abs(phase.rad.toNumber()) <= 1000000 && phase.rad.denominator <= 1000n;
  }
  // 单位相位项：只接受系数形式 c·e / c·√n（πe 这类没有简洁族文本）
  return phase.pi.isZero() && !phase.rad.isZero()
    && Math.abs(phase.rad.toNumber()) <= 1000000 && phase.rad.denominator <= 1000n;
}

/**
 * π 吸收斜率（λ=π）时相位不得含弧度部分或 e/√n 单位项：x = (θ − π·P − R − U·C)/π 会出现
 * 1/π 或 U/π，无法写成简洁族文本，直接拒绝交给数值兜底。
 */
function generalLinearFrom(lambdaIsPi: boolean, unitKind: string, unitIndex: number,
  k: Rational, pi: Rational, rad: Rational, phaseUnitKind: string = 'none',
  phaseUnitIndex: number = 0, phaseUnitCoeff: Rational = Rational.zero()): GeneralLinear | null {
  if (lambdaIsPi && (!rad.isZero() || phaseUnitKind !== 'none')) {
    return null;
  }
  // 斜率单位与相位单位不同时族文本只能容纳一个单位（如 sin(√2·x + e) 不可表达）
  if (unitKind !== 'none' && phaseUnitKind !== 'none'
    && (unitKind !== phaseUnitKind || unitIndex !== phaseUnitIndex)) {
    return null;
  }
  return new GeneralLinear(lambdaIsPi, unitKind, unitIndex, k, pi, rad,
    phaseUnitKind, phaseUnitIndex, phaseUnitCoeff);
}

/** 广义线性按标量缩放：斜率与相位同时乘 c（保持 λ/单位表示） */
function scaleGeneralLinear(inner: GeneralLinear, scalar: DualPhase): GeneralLinear | null {
  if (scalar.unitKind !== 'none') {
    return null;
  }
  if (!scalar.pi.isZero()) {
    // 标量含 π：inner 斜率须为有理数、相位须无 π 分量，否则出现 π²；
    // φ = π·s·R，斜率升为 λ = π 的 π·s·k；相位单位项会产生 U·π，不支持
    if (inner.lambdaIsPi || !inner.pi.isZero() || !scalar.rad.isZero()
      || inner.phaseUnitKind !== 'none') {
      return null;
    }
    return generalLinearFrom(true, inner.unitKind, inner.unitIndex,
      inner.k.multiply(scalar.pi), inner.rad.multiply(scalar.pi), Rational.zero());
  }
  const lambdaIsPi: boolean = inner.lambdaIsPi;
  const k: Rational = inner.k.multiply(scalar.rad);
  const pi: Rational = inner.pi.multiply(scalar.rad);
  const rad: Rational = inner.rad.multiply(scalar.rad);
  const phaseUnitCoeff: Rational = inner.phaseUnitCoeff.multiply(scalar.rad);
  if (!validSlopeRational(lambdaIsPi, inner.unitKind, inner.unitIndex, k)) {
    return null;
  }
  if (Math.abs(pi.toNumber()) > 1000000 || pi.denominator > 1000n
    || Math.abs(rad.toNumber()) > 1000000 || rad.denominator > 1000n
    || Math.abs(phaseUnitCoeff.toNumber()) > 1000000
    || phaseUnitCoeff.denominator > 1000n) {
    return null;
  }
  return generalLinearFrom(lambdaIsPi, inner.unitKind, inner.unitIndex, k, pi, rad,
    inner.phaseUnitKind, inner.phaseUnitIndex, phaseUnitCoeff);
}

function validSlopeRational(lambdaIsPi: boolean, unitKind: string, unitIndex: number,
  k: Rational): boolean {
  const piPart: Rational = lambdaIsPi ? k : Rational.zero();
  const radPart: Rational = lambdaIsPi ? Rational.zero() : k;
  return validSlopeDual(new DualPhase(unitKind, unitIndex, piPart, radPart));
}

/** 线性项叠加常数相位：相位须无单位或带一个 e/√n 项，合成后满足规模限制 */
function combineLinearPhase(lin: GeneralLinear, phase: DualPhase, add: boolean): GeneralLinear | null {
  let pi: Rational = lin.pi;
  let rad: Rational = lin.rad;
  if (phase.unitKind === 'none') {
    pi = add ? lin.pi.add(phase.pi) : lin.pi.subtract(phase.pi);
    rad = add ? lin.rad.add(phase.rad) : lin.rad.subtract(phase.rad);
  }
  // 单位相位（e/√n）的相位分量是单位系数，不能并入弧度常数
  if (Math.abs(pi.toNumber()) > 1000000 || pi.denominator > 1000n
    || Math.abs(rad.toNumber()) > 1000000 || rad.denominator > 1000n) {
    return null;
  }
  let phaseUnitKind: string = lin.phaseUnitKind;
  let phaseUnitIndex: number = lin.phaseUnitIndex;
  let phaseUnitCoeff: Rational = lin.phaseUnitCoeff;
  if (phase.unitKind !== 'none') {
    // 只支持相位里出现一个同种单位项（e 或同一个 √n）；该项不含 π 因子
    if (phaseUnitKind !== 'none'
      && (phaseUnitKind !== phase.unitKind || phaseUnitIndex !== phase.unitIndex)) {
      return null;
    }
    phaseUnitKind = phase.unitKind;
    phaseUnitIndex = phase.unitIndex;
    const contribution: Rational = add ? phase.rad : phase.rad.negate();
    phaseUnitCoeff = phaseUnitCoeff.add(contribution);
    if (Math.abs(phaseUnitCoeff.toNumber()) > 1000000
      || phaseUnitCoeff.denominator > 1000n) {
      return null;
    }
  }
  return generalLinearFrom(lin.lambdaIsPi, lin.unitKind, lin.unitIndex, lin.k, pi, rad,
    phaseUnitKind, phaseUnitIndex, phaseUnitCoeff);
}

const MAX_LINEAR_DEPTH: number = 4;

/** 解析 k·x + φ 的广义形式（斜率可为 π 倍数/有理数/e/√n 倍；相位无单位） */
export function parseGeneralLinear(node: ExprNode, depth: number = 0): GeneralLinear | null {
  if (depth > MAX_LINEAR_DEPTH) {
    return null;
  }
  const direct: DualPhase | null = kxDualPart(node);
  if (direct !== null && validSlopeDual(direct)) {
    return generalLinearFrom(!direct.pi.isZero(), direct.unitKind, direct.unitIndex,
      direct.pi.isZero() ? direct.rad : direct.pi, Rational.zero(), Rational.zero());
  }
  if (node instanceof BinaryNode && (node.operator === '+' || node.operator === '-')) {
    const leftLinear: GeneralLinear | null = parseGeneralLinear(node.left, depth + 1);
    if (leftLinear !== null) {
      const phase: DualPhase | null = dualPhaseOf(node.right);
      if (phase !== null && validPhase(phase)) {
        return combineLinearPhase(leftLinear, phase, node.operator === '+');
      }
    }
    if (node.operator === '+') {
      const rightLinear: GeneralLinear | null = parseGeneralLinear(node.right, depth + 1);
      if (rightLinear !== null) {
        const phase: DualPhase | null = dualPhaseOf(node.left);
        if (phase !== null && validPhase(phase)) {
          return combineLinearPhase(rightLinear, phase, true);
        }
      }
    }
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    // c·(kx + φ)：分配律，支持 π(x+1)、2(x−1) 等写法
    const leftScalar: DualPhase | null = dualPhaseOf(node.left);
    if (leftScalar !== null && validPhase(leftScalar)) {
      const inner: GeneralLinear | null = parseGeneralLinear(node.right, depth + 1);
      if (inner !== null) {
        return scaleGeneralLinear(inner, leftScalar);
      }
    }
    const rightScalar: DualPhase | null = dualPhaseOf(node.right);
    if (rightScalar !== null && validPhase(rightScalar)) {
      const inner: GeneralLinear | null = parseGeneralLinear(node.left, depth + 1);
      if (inner !== null) {
        return scaleGeneralLinear(inner, rightScalar);
      }
    }
  }
  if (node instanceof BinaryNode && node.operator === '/') {
    // (kx + φ)/c：c 为纯有理常数
    const divisor: DualPhase | null = dualPhaseOf(node.right);
    if (divisor !== null && divisor.unitKind === 'none' && divisor.pi.isZero()
      && !divisor.rad.isZero()) {
      const inner: GeneralLinear | null = parseGeneralLinear(node.left, depth + 1);
      if (inner !== null) {
        return scaleGeneralLinear(inner,
          new DualPhase('none', 0, Rational.zero(), Rational.one().divide(divisor.rad)));
      }
    }
  }
  return null;
}

/** 广义 k·x + φ 的六个三角函数周期族；λ = π 时 π 被吸收，族文本落在纯数字空间 */
function buildGeneralTrig(name: string, lambdaIsPi: boolean, unitKind: string, unitIndex: number,
  k: Rational, pi: Rational, rad: Rational, data: GraphAnalysisData,
  overrides: AnalysisTextOverrides, phaseUnitKind: string = 'none',
  phaseUnitIndex: number = 0, phaseUnitCoeff: Rational = Rational.zero()): void {
  const m: Rational = Rational.one().divide(k);
  const twoM: Rational = m.add(m);
  const half: Rational = new Rational(1n, 2n);
  const one: Rational = Rational.one();
  const two: Rational = new Rational(2n);
  const threeHalf: Rational = new Rational(3n, 2n);
  const fiveHalf: Rational = new Rational(5n, 2n);
  const phaseAtZero: number = phaseNumber(pi, rad, phaseUnitKind, phaseUnitIndex, phaseUnitCoeff);
  const fam = (coeffTheta: Rational, offsetTheta: Rational): string =>
    familyIn(lambdaIsPi, unitKind, unitIndex, m, pi, rad, coeffTheta, offsetTheta,
      phaseUnitKind, phaseUnitIndex, phaseUnitCoeff);

  const phasePiMultiple: boolean = phaseUnitKind === 'none' && rad.isZero() && isIntegerRational(pi);
  const phaseHalfPiOdd: boolean = phaseUnitKind === 'none' && rad.isZero()
    && isIntegerRational(pi.subtract(half));
  const periodValue: Rational = name === 'tan' || name === 'cot' ? m : twoM;

  data.monotoneStatus = MONOTONE_STATUS_OK;
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.periodicity = periodTextFor(lambdaIsPi, unitKind, unitIndex, periodValue);

  if (name === 'sin' || name === 'csc') {
    const zeroX: string = fam(one, Rational.zero());
    const maxX: string = fam(two, half);
    const minX: string = fam(two, threeHalf);
    if (name === 'sin') {
      data.domain = IntervalSet.all();
      data.range = IntervalSet.closed(-1, 1);
      overrides.domain = 'x ∈ ℝ';
      overrides.range = 'y ∈ [-1, 1]';
      overrides.verticalAsymptotes = [];
      overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
      overrides.inflections = ['(' + zeroX + ', 0), n₁ ∈ ℤ'];
      overrides.maxima = ['(' + maxX + ', 1), n₁ ∈ ℤ'];
      overrides.minima = ['(' + minX + ', −1), n₁ ∈ ℤ'];
      const minXPlus: string = fam(two, fiveHalf);
      overrides.monotoneRows = [
        new AnalysisGridRow('(' + maxX + ', ' + minX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
        new AnalysisGridRow('(' + minX + ', ' + minXPlus + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      ];
      data.parity = phasePiMultiple ? PARITY_ODD
        : phaseHalfPiOdd ? PARITY_EVEN : PARITY_NEITHER;
      const value: number = Math.sin(phaseAtZero);
      data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
      overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
      return;
    }
    // csc：渐近线在 sin 零点，极小 +1 在 sin 极大，极大 −1 在 sin 极小
    data.domain = null;
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    overrides.range = 'y ∈ (-∞, -1] ∪ [1, ∞)';
    overrides.domain = 'x ≠ ' + zeroX + ', n₁ ∈ ℤ';
    overrides.verticalAsymptotes = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
    overrides.xIntercepts = [];
    overrides.inflections = [];
    overrides.minima = ['(' + maxX + ', 1), n₁ ∈ ℤ'];
    overrides.maxima = ['(' + minX + ', −1), n₁ ∈ ℤ'];
    const startX: string = fam(two, Rational.zero());
    const oneX: string = fam(two, one);
    const twoX: string = fam(two, two);
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + startX + ', ' + maxX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
      new AnalysisGridRow('(' + maxX + ', ' + oneX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + oneX + ', ' + minX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + minX + ', ' + twoX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
    data.parity = phasePiMultiple ? PARITY_ODD
      : phaseHalfPiOdd ? PARITY_EVEN : PARITY_NEITHER;
    const sine: number = Math.sin(phaseAtZero);
    if (Math.abs(sine) < 1e-12) {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    } else {
      data.yIntercept = 1 / sine;
      overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    }
    return;
  }

  if (name === 'cos' || name === 'sec') {
    const zeroX: string = fam(one, half);
    const maxX: string = fam(two, Rational.zero());
    const minX: string = fam(two, one);
    if (name === 'cos') {
      data.domain = IntervalSet.all();
      data.range = IntervalSet.closed(-1, 1);
      overrides.domain = 'x ∈ ℝ';
      overrides.range = 'y ∈ [-1, 1]';
      overrides.verticalAsymptotes = [];
      overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
      overrides.inflections = ['(' + zeroX + ', 0), n₁ ∈ ℤ'];
      overrides.maxima = ['(' + maxX + ', 1), n₁ ∈ ℤ'];
      overrides.minima = ['(' + minX + ', −1), n₁ ∈ ℤ'];
      const minXPlus: string = fam(two, two);
      overrides.monotoneRows = [
        new AnalysisGridRow('(' + maxX + ', ' + minX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
        new AnalysisGridRow('(' + minX + ', ' + minXPlus + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      ];
      data.parity = phasePiMultiple ? PARITY_EVEN
        : phaseHalfPiOdd ? PARITY_ODD : PARITY_NEITHER;
      const value: number = Math.cos(phaseAtZero);
      data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
      overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
      return;
    }
    // sec：渐近线在 cos 零点，极小 +1 在 cos 极大，极大 −1 在 cos 极小
    data.domain = null;
    data.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    overrides.range = 'y ∈ (-∞, -1] ∪ [1, ∞)';
    overrides.domain = 'x ≠ ' + zeroX + ', n₁ ∈ ℤ';
    overrides.verticalAsymptotes = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
    overrides.xIntercepts = [];
    overrides.inflections = [];
    overrides.minima = ['(' + maxX + ', 1), n₁ ∈ ℤ'];
    overrides.maxima = ['(' + minX + ', −1), n₁ ∈ ℤ'];
    const oneX: string = fam(two, one);
    const threeHalfX: string = fam(two, threeHalf);
    const twoX: string = fam(two, two);
    overrides.monotoneRows = [
      new AnalysisGridRow('(' + maxX + ', ' + zeroX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + zeroX + ', ' + minX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
      new AnalysisGridRow('(' + minX + ', ' + threeHalfX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
      new AnalysisGridRow('(' + threeHalfX + ', ' + twoX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    ];
    data.parity = phasePiMultiple ? PARITY_EVEN
      : phaseHalfPiOdd ? PARITY_ODD : PARITY_NEITHER;
    const cosine: number = Math.cos(phaseAtZero);
    if (Math.abs(cosine) < 1e-12) {
      data.yIntercept = null;
      overrides.yIntercepts = [];
    } else {
      data.yIntercept = 1 / cosine;
      overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    }
    return;
  }

  // tan / cot
  const isTan: boolean = name === 'tan';
  data.domain = null;
  data.range = IntervalSet.all();
  data.parity = phasePiMultiple || phaseHalfPiOdd ? PARITY_ODD : PARITY_NEITHER;
  overrides.range = 'y ∈ ℝ';
  const asymptote: string = isTan
    ? fam(one, half)
    : fam(one, Rational.zero());
  const zeroX: string = isTan
    ? fam(one, Rational.zero())
    : fam(one, half);
  overrides.domain = 'x ≠ ' + asymptote + ', n₁ ∈ ℤ';
  overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
  overrides.verticalAsymptotes = ['x = ' + asymptote + ', n₁ ∈ ℤ'];
  overrides.inflections = ['(' + zeroX + ', 0), n₁ ∈ ℤ'];
  overrides.minima = [];
  overrides.maxima = [];
  const rowStart: string = isTan
    ? fam(one, half.negate())
    : fam(one, Rational.zero());
  const rowEnd: string = isTan ? asymptote
    : fam(one, one);
  overrides.monotoneRows = [
    new AnalysisGridRow('(' + rowStart + ', ' + rowEnd + '), n₁ ∈ ℤ',
      isTan ? MONOTONE_INCREASING : MONOTONE_DECREASING),
  ];
  if (isTan && phaseHalfPiOdd) {
    data.yIntercept = null;
    overrides.yIntercepts = [];
  } else if (!isTan && phasePiMultiple) {
    data.yIntercept = null;
    overrides.yIntercepts = [];
  } else {
    const sine: number = Math.sin(phaseAtZero);
    if (isTan) {
      const value: number = Math.tan(phaseAtZero);
      data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
      overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
    } else {
      const cosine: number = Math.cos(phaseAtZero);
      const value: number = cosine / sine;
      data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
      overrides.yIntercepts = ['y = ' + formatTrigValue(value)];
    }
  }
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
  const linear: TrigLinear | null = linearPhase(node.argument);

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;

  if (linear === null) {
    const general: GeneralLinear | null = parseGeneralLinear(node.argument);
    if (general !== null) {
      buildGeneralTrig(name, general.lambdaIsPi, general.unitKind, general.unitIndex, general.k,
        general.pi, general.rad, data, overrides,
        general.phaseUnitKind, general.phaseUnitIndex, general.phaseUnitCoeff);
      return data;
    }
    const affine = parseAffine(node.argument);
    if (affine !== null) {
      const slopeValue: number = affine.slope.toNumber();
      const offsetAbs: number = Math.abs(affine.offset.toNumber());
      if (isFinite(slopeValue) && slopeValue > 0 && slopeValue <= MAX_TRIG_SLOPE
        && affine.slope.denominator <= 12n && affine.slope.numerator <= 144n
        && offsetAbs <= 1000000 && affine.offset.denominator <= 1000n) {
        buildGeneralTrig(name, false, 'none', 0, affine.slope, Rational.zero(), affine.offset,
          data, overrides);
        return data;
      }
    }
    return null;
  }
  const slope: number = linear.slope;

  if (name === 'sec' || name === 'csc' || name === 'cot') {
    if (!linear.phase.isZero()) {
      if (phaseDenominator(linear.phase) === 0
        || Math.abs(phaseNumerator(linear.phase)) > 1000000) {
        return null;
      }
      buildReciprocalScaled(name, slope, linear.phase, data, overrides);
      return data;
    }
    if (slope !== 1) {
      buildReciprocalScaled(name, slope, Rational.zero(), data, overrides);
      return data;
    }
    buildReciprocal(name, data, overrides);
    return data;
  }

  if (!linear.phase.isZero()) {
    if (phaseDenominator(linear.phase) === 0
      || Math.abs(phaseNumerator(linear.phase)) > 1000000) {
      return null;
    }
    buildPhaseShifted(name, slope, linear.phase, data, overrides);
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
