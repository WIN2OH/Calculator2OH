/**
 * 同频正余弦叠加、乘积恒等式与三角函数线性组合的精确分析。
 *
 * 数值兜底对 `sin(x) + cos(x)` 只能给出 8 个采样零点/极值与带误差的值域，
 * 这些形态都有闭式族表达：
 *
 *   - 叠加：A·sin(kx+φ) + B·cos(kx+ψ) = R·sin(kx + δ)，
 *     R = √(A² + B²)（同相位时）或由合矢量 P·sin(kx) + Q·cos(kx) 得到，
 *     δ = atan2(B, A)（同相位）或 atan2(Q, P)。
 *     δ 是 π 的有理分数时沿用三角族写法；否则写成 arctan 型相位
 *     （如 2sin(x) + 3cos(x) → x = πn₁ − arctan(3/2)）。
 *   - 垂直平移：A·sin(kx+φ) + B·cos(kx+ψ) + c：x 方向族不变，极值/值域
 *     按 c ± R 精确排版（如 sin(x)+cos(x)+1 → y ∈ [1 − √2, 1 + √2]）。
 *   - 乘积：sin(kx+φ)·cos(kx+φ) = sin(2kx+2φ)/2（同参数），化为倍角正弦族。
 *   - 积化和差：同斜率三角因子 sin·sin / cos·cos / sin·cos 的和差公式把振荡项
 *     化为 2k 斜率的正弦族，常数项 c/2·cos(u−v)（或 c/2·sin(u−v)）并入平移。
 *     常数项须为有理数（特殊角），故 sin²(x)、sin(x)·sin(x+π/3)、
 *     sin(x)·cos(x+π/2) 精确；sin(x)·sin(x+1) 的常数项含 cos 1 仍回退。
 *   - 有理斜率：k = p/q（如 sin(x/2)+cos(x/2) → 周期 4π），族文本按 p/q 缩放。
 *
 * 振幅文本补上了有理数开方：3sin(x) + 4cos(x) → 5，sin(x) + cos(x) → √2，
 * sin(x) + 2cos(x) → √5，√3·sin(x) + cos(x) → 2。
 * 不同相位且合矢量不是有理数/单一根式的组合（如 sin(x+π/4)+cos(x)）仍走
 * 数值兜底。由 FallbackEnrichment 在弧度制下调用。
 */

import { ExprNode, BinaryNode, UnaryNode, FunctionNode, NumberNode } from './Ast';
import { Rational } from './Rational';
import { IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  PARITY_EVEN,
  PARITY_NEITHER,
  PARITY_ODD,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';
import {
  familyText,
  formatTrigValue,
  parseGeneralLinear,
  plainRationalText,
} from './TrigAnalysis';

const MAX_TRIG_SLOPE: number = 12;
const MAX_SLOPE_NUMERATOR: number = 144;
const MAX_SLOPE_DENOMINATOR: number = 12;
const MAX_DEPTH: number = 10;
/** 系数绝对值上限：超过后不再做符号推演（与三角外层变换一致） */
const MAX_COEF_VALUE: number = 1e4;
/** 常数项绝对值上限 */
const MAX_OFFSET: number = 1e6;
/** R² 的分子/分母上限：保证开方的平方因子分解在 Number 精度内 */
const MAX_RADICAND: number = 1e9;
/** 数值识别（合矢量 → 有理数 / 单一根式）的容差 */
const RECOGNIZE_TOLERANCE: number = 1e-9;
/** 点文本里的负号（与三角族既有写法一致） */
const MINUS_SIGN: string = '−';
/** 区间文本里的负号（与 formatRange 一致） */
const ASCII_MINUS: string = '-';

/** 系数 q·√r：r 为无平方因子整数（r = 1 表示有理数） */
class RadicalCoefficient {
  readonly rational: Rational;
  readonly radical: number;

  constructor(rational: Rational, radical: number) {
    this.rational = rational;
    this.radical = radical;
  }

  value(): number {
    return this.rational.toNumber() * Math.sqrt(this.radical);
  }

  isRational(): boolean {
    return this.radical === 1;
  }

  isZero(): boolean {
    return this.rational.isZero();
  }

  negate(): RadicalCoefficient {
    return new RadicalCoefficient(this.rational.negate(), this.radical);
  }
}

/** 平方因子分解：value = square² · residual */
class SquareSplit {
  readonly square: number;
  readonly residual: number;

  constructor(square: number, residual: number) {
    this.square = square;
    this.residual = residual;
  }
}

/** 振幅：text 为精确排版（√13、5、0.5），rational 非空表示振幅本身是有理数 */
class Amplitude {
  readonly text: string;
  readonly value: number;
  readonly rational: Rational | null;

  constructor(text: string, value: number, rational: Rational | null) {
    this.text = text;
    this.value = value;
    this.rational = rational;
  }
}

/** 合相位：δ = pi·π + arctanSign·arctan(arctanValue) */
class PhaseSplit {
  readonly pi: Rational;
  readonly arctanSign: number;
  readonly arctanValue: Rational;

  constructor(pi: Rational, arctanSign: number, arctanValue: Rational) {
    this.pi = pi;
    this.arctanSign = arctanSign;
    this.arctanValue = arctanValue;
  }
}

/** 三角参数：kx + pi·π + rad（rad 为弧度常数） */
class TermArgument {
  readonly slope: Rational;
  readonly pi: Rational;
  readonly rad: Rational;

  constructor(slope: Rational, pi: Rational, rad: Rational) {
    this.slope = slope;
    this.pi = pi;
    this.rad = rad;
  }

  equals(other: TermArgument): boolean {
    return this.slope.equals(other.slope) && this.pi.equals(other.pi)
      && this.rad.equals(other.rad);
  }
}

/** 单个三角项：coeff·sin(kx+φ)（或 cos） */
class TrigTerm {
  readonly name: string;
  readonly argument: TermArgument;
  readonly coefficient: RadicalCoefficient;

  constructor(name: string, argument: TermArgument, coefficient: RadicalCoefficient) {
    this.name = name;
    this.argument = argument;
    this.coefficient = coefficient;
  }

  negate(): TrigTerm {
    return new TrigTerm(this.name, this.argument, this.coefficient.negate());
  }
}

/** 正弦族描述：offset + A·sin(kx + δ)，δ = phasePi·π + phaseRad + sign·arctan */
class SineFamilySpec {
  readonly slope: Rational;
  readonly amplitude: Amplitude;
  readonly phasePi: Rational;
  readonly phaseRad: Rational;
  readonly arctanSign: number;
  readonly arctanValue: Rational;
  readonly offset: Rational;
  /** R²（有理数），用于精确比较零点/相切情形 */
  readonly amplitudeSquare: Rational;
  readonly yInterceptValue: number;
  readonly yInterceptText: string;

  constructor(slope: Rational, amplitude: Amplitude, phasePi: Rational, phaseRad: Rational,
    arctanSign: number, arctanValue: Rational, offset: Rational, amplitudeSquare: Rational,
    yInterceptValue: number, yInterceptText: string) {
    this.slope = slope;
    this.amplitude = amplitude;
    this.phasePi = phasePi;
    this.phaseRad = phaseRad;
    this.arctanSign = arctanSign;
    this.arctanValue = arctanValue;
    this.offset = offset;
    this.amplitudeSquare = amplitudeSquare;
    this.yInterceptValue = yInterceptValue;
    this.yInterceptText = yInterceptText;
  }
}

/** 和式扫描：三角项 + 一个有理常数项 */
class SumScan {
  terms: TrigTerm[] = [];
  offset: Rational = Rational.zero();
}

/** 乘积扫描：整体系数 + 两个三角因子 */
class ProductScan {
  coefficient: RadicalCoefficient = new RadicalCoefficient(Rational.one(), 1);
  names: string[] = [];
  arguments: TermArgument[] = [];
}

/** 加法拆分中的带符号部分（用于“乘积 + 常数”） */
class SignedPart {
  readonly node: ExprNode;
  readonly sign: number;

  constructor(node: ExprNode, sign: number) {
    this.node = node;
    this.sign = sign;
  }
}

/** 加法拆分结果：非常数部分 + 常数 */
class AdditiveScan {
  parts: SignedPart[] = [];
  offset: Rational = Rational.zero();
}

function gcdOf(left: number, right: number): number {
  let a: number = Math.abs(left);
  let b: number = Math.abs(right);
  while (b !== 0) {
    const remainder: number = a % b;
    a = b;
    b = remainder;
  }
  return a === 0 ? 1 : a;
}

function squareSplitOf(value: number): SquareSplit {
  let square: number = 1;
  let residual: number = value;
  for (let factor = 2; factor * factor <= residual; factor++) {
    while (residual % (factor * factor) === 0) {
      residual /= factor * factor;
      square *= factor;
    }
  }
  return new SquareSplit(square, residual);
}

/** 把 value 的质因数并入 primes/exponents（value ≤ 1e9，试除到 √value） */
function appendPrimeExponents(value: number, primes: number[], exponents: number[]): void {
  let remaining: number = value;
  for (let factor = 2; factor * factor <= remaining; factor++) {
    if (remaining % factor !== 0) {
      continue;
    }
    let count: number = 0;
    while (remaining % factor === 0) {
      remaining /= factor;
      count++;
    }
    let index: number = primes.indexOf(factor);
    if (index < 0) {
      primes.push(factor);
      exponents.push(count);
    } else {
      exponents[index] += count;
    }
  }
  if (remaining > 1) {
    const index: number = primes.indexOf(remaining);
    if (index < 0) {
      primes.push(remaining);
      exponents.push(1);
    } else {
      exponents[index] += 1;
    }
  }
}

/** 两个无平方因子数的乘积再做平方因子分解（避免对大乘积直接试除） */
function mergeSquareSplit(left: number, right: number): SquareSplit {
  const primes: number[] = [];
  const exponents: number[] = [];
  appendPrimeExponents(left, primes, exponents);
  appendPrimeExponents(right, primes, exponents);
  let square: number = 1;
  let residual: number = 1;
  for (let i = 0; i < primes.length; i++) {
    const half: number = Math.floor(exponents[i] / 2);
    for (let j = 0; j < half; j++) {
      square *= primes[i];
    }
    if (exponents[i] % 2 === 1) {
      residual *= primes[i];
    }
  }
  return new SquareSplit(square, residual);
}

/** q·√r 规范化：√ 内的平方因子并入有理系数 */
function normalizeCoefficient(rational: Rational, radical: number): RadicalCoefficient | null {
  if (rational.isZero()) {
    return new RadicalCoefficient(Rational.zero(), 1);
  }
  if (radical <= 1) {
    return new RadicalCoefficient(rational, 1);
  }
  if (!isFinite(radical) || radical > MAX_RADICAND) {
    return null;
  }
  const split: SquareSplit = squareSplitOf(radical);
  return new RadicalCoefficient(rational.multiply(new Rational(BigInt(split.square))),
    split.residual);
}

/** 系数规模校验：|q| ≤ MAX_COEF_VALUE、分母不过大 */
function withinCoefficientLimits(coef: RadicalCoefficient): boolean {
  const magnitude: number = Math.abs(coef.rational.toNumber());
  if (!isFinite(magnitude) || magnitude > MAX_COEF_VALUE) {
    return false;
  }
  return coef.rational.denominator <= 100000n;
}

function multiplyCoefficient(left: RadicalCoefficient,
  right: RadicalCoefficient): RadicalCoefficient | null {
  return normalizeCoefficient(left.rational.multiply(right.rational),
    left.radical * right.radical);
}

function divideCoefficient(left: RadicalCoefficient,
  right: RadicalCoefficient): RadicalCoefficient | null {
  if (right.isZero()) {
    return null;
  }
  // q₁√r₁ / (q₂√r₂) = q₁/(q₂·r₂) · √(r₁r₂)
  const rational: Rational = left.rational.divide(
    right.rational.multiply(new Rational(BigInt(right.radical))));
  return normalizeCoefficient(rational, left.radical * right.radical);
}

/** 纯系数表达式（数、√n、乘除与取负）；含 x 或 π/e 时返回 null */
function parseCoefficient(node: ExprNode, depth: number): RadicalCoefficient | null {
  if (depth > MAX_DEPTH) {
    return null;
  }
  if (node instanceof NumberNode) {
    const coefficient: RadicalCoefficient = new RadicalCoefficient(node.value, 1);
    return withinCoefficientLimits(coefficient) ? coefficient : null;
  }
  if (node instanceof UnaryNode) {
    const inner: RadicalCoefficient | null = parseCoefficient(node.operand, depth + 1);
    if (inner === null) {
      return null;
    }
    if (node.operator === '-') {
      return inner.negate();
    }
    return node.operator === '+' ? inner : null;
  }
  if (node instanceof FunctionNode) {
    if (node.name !== 'sqrt' || !(node.argument instanceof NumberNode)) {
      return null;
    }
    const value: Rational = node.argument.value;
    if (!value.isInteger() || value.isNegative()) {
      return null;
    }
    const radicand: number = Number(value.numerator);
    if (!isFinite(radicand) || radicand < 2 || radicand > MAX_RADICAND) {
      return null;
    }
    return normalizeCoefficient(Rational.one(), radicand);
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  if (node.operator === '*') {
    const left: RadicalCoefficient | null = parseCoefficient(node.left, depth + 1);
    if (left === null) {
      return null;
    }
    const right: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
    if (right === null) {
      return null;
    }
    const product: RadicalCoefficient | null = multiplyCoefficient(left, right);
    return product !== null && withinCoefficientLimits(product) ? product : null;
  }
  if (node.operator === '/') {
    const left: RadicalCoefficient | null = parseCoefficient(node.left, depth + 1);
    if (left === null) {
      return null;
    }
    const right: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
    if (right === null) {
      return null;
    }
    const quotient: RadicalCoefficient | null = divideCoefficient(left, right);
    return quotient !== null && withinCoefficientLimits(quotient) ? quotient : null;
  }
  return null;
}

/** 三角参数 kx + φ：斜率可为正有理数（p/q），相位为 π 分数 + 弧度常数 */
function parseTermArgument(node: ExprNode): TermArgument | null {
  const linear = parseGeneralLinear(node);
  if (linear === null) {
    return null;
  }
  if (linear.lambdaIsPi || linear.unitKind !== 'none' || linear.phaseUnitKind !== 'none') {
    return null;
  }
  const slope: Rational = linear.k;
  if (slope.isNegative() || slope.isZero()) {
    return null;
  }
  const slopeValue: number = slope.toNumber();
  if (!isFinite(slopeValue) || slopeValue > MAX_TRIG_SLOPE
    || slope.numerator > BigInt(MAX_SLOPE_NUMERATOR)
    || slope.denominator > BigInt(MAX_SLOPE_DENOMINATOR)) {
    return null;
  }
  if (!isFinite(linear.pi.toNumber()) || Math.abs(linear.pi.toNumber()) > MAX_OFFSET
    || linear.pi.denominator > 1000n) {
    return null;
  }
  if (!isFinite(linear.rad.toNumber()) || Math.abs(linear.rad.toNumber()) > MAX_OFFSET
    || linear.rad.denominator > 1000n) {
    return null;
  }
  return new TermArgument(slope, linear.pi, linear.rad);
}

/** 单项 A·sin(kx+φ) / A·cos(kx+φ)；其它形态返回 null */
function parseScaledTrigTerm(node: ExprNode, depth: number): TrigTerm | null {
  if (depth > MAX_DEPTH) {
    return null;
  }
  if (node instanceof FunctionNode) {
    if (node.name !== 'sin' && node.name !== 'cos') {
      return null;
    }
    const argument: TermArgument | null = parseTermArgument(node.argument);
    if (argument === null) {
      return null;
    }
    return new TrigTerm(node.name, argument, new RadicalCoefficient(Rational.one(), 1));
  }
  if (node instanceof UnaryNode) {
    const inner: TrigTerm | null = parseScaledTrigTerm(node.operand, depth + 1);
    if (inner === null) {
      return null;
    }
    if (node.operator === '-') {
      return inner.negate();
    }
    return node.operator === '+' ? inner : null;
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '*') {
      const leftCoef: RadicalCoefficient | null = parseCoefficient(node.left, depth + 1);
      if (leftCoef !== null) {
        const inner: TrigTerm | null = parseScaledTrigTerm(node.right, depth + 1);
        if (inner === null) {
          return null;
        }
        const product: RadicalCoefficient | null = multiplyCoefficient(inner.coefficient, leftCoef);
        return product !== null ? new TrigTerm(inner.name, inner.argument, product) : null;
      }
      const rightCoef: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
      if (rightCoef !== null) {
        const inner: TrigTerm | null = parseScaledTrigTerm(node.left, depth + 1);
        if (inner === null) {
          return null;
        }
        const product: RadicalCoefficient | null = multiplyCoefficient(inner.coefficient, rightCoef);
        return product !== null ? new TrigTerm(inner.name, inner.argument, product) : null;
      }
      return null;
    }
    if (node.operator === '/') {
      const divisor: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
      if (divisor === null || divisor.isZero()) {
        return null;
      }
      const inner: TrigTerm | null = parseScaledTrigTerm(node.left, depth + 1);
      if (inner === null) {
        return null;
      }
      const quotient: RadicalCoefficient | null = divideCoefficient(inner.coefficient, divisor);
      return quotient !== null ? new TrigTerm(inner.name, inner.argument, quotient) : null;
    }
  }
  return null;
}

/** 和式拆成三角项与一个有理常数项；出现非三角项（除常数）时失败 */
function collectSumTerms(node: ExprNode, sign: number, scan: SumScan, depth: number): boolean {
  if (depth > MAX_DEPTH) {
    return false;
  }
  if (node instanceof UnaryNode) {
    if (node.operator === '+') {
      return collectSumTerms(node.operand, sign, scan, depth + 1);
    }
    if (node.operator === '-') {
      return collectSumTerms(node.operand, -sign, scan, depth + 1);
    }
    return false;
  }
  if (node instanceof BinaryNode && (node.operator === '+' || node.operator === '-')) {
    const rightSign: number = node.operator === '+' ? sign : -sign;
    return collectSumTerms(node.left, sign, scan, depth + 1)
      && collectSumTerms(node.right, rightSign, scan, depth + 1);
  }
  const term: TrigTerm | null = parseScaledTrigTerm(node, depth + 1);
  if (term !== null) {
    scan.terms.push(sign > 0 ? term : term.negate());
    return true;
  }
  const constant: RadicalCoefficient | null = parseCoefficient(node, depth + 1);
  if (constant === null || !constant.isRational()) {
    return false;
  }
  const value: Rational = sign > 0 ? constant.rational : constant.rational.negate();
  scan.offset = scan.offset.add(value);
  return Math.abs(scan.offset.toNumber()) <= MAX_OFFSET;
}

/** 加法拆分成「非常数部分 + 有理常数」，供“乘积 + 常数”使用 */
function collectAdditiveParts(node: ExprNode, sign: number, scan: AdditiveScan,
  depth: number): boolean {
  if (depth > MAX_DEPTH) {
    return false;
  }
  if (node instanceof UnaryNode) {
    if (node.operator === '+') {
      return collectAdditiveParts(node.operand, sign, scan, depth + 1);
    }
    if (node.operator === '-') {
      return collectAdditiveParts(node.operand, -sign, scan, depth + 1);
    }
    return false;
  }
  if (node instanceof BinaryNode && (node.operator === '+' || node.operator === '-')) {
    const rightSign: number = node.operator === '+' ? sign : -sign;
    return collectAdditiveParts(node.left, sign, scan, depth + 1)
      && collectAdditiveParts(node.right, rightSign, scan, depth + 1);
  }
  const constant: RadicalCoefficient | null = parseCoefficient(node, depth + 1);
  if (constant !== null) {
    if (!constant.isRational()) {
      return false;
    }
    const value: Rational = sign > 0 ? constant.rational : constant.rational.negate();
    scan.offset = scan.offset.add(value);
    return Math.abs(scan.offset.toNumber()) <= MAX_OFFSET;
  }
  scan.parts.push(new SignedPart(node, sign));
  return true;
}

/** 乘积因子扫描：系数与三角因子（含取负、乘除）；其它因子失败。
 *  取负只翻转整体系数一次，不按因子重复应用。 */
function collectProductFactors(node: ExprNode, scan: ProductScan, depth: number): boolean {
  if (depth > MAX_DEPTH) {
    return false;
  }
  if (node instanceof UnaryNode) {
    if (node.operator === '+') {
      return collectProductFactors(node.operand, scan, depth + 1);
    }
    if (node.operator !== '-') {
      return false;
    }
    if (!collectProductFactors(node.operand, scan, depth + 1)) {
      return false;
    }
    scan.coefficient = scan.coefficient.negate();
    return true;
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    return collectProductFactors(node.left, scan, depth + 1)
      && collectProductFactors(node.right, scan, depth + 1);
  }
  if (node instanceof BinaryNode && node.operator === '/') {
    const divisor: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
    if (divisor === null || divisor.isZero()) {
      return false;
    }
    if (!collectProductFactors(node.left, scan, depth + 1)) {
      return false;
    }
    const quotient: RadicalCoefficient | null = divideCoefficient(scan.coefficient, divisor);
    if (quotient === null) {
      return false;
    }
    scan.coefficient = quotient;
    return true;
  }
  const term: TrigTerm | null = parseScaledTrigTerm(node, depth + 1);
  if (term !== null) {
    if (scan.names.length >= 2) {
      return false;
    }
    scan.names.push(term.name);
    scan.arguments.push(term.argument);
    return true;
  }
  const coefficient: RadicalCoefficient | null = parseCoefficient(node, depth + 1);
  if (coefficient === null) {
    return false;
  }
  const product: RadicalCoefficient | null = multiplyCoefficient(scan.coefficient, coefficient);
  if (product === null) {
    return false;
  }
  scan.coefficient = product;
  return true;
}

/** π 单位相位对 1 取模（落在 [0, 1)） */
function phaseModuloOne(value: Rational): Rational {
  let numerator: bigint = value.numerator % value.denominator;
  if (numerator < 0n) {
    numerator += value.denominator;
  }
  return new Rational(numerator, value.denominator);
}

/** π 单位相位对 2 取模（落在 [0, 2)）；sin 的极值/单调族以 2π 为周期 */
function phaseModuloTwo(value: Rational): Rational {
  const modulus: bigint = value.denominator * 2n;
  let numerator: bigint = value.numerator % modulus;
  if (numerator < 0n) {
    numerator += modulus;
  }
  return new Rational(numerator, value.denominator);
}

/** θ/π 落在分母不超过 24 的有理数上时返回该分数（用于识别 π/4、π/6 等合相位） */
function piFractionOfAngle(angle: number): Rational | null {
  if (!isFinite(angle)) {
    return null;
  }
  const ratio: number = angle / Math.PI;
  for (let denominator = 1; denominator <= 24; denominator++) {
    const scaled: number = ratio * denominator;
    const numerator: number = Math.round(scaled);
    if (Math.abs(scaled - numerator) <= RECOGNIZE_TOLERANCE) {
      return new Rational(BigInt(numerator), BigInt(denominator));
    }
  }
  return null;
}

/** 数值 → 有理数（分母不超过 maxDenominator）；无法识别返回 null */
function recognizeRational(value: number, maxDenominator: number): Rational | null {
  const scale: number = Math.max(1, Math.abs(value));
  for (let denominator = 1; denominator <= maxDenominator; denominator++) {
    const numerator: number = Math.round(value * denominator);
    if (Math.abs(value - numerator / denominator) <= RECOGNIZE_TOLERANCE * scale) {
      return new Rational(BigInt(numerator), BigInt(denominator));
    }
  }
  return null;
}

/**
 * 数值 → 分母不超过 12 的有理数，要求 1e-12 级吻合；
 * 专门用于识别 cos/sin 特殊角的精确值。
 */
function recognizeRationalTrig(value: number): Rational | null {
  const rational: Rational | null = recognizeRational(value, 12);
  if (rational === null) {
    return null;
  }
  const scale: number = Math.max(1, Math.abs(value));
  if (Math.abs(value - rational.toNumber()) > 1e-12 * scale) {
    return null;
  }
  return rational;
}

/** 数值 → q·√r（r 为无平方因子小整数）；无法识别返回 null */
function recognizeRadical(value: number): RadicalCoefficient | null {
  const scale: number = Math.max(1, Math.abs(value));
  if (Math.abs(value) <= RECOGNIZE_TOLERANCE * scale) {
    return new RadicalCoefficient(Rational.zero(), 1);
  }
  const rational: Rational | null = recognizeRational(value, 1000);
  if (rational !== null) {
    return new RadicalCoefficient(rational, 1);
  }
  for (let radicand = 2; radicand <= 99; radicand++) {
    const root: number = Math.sqrt(radicand);
    if (Math.abs(root - Math.round(root)) < 1e-12) {
      continue;
    }
    const ratio: Rational | null = recognizeRational(value / root, 1000);
    if (ratio !== null) {
      return normalizeCoefficient(ratio, radicand);
    }
  }
  return null;
}

/** n 的精确平方根（整数）；非完全平方返回 null */
function integerSquareRoot(value: number): number | null {
  if (!isFinite(value) || value < 0) {
    return null;
  }
  let root: number = Math.floor(Math.sqrt(value));
  while (root * root < value) {
    root++;
  }
  while (root * root > value) {
    root--;
  }
  return root * root === value ? root : null;
}

/**
 * R²（有理数）→ 振幅文本。
 * 完全平方给有理文本（3sin+4cos → 5）；否则写成 s√r/q（sin+cos → √2、
 * sin+2cos → √5、sin+cos/2 → √5/2）。
 */
function amplitudeFromSquare(square: Rational): Amplitude | null {
  const value: number = Math.sqrt(square.toNumber());
  if (!isFinite(value) || value <= 0) {
    return null;
  }
  const numerator: number = Number(square.numerator);
  const denominator: number = Number(square.denominator);
  if (!isFinite(numerator) || !isFinite(denominator)
    || numerator > MAX_RADICAND || denominator > MAX_RADICAND) {
    return null;
  }
  const numeratorRoot: number | null = integerSquareRoot(numerator);
  const denominatorRoot: number | null = integerSquareRoot(denominator);
  if (numeratorRoot !== null && denominatorRoot !== null) {
    const rational: Rational = new Rational(BigInt(numeratorRoot), BigInt(denominatorRoot));
    return new Amplitude(formatTrigValue(rational.toNumber()), value, rational);
  }
  const numeratorSplit: SquareSplit = squareSplitOf(numerator);
  const denominatorSplit: SquareSplit = squareSplitOf(denominator);
  // R = (sn·√rn)/(sd·√rd) = sn/(sd·rd) · √(rn·rd) = sn·st/(sd·rd) · √rt
  const residualSplit: SquareSplit =
    mergeSquareSplit(numeratorSplit.residual, denominatorSplit.residual);
  let rationalNumerator: number = numeratorSplit.square * residualSplit.square;
  let rationalDenominator: number = denominatorSplit.square * denominatorSplit.residual;
  if (!isFinite(rationalNumerator) || !isFinite(rationalDenominator)
    || rationalNumerator > 1e12 || rationalDenominator > 1e12) {
    return null;
  }
  const divisor: number = gcdOf(rationalNumerator, rationalDenominator);
  rationalNumerator /= divisor;
  rationalDenominator /= divisor;
  const radical: number = residualSplit.residual;
  if (radical === 1) {
    const rational: Rational = new Rational(BigInt(rationalNumerator), BigInt(rationalDenominator));
    return new Amplitude(formatTrigValue(rational.toNumber()), value, rational);
  }
  const head: string = (rationalNumerator === 1 ? '' : rationalNumerator.toString())
    + '√' + radical.toString();
  const text: string = rationalDenominator === 1 ? head : head + '/' + rationalDenominator.toString();
  return new Amplitude(text, value, null);
}

/** 有理振幅（乘积恒等式）：文本用 6 位有效数字 */
function amplitudeFromRational(value: Rational): Amplitude {
  return new Amplitude(formatTrigValue(value.toNumber()), value.toNumber(), value);
}

/** 正系数 q·√r → 振幅文本（r = 1 走有理数排版） */
function amplitudeFromRadicalCoefficient(coefficient: RadicalCoefficient): Amplitude {
  if (coefficient.radical === 1) {
    return amplitudeFromRational(coefficient.rational);
  }
  const numerator: number = Number(coefficient.rational.numerator);
  const denominator: number = Number(coefficient.rational.denominator);
  let text: string = (numerator === 1 ? '' : numerator.toString())
    + '√' + coefficient.radical.toString();
  if (denominator !== 1) {
    text += '/' + denominator.toString();
  }
  return new Amplitude(text, coefficient.value(), null);
}

/**
 * 合相位拆分：δ = arctan2(B, A) 写成 pi·π + sign·arctan(t)。
 * 先按数值识别 π 分数（sin(x)+cos(x) → π/4、√3·sin+cos → π/6），
 * 失败时要求 A、B 同类根式，把比值写成有理数 arctan。
 */
function splitCombinedPhase(a: RadicalCoefficient, b: RadicalCoefficient): PhaseSplit | null {
  const angle: number = Math.atan2(b.value(), a.value());
  const piFraction: Rational | null = piFractionOfAngle(angle);
  if (piFraction !== null) {
    return new PhaseSplit(piFraction, 0, Rational.zero());
  }
  if (a.isZero() || b.isZero() || a.radical !== b.radical) {
    return null;
  }
  const ratio: Rational = b.rational.abs().divide(a.rational.abs());
  if (a.value() > 0) {
    return new PhaseSplit(Rational.zero(), b.rational.isNegative() ? -1 : 1, ratio);
  }
  if (b.value() > 0) {
    return new PhaseSplit(Rational.one(), -1, ratio);
  }
  return new PhaseSplit(new Rational(-1n), 1, ratio);
}

/** π(A·n₁ + offset)/slope 的族文本（A 为 1 或 2，slope 为有理数 p/q） */
function piFamilyText(coeffN: number, offset: Rational, slope: Rational): string {
  const denominator: number = Number(offset.denominator);
  const numerator: number = Number(offset.numerator);
  const slopeNumerator: number = Number(slope.numerator);
  const slopeDenominator: number = Number(slope.denominator);
  if (!isFinite(denominator) || !isFinite(numerator)
    || denominator === 0 || slopeNumerator === 0) {
    return '';
  }
  // x = π(A·n + offset)/slope = π(q·A·den·n + q·num)/(p·den)，slope = p/q
  return familyText(coeffN * denominator * slopeDenominator,
    numerator * slopeDenominator, denominator * slopeNumerator);
}

/** 追加弧度相位项：−phaseRad/slope（文本用精确有理数） */
function appendRadPhase(base: string, phaseRad: Rational, slope: Rational): string {
  if (phaseRad.isZero()) {
    return base;
  }
  const term: Rational = phaseRad.divide(slope);
  if (term.isZero()) {
    return base;
  }
  const sign: string = term.isNegative() ? ' + ' : ' − ';
  return base + sign + plainRationalText(term.abs());
}

/** 追加 arctan 型相位项：−sign·arctan(t)/slope */
function appendArctanPhase(base: string, sign: number, value: Rational,
  slope: Rational): string {
  if (sign === 0) {
    return base;
  }
  const slopeNumerator: number = Number(slope.numerator);
  const slopeDenominator: number = Number(slope.denominator);
  let body: string = 'arctan(' + plainRationalText(value) + ')';
  if (slopeNumerator !== 1) {
    body += '/' + slopeNumerator.toString();
  }
  if (slopeDenominator !== 1) {
    body = slopeDenominator.toString() + body;
  }
  return base + (sign > 0 ? ' − ' : ' + ') + body;
}

/** 带符号有理数文本（固定小数位排版，负号用指定字符） */
function rationalValueText(value: Rational, minusSign: string): string {
  if (value.isZero()) {
    return '0';
  }
  const magnitude: string = formatTrigValue(Math.abs(value.toNumber()));
  return value.isNegative() ? minusSign + magnitude : magnitude;
}

/**
 * c ± A 的文本：振幅有理时按精确有理数排版；否则拼成 `c ± √r`。
 * minusSign 用于点文本（−）或区间文本（-）。
 */
function composeValueText(offset: Rational, amplitude: Amplitude, sign: number,
  minusSign: string): string {
  if (amplitude.rational !== null) {
    const value: Rational = sign > 0 ? offset.add(amplitude.rational)
      : offset.add(amplitude.rational.negate());
    return rationalValueText(value, minusSign);
  }
  if (offset.isZero()) {
    return (sign < 0 ? minusSign : '') + amplitude.text;
  }
  const offsetText: string = rationalValueText(offset, minusSign);
  return offsetText + (sign < 0 ? ' ' + minusSign + ' ' : ' + ') + amplitude.text;
}

/** 周期文本：2π/slope，slope = p/q → 2q·π/p */
function periodTextForSlope(slope: Rational): string {
  let numerator: number = Number(slope.denominator) * 2;
  let denominator: number = Number(slope.numerator);
  const divisor: number = gcdOf(numerator, denominator);
  numerator /= divisor;
  denominator /= divisor;
  if (denominator === 1) {
    return numerator === 1 ? 'π' : numerator.toString() + 'π';
  }
  return (numerator === 1 ? '' : numerator.toString()) + 'π/' + denominator.toString();
}

/** 正弦族 offset + A·sin(kx + δ) 的完整面板数据 */
function buildSineFamilyData(spec: SineFamilySpec): GraphAnalysisData {
  const half: Rational = new Rational(1n, 2n);
  const threeHalf: Rational = new Rational(3n, 2n);
  const fiveHalf: Rational = new Rational(5n, 2n);
  const zeroPhase: Rational = phaseModuloOne(spec.phasePi);
  const extremumPhase: Rational = phaseModuloTwo(spec.phasePi);
  const zeroX: string = appendArctanPhase(
    appendRadPhase(piFamilyText(1, zeroPhase.negate(), spec.slope), spec.phaseRad, spec.slope),
    spec.arctanSign, spec.arctanValue, spec.slope);
  const maximumX: string = appendArctanPhase(
    appendRadPhase(piFamilyText(2, half.subtract(extremumPhase), spec.slope),
      spec.phaseRad, spec.slope),
    spec.arctanSign, spec.arctanValue, spec.slope);
  const minimumX: string = appendArctanPhase(
    appendRadPhase(piFamilyText(2, threeHalf.subtract(extremumPhase), spec.slope),
      spec.phaseRad, spec.slope),
    spec.arctanSign, spec.arctanValue, spec.slope);
  const nextMaximumX: string = appendArctanPhase(
    appendRadPhase(piFamilyText(2, fiveHalf.subtract(extremumPhase), spec.slope),
      spec.phaseRad, spec.slope),
    spec.arctanSign, spec.arctanValue, spec.slope);

  const maximumValue: string = composeValueText(spec.offset, spec.amplitude, 1, MINUS_SIGN);
  const minimumValue: string = composeValueText(spec.offset, spec.amplitude, -1, MINUS_SIGN);
  const lowValue: number = spec.offset.toNumber() - spec.amplitude.value;
  const highValue: number = spec.offset.toNumber() + spec.amplitude.value;

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.domain = IntervalSet.all();
  data.range = IntervalSet.closed(lowValue, highValue);
  data.yIntercept = spec.yInterceptValue;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  overrides.domain = 'x ∈ ℝ';
  overrides.range = 'y ∈ [' + composeValueText(spec.offset, spec.amplitude, -1, ASCII_MINUS)
    + ', ' + composeValueText(spec.offset, spec.amplitude, 1, ASCII_MINUS) + ']';
  overrides.inflections = ['(' + zeroX + ', ' + rationalValueText(spec.offset, MINUS_SIGN)
    + '), n₁ ∈ ℤ'];
  overrides.maxima = ['(' + maximumX + ', ' + maximumValue + '), n₁ ∈ ℤ'];
  overrides.minima = ['(' + minimumX + ', ' + minimumValue + '), n₁ ∈ ℤ'];
  overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.periodicity = periodTextForSlope(spec.slope);
  overrides.monotoneRows = [
    new AnalysisGridRow('(' + maximumX + ', ' + minimumX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    new AnalysisGridRow('(' + minimumX + ', ' + nextMaximumX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
  ];
  overrides.yIntercepts = ['y = ' + spec.yInterceptText];

  // 零点：常数项与振幅的精确比较（R² 为有理数）
  const offsetSquare: Rational = spec.offset.multiply(spec.offset);
  if (spec.offset.isZero()) {
    overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
  } else if (offsetSquare.equals(spec.amplitudeSquare)) {
    // 相切零点：c = +A 在极小值处，c = −A 在极大值处
    const source: string = spec.offset.isNegative() ? maximumX : minimumX;
    overrides.xIntercepts = ['(' + source + ', 0), n₁ ∈ ℤ'];
  } else if (offsetSquare.compare(spec.amplitudeSquare) > 0) {
    overrides.xIntercepts = [];
  } else {
    // |c| < A：零点不再是 π 的分数，保留数值采样
    overrides.xIntercepts = null;
  }

  // 奇偶性：弧度/arctan 相位破坏对称；π 相位 0 要求无垂直平移才是奇函数，
  // π 相位 1/2（正弦 → ±cos）无论是否平移都是偶函数——sin²(x) 的值域
  // [0, 1] 正是 offset + A·cos 的偶函数形态。
  if (!spec.phaseRad.isZero() || spec.arctanSign !== 0) {
    data.parity = PARITY_NEITHER;
  } else {
    const modulo: Rational = phaseModuloOne(spec.phasePi);
    if (modulo.isZero()) {
      data.parity = spec.offset.isZero() ? PARITY_ODD : PARITY_NEITHER;
    } else if (modulo.numerator * 2n === modulo.denominator) {
      data.parity = PARITY_EVEN;
    } else {
      data.parity = PARITY_NEITHER;
    }
  }
  return data;
}

/** y 截距文本：参数相位为零时按 cos 项系数精确排版，否则优先识别 ±A 与 0 */
function yInterceptText(offset: Rational, amplitude: Amplitude, value: number,
  baseFree: boolean, cosCoefficient: RadicalCoefficient): string {
  if (baseFree) {
    if (cosCoefficient.isRational()) {
      return rationalValueText(offset.add(cosCoefficient.rational), MINUS_SIGN);
    }
    const magnitude: Amplitude = amplitudeFromRadicalCoefficient(
      new RadicalCoefficient(cosCoefficient.rational.abs(), cosCoefficient.radical));
    return composeValueText(offset, magnitude, cosCoefficient.rational.isNegative() ? -1 : 1,
      MINUS_SIGN);
  }
  if (Math.abs(value - amplitude.value) <= 1e-12 * Math.max(1, amplitude.value)) {
    return amplitude.text;
  }
  if (Math.abs(value + amplitude.value) <= 1e-12 * Math.max(1, amplitude.value)) {
    return MINUS_SIGN + amplitude.text;
  }
  if (Math.abs(value) <= 1e-12) {
    return '0';
  }
  return formatTrigValue(value);
}

/** A·sin(kx+φ) + B·cos(kx+ψ)（可带常数 c）的精确分析；不匹配返回 null */
function analyzeSum(node: ExprNode): GraphAnalysisData | null {
  const scan: SumScan = new SumScan();
  if (!collectSumTerms(node, 1, scan, 0) || scan.terms.length !== 2) {
    return null;
  }
  const first: TrigTerm = scan.terms[0];
  const second: TrigTerm = scan.terms[1];
  if (first.name === second.name || !first.argument.slope.equals(second.argument.slope)) {
    return null;
  }
  const sinTerm: TrigTerm = first.name === 'sin' ? first : second;
  const cosTerm: TrigTerm = first.name === 'cos' ? first : second;
  const a: RadicalCoefficient = sinTerm.coefficient;
  const b: RadicalCoefficient = cosTerm.coefficient;
  if (a.isZero() || b.isZero()) {
    return null;
  }

  let square: Rational;
  let phasePi: Rational;
  let phaseRad: Rational;
  let arctanSign: number;
  let arctanValue: Rational;
  let yValue: number;
  let yText: string;
  if (sinTerm.argument.equals(cosTerm.argument)) {
    // 同相位：R = √(A²+B²)（A/B 可为根式系数），相位 = 参数相位 + atan2(B, A)
    square = a.rational.multiply(a.rational).multiply(new Rational(BigInt(a.radical)))
      .add(b.rational.multiply(b.rational).multiply(new Rational(BigInt(b.radical))));
    const split: PhaseSplit | null = splitCombinedPhase(a, b);
    if (split === null) {
      return null;
    }
    phasePi = sinTerm.argument.pi.add(split.pi);
    phaseRad = sinTerm.argument.rad;
    arctanSign = split.arctanSign;
    arctanValue = split.arctanValue;
    // y 截距取参数相位处的值：f(0) = c + A·sin(φ) + B·cos(φ)
    const baseAngle: number = Math.PI * sinTerm.argument.pi.toNumber()
      + sinTerm.argument.rad.toNumber();
    yValue = scan.offset.toNumber()
      + a.value() * Math.sin(baseAngle) + b.value() * Math.cos(baseAngle);
    const amplitudeForText: Amplitude | null = amplitudeFromSquare(square);
    if (amplitudeForText === null) {
      return null;
    }
    yText = yInterceptText(scan.offset, amplitudeForText, yValue,
      sinTerm.argument.pi.isZero() && sinTerm.argument.rad.isZero(), b);
    return finishSineFamily(sinTerm, amplitudeForText, phasePi, phaseRad, arctanSign,
      arctanValue, scan.offset, square, yValue, yText);
  }

  // 不同相位：合矢量 P·sin(kx)+Q·cos(kx)；仅当 P、Q 可精确识别为单一根式时接管
  if (!a.isRational() || !b.isRational()) {
    return null;
  }
  const sinPhase: number = Math.PI * sinTerm.argument.pi.toNumber()
    + sinTerm.argument.rad.toNumber();
  const cosPhase: number = Math.PI * cosTerm.argument.pi.toNumber()
    + cosTerm.argument.rad.toNumber();
  const pValue: number = a.value() * Math.cos(sinPhase) - b.value() * Math.sin(cosPhase);
  const qValue: number = a.value() * Math.sin(sinPhase) + b.value() * Math.cos(cosPhase);
  const pCoefficient: RadicalCoefficient | null = recognizeRadical(pValue);
  const qCoefficient: RadicalCoefficient | null = recognizeRadical(qValue);
  if (pCoefficient === null || qCoefficient === null
    || (pCoefficient.isZero() && qCoefficient.isZero())) {
    return null;
  }
  square = pCoefficient.rational.multiply(pCoefficient.rational)
    .multiply(new Rational(BigInt(pCoefficient.radical)))
    .add(qCoefficient.rational.multiply(qCoefficient.rational)
      .multiply(new Rational(BigInt(qCoefficient.radical))));
  const split: PhaseSplit | null = splitCombinedPhase(pCoefficient, qCoefficient);
  if (split === null) {
    return null;
  }
  phasePi = split.pi;
  phaseRad = Rational.zero();
  arctanSign = split.arctanSign;
  arctanValue = split.arctanValue;
  const amplitude: Amplitude | null = amplitudeFromSquare(square);
  if (amplitude === null) {
    return null;
  }
  // 合矢量形式下 f(0) = c + Q
  yValue = scan.offset.toNumber() + qCoefficient.value();
  yText = yInterceptText(scan.offset, amplitude, yValue, true, qCoefficient);
  return finishSineFamily(sinTerm, amplitude, phasePi, phaseRad, arctanSign,
    arctanValue, scan.offset, square, yValue, yText);
}

/** 组装正弦族数据 */
function finishSineFamily(term: TrigTerm, amplitude: Amplitude, phasePi: Rational,
  phaseRad: Rational, arctanSign: number, arctanValue: Rational, offset: Rational,
  square: Rational, yValue: number, yText: string): GraphAnalysisData {
  return buildSineFamilyData(new SineFamilySpec(term.argument.slope, amplitude,
    phasePi, phaseRad, arctanSign, arctanValue, offset, square, yValue, yText));
}

/** 积化和差后的 y 截距文本：命中 offset ± A 时按精确排版，其余走近似格式化 */
function productYInterceptText(offset: Rational, amplitude: Amplitude, value: number): string {
  const tolerance: number = 1e-12 * Math.max(1, Math.abs(amplitude.value));
  if (Math.abs(value - (offset.toNumber() + amplitude.value)) <= tolerance) {
    return composeValueText(offset, amplitude, 1, MINUS_SIGN);
  }
  if (Math.abs(value - (offset.toNumber() - amplitude.value)) <= tolerance) {
    return composeValueText(offset, amplitude, -1, MINUS_SIGN);
  }
  return formatTrigValue(value);
}

/**
 * 同斜率三角因子的积化和差：
 *   sin u·sin v = [cos(u−v) − cos(u+v)]/2
 *   cos u·cos v = [cos(u−v) + cos(u+v)]/2
 *   sin u·cos v = [sin(u+v) + sin(u−v)]/2
 * 振荡项频率加倍、相位取 u+v；常数项是 c/2·cos(u−v) 或 c/2·sin(u−v)。
 * 常数项必须可识别为有理数（cos/sin 特殊角）才能用正弦族表示，因此
 * sin(x)·sin(x)、sin(x)·sin(x+π/3)、sin(x)·cos(x+π/2) 精确，
 * sin(x)·sin(x+1) 这类常数项无理的组合仍回退采样。
 */
function analyzeProductToSum(node: ExprNode): GraphAnalysisData | null {
  const additive: AdditiveScan = new AdditiveScan();
  if (!collectAdditiveParts(node, 1, additive, 0) || additive.parts.length !== 1) {
    return null;
  }
  const part: SignedPart = additive.parts[0];
  const scan: ProductScan = new ProductScan();
  if (!collectProductFactors(part.node, scan, 0)) {
    return null;
  }
  if (part.sign < 0) {
    scan.coefficient = scan.coefficient.negate();
  }
  if (scan.names.length !== 2 || scan.arguments.length !== 2) {
    return null;
  }
  if (!scan.coefficient.isRational() || scan.coefficient.isZero()) {
    return null;
  }
  const nameA: string = scan.names[0];
  const nameB: string = scan.names[1];
  if ((nameA !== 'sin' && nameA !== 'cos') || (nameB !== 'sin' && nameB !== 'cos')) {
    return null;
  }
  const argA: TermArgument = scan.arguments[0];
  const argB: TermArgument = scan.arguments[1];
  if (!argA.slope.equals(argB.slope)) {
    return null;
  }
  const coefficient: Rational = scan.coefficient.rational;
  const halfCoefficient: Rational = coefficient.divide(new Rational(2n));

  let constantTerm: Rational;
  let phaseShift: Rational;
  if (nameA === nameB) {
    const deltaPi: Rational = argA.pi.subtract(argB.pi);
    const deltaRad: Rational = argA.rad.subtract(argB.rad);
    const deltaAngle: number = Math.PI * deltaPi.toNumber() + deltaRad.toNumber();
    const cosDelta: Rational | null = recognizeRationalTrig(Math.cos(deltaAngle));
    if (cosDelta === null) {
      return null;
    }
    constantTerm = halfCoefficient.multiply(cosDelta);
    phaseShift = nameA === 'sin' ? new Rational(-1n, 2n) : new Rational(1n, 2n);
  } else {
    const sinArgument: TermArgument = nameA === 'sin' ? argA : argB;
    const cosArgument: TermArgument = nameA === 'sin' ? argB : argA;
    const deltaPi: Rational = sinArgument.pi.subtract(cosArgument.pi);
    const deltaRad: Rational = sinArgument.rad.subtract(cosArgument.rad);
    const deltaAngle: number = Math.PI * deltaPi.toNumber() + deltaRad.toNumber();
    const sinDelta: Rational | null = recognizeRationalTrig(Math.sin(deltaAngle));
    if (sinDelta === null) {
      return null;
    }
    constantTerm = halfCoefficient.multiply(sinDelta);
    phaseShift = Rational.zero();
  }
  // c/2 带符号：负系数把振荡项再平移 π，使振幅保持正数
  if (coefficient.isNegative()) {
    phaseShift = phaseShift.add(Rational.one());
  }
  const totalPi: Rational = argA.pi.add(argB.pi).add(phaseShift);
  const totalRad: Rational = argA.rad.add(argB.rad);
  const amplitudeValue: Rational = coefficient.abs().divide(new Rational(2n));
  const amplitude: Amplitude = amplitudeFromRational(amplitudeValue);
  const offset: Rational = additive.offset.add(constantTerm);
  const square: Rational = amplitudeValue.multiply(amplitudeValue);
  const phaseAngle: number = Math.PI * totalPi.toNumber() + totalRad.toNumber();
  const yValue: number = offset.toNumber() + amplitude.value * Math.sin(phaseAngle);
  const yText: string = productYInterceptText(offset, amplitude, yValue);
  return buildSineFamilyData(new SineFamilySpec(argA.slope.multiply(new Rational(2n)),
    amplitude, totalPi, totalRad, 0, Rational.zero(), offset, square, yValue, yText));
}

/** sin(kx+φ)·cos(kx+φ) = sin(2kx+2φ)/2（可带常数 c）的精确分析；不匹配返回 null */
function analyzeProduct(node: ExprNode): GraphAnalysisData | null {
  const additive: AdditiveScan = new AdditiveScan();
  if (!collectAdditiveParts(node, 1, additive, 0) || additive.parts.length !== 1) {
    return null;
  }
  const part: SignedPart = additive.parts[0];
  const scan: ProductScan = new ProductScan();
  if (!collectProductFactors(part.node, scan, 0)) {
    return null;
  }
  if (part.sign < 0) {
    scan.coefficient = scan.coefficient.negate();
  }
  if (scan.names.length !== 2 || scan.arguments.length !== 2) {
    return null;
  }
  if (scan.names[0] === scan.names[1] || !scan.arguments[0].equals(scan.arguments[1])) {
    return null;
  }
  if (scan.coefficient.isZero()) {
    return null;
  }
  // 半角公式的 1/2 与乘积系数合并；负系数把相位平移 π
  let halfCoefficient: RadicalCoefficient = new RadicalCoefficient(
    scan.coefficient.rational.divide(new Rational(2n)), scan.coefficient.radical);
  let phasePi: Rational = Rational.zero();
  if (halfCoefficient.rational.isNegative()) {
    halfCoefficient = halfCoefficient.negate();
    phasePi = Rational.one();
  }
  const amplitude: Amplitude = amplitudeFromRadicalCoefficient(halfCoefficient);
  const argument: TermArgument = scan.arguments[0];
  const slope: Rational = argument.slope.multiply(new Rational(2n));
  const totalPi: Rational = argument.pi.multiply(new Rational(2n)).add(phasePi);
  const totalRad: Rational = argument.rad.multiply(new Rational(2n));
  const square: Rational = halfCoefficient.rational.multiply(halfCoefficient.rational)
    .multiply(new Rational(BigInt(halfCoefficient.radical)));
  const phaseAngle: number = Math.PI * totalPi.toNumber() + totalRad.toNumber();
  const yValue: number = additive.offset.toNumber()
    + amplitude.value * Math.sin(phaseAngle);
  const phaseFree: boolean = totalPi.isZero() && totalRad.isZero();
  let yText: string;
  if (phaseFree) {
    yText = rationalValueText(additive.offset, MINUS_SIGN);
  } else if (Math.abs(yValue - amplitude.value) <= 1e-12 * Math.max(1, amplitude.value)) {
    yText = amplitude.text;
  } else if (Math.abs(yValue + amplitude.value) <= 1e-12 * Math.max(1, amplitude.value)) {
    yText = MINUS_SIGN + amplitude.text;
  } else if (Math.abs(yValue) <= 1e-12) {
    yText = '0';
  } else {
    yText = formatTrigValue(yValue);
  }
  return buildSineFamilyData(new SineFamilySpec(slope, amplitude, totalPi, totalRad,
    0, Rational.zero(), additive.offset, square, yValue, yText));
}

/**
 * 同频正余弦叠加（含相位/常数/有理斜率）、乘积恒等式与积化和差的精确分析；
 * 不匹配返回 null（调用方保留数值结果）。只处理弧度制。
 */
export function analyzeTrigCombination(node: ExprNode): GraphAnalysisData | null {
  const sum: GraphAnalysisData | null = analyzeSum(node);
  if (sum !== null) {
    return sum;
  }
  const product: GraphAnalysisData | null = analyzeProduct(node);
  if (product !== null) {
    return product;
  }
  return analyzeProductToSum(node);
}
