/**
 * 同频正余弦叠加与乘积恒等式的精确分析。
 *
 * 数值兜底对 `sin(x) + cos(x)` 只能给出 8 个采样零点/极值与带误差的值域，
 * 而这两个形态都有闭式族表达：
 *
 *   - 叠加：A·sin(kx) + B·cos(kx) = R·sin(kx + δ)，
 *     R = √(A² + B²)，δ = atan2(B, A)。
 *     δ 是 π 的有理分数时（|B/A| = 1，如 sin(x) + cos(x) → π/4）沿用
 *     三角族既有的 π 分数写法；否则写成 arctan 型相位（如 2sin(x) + 3cos(x)
 *     → x = πn₁ − arctan(3/2)）。
 *   - 乘积：sin(kx)·cos(kx) = sin(2kx)/2（同参数），化为斜率 2k 的正弦族。
 *
 * 振幅文本补上了有理数开方：3sin(x) + 4cos(x) → 5，sin(x) + cos(x) → √2，
 * sin(x) + 2cos(x) → √5，√3·sin(x) + cos(x) → 2。
 * 只接管裸参数（无相位）与可精确表示的系数；带相位的叠加、乘积加常数等
 * 仍走数值兜底。由 FallbackEnrichment 在弧度制下调用。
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
  GeneralLinear,
  familyText,
  formatTrigValue,
  parseGeneralLinear,
  periodText,
  plainRationalText,
} from './TrigAnalysis';

const MAX_TRIG_SLOPE: number = 12;
const MAX_DEPTH: number = 10;
/** 系数绝对值上限：超过后不再做符号推演（与三角外层变换一致） */
const MAX_COEF_VALUE: number = 1e4;
/** R² 的分子/分母上限：保证开方的平方因子分解在 Number 精度内 */
const MAX_RADICAND: number = 1e9;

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

/** 振幅文本与数值：text 为精确排版（√13、5、0.5），value 供数值字段使用 */
class Amplitude {
  readonly text: string;
  readonly value: number;

  constructor(text: string, value: number) {
    this.text = text;
    this.value = value;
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

/** 正弦族描述：A·sin(kx + δ)，δ = phasePi·π + arctanSign·arctan(arctanValue) */
class SineFamilySpec {
  readonly slope: number;
  readonly amplitude: Amplitude;
  readonly phasePi: Rational;
  readonly arctanSign: number;
  readonly arctanValue: Rational;

  constructor(slope: number, amplitude: Amplitude, phasePi: Rational,
    arctanSign: number, arctanValue: Rational) {
    this.slope = slope;
    this.amplitude = amplitude;
    this.phasePi = phasePi;
    this.arctanSign = arctanSign;
    this.arctanValue = arctanValue;
  }
}

/** 单个三角项：coeff·sin(kx)（或 cos），k 为正整数、无相位 */
class TrigTerm {
  readonly name: string;
  readonly slope: number;
  readonly coefficient: RadicalCoefficient;

  constructor(name: string, slope: number, coefficient: RadicalCoefficient) {
    this.name = name;
    this.slope = slope;
    this.coefficient = coefficient;
  }

  negate(): TrigTerm {
    return new TrigTerm(this.name, this.slope, this.coefficient.negate());
  }
}

/** 乘积扫描：A·sin(kx)·cos(kx) 的系数与两个三角因子 */
class ProductScan {
  coefficient: RadicalCoefficient = new RadicalCoefficient(Rational.one(), 1);
  names: string[] = [];
  slopes: number[] = [];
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
    let index: number = primes.indexOf(remaining);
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

/** 裸参数 kx 的斜率 k（正整数）；含相位、π 吸收或非整数斜率时返回 null */
function bareSlope(argument: ExprNode): number | null {
  const linear: GeneralLinear | null = parseGeneralLinear(argument);
  if (linear === null) {
    return null;
  }
  if (linear.lambdaIsPi || linear.unitKind !== 'none' || linear.phaseUnitKind !== 'none') {
    return null;
  }
  if (!linear.pi.isZero() || !linear.rad.isZero()) {
    return null;
  }
  if (!linear.k.isInteger() || linear.k.isNegative() || linear.k.isZero()) {
    return null;
  }
  const slope: number = Number(linear.k.numerator);
  if (!isFinite(slope) || slope < 1 || slope > MAX_TRIG_SLOPE) {
    return null;
  }
  return slope;
}

/** 单项 A·sin(kx) / A·cos(kx)；其它形态返回 null */
function parseScaledTrigTerm(node: ExprNode, depth: number): TrigTerm | null {
  if (depth > MAX_DEPTH) {
    return null;
  }
  if (node instanceof FunctionNode) {
    if (node.name !== 'sin' && node.name !== 'cos') {
      return null;
    }
    const slope: number | null = bareSlope(node.argument);
    if (slope === null) {
      return null;
    }
    return new TrigTerm(node.name, slope, new RadicalCoefficient(Rational.one(), 1));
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
        return product !== null ? new TrigTerm(inner.name, inner.slope, product) : null;
      }
      const rightCoef: RadicalCoefficient | null = parseCoefficient(node.right, depth + 1);
      if (rightCoef !== null) {
        const inner: TrigTerm | null = parseScaledTrigTerm(node.left, depth + 1);
        if (inner === null) {
          return null;
        }
        const product: RadicalCoefficient | null = multiplyCoefficient(inner.coefficient, rightCoef);
        return product !== null ? new TrigTerm(inner.name, inner.slope, product) : null;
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
      return quotient !== null ? new TrigTerm(inner.name, inner.slope, quotient) : null;
    }
  }
  return null;
}

/** 把 A·sin + B·cos 形式的和式拆成带符号三角项；出现常数/其它函数时失败 */
function collectSumTerms(node: ExprNode, sign: number, terms: TrigTerm[], depth: number): boolean {
  if (depth > MAX_DEPTH) {
    return false;
  }
  if (node instanceof UnaryNode) {
    if (node.operator === '+') {
      return collectSumTerms(node.operand, sign, terms, depth + 1);
    }
    if (node.operator === '-') {
      return collectSumTerms(node.operand, -sign, terms, depth + 1);
    }
    return false;
  }
  if (node instanceof BinaryNode && (node.operator === '+' || node.operator === '-')) {
    const rightSign: number = node.operator === '+' ? sign : -sign;
    return collectSumTerms(node.left, sign, terms, depth + 1)
      && collectSumTerms(node.right, rightSign, terms, depth + 1);
  }
  const term: TrigTerm | null = parseScaledTrigTerm(node, depth + 1);
  if (term === null) {
    return false;
  }
  terms.push(new TrigTerm(term.name, term.slope, sign > 0 ? term.coefficient
    : term.coefficient.negate()));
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
    scan.slopes.push(term.slope);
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
    if (Math.abs(scaled - numerator) <= 1e-9) {
      return new Rational(BigInt(numerator), BigInt(denominator));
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
    return new Amplitude(formatTrigValue(numeratorRoot / denominatorRoot), value);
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
  const divisor: number = greatestCommonDivisor(rationalNumerator, rationalDenominator);
  rationalNumerator /= divisor;
  rationalDenominator /= divisor;
  const radical: number = residualSplit.residual;
  if (radical === 1) {
    return new Amplitude(formatTrigValue(rationalNumerator / rationalDenominator), value);
  }
  const head: string = (rationalNumerator === 1 ? '' : rationalNumerator.toString())
    + '√' + radical.toString();
  const text: string = rationalDenominator === 1 ? head : head + '/' + rationalDenominator.toString();
  return new Amplitude(text, value);
}

function greatestCommonDivisor(left: number, right: number): number {
  let a: number = Math.abs(left);
  let b: number = Math.abs(right);
  while (b !== 0) {
    const remainder: number = a % b;
    a = b;
    b = remainder;
  }
  return a === 0 ? 1 : a;
}

/** 有理振幅（乘积恒等式）：A 为正、文本用 6 位有效数字 */
function amplitudeFromRational(value: Rational): Amplitude {
  return new Amplitude(formatTrigValue(value.toNumber()), value.toNumber());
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
  return new Amplitude(text, coefficient.value());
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

/** π(A·n₁ + offset)/slope 的族文本（A 为 1 或 2） */
function piFamilyText(coeffN: number, offset: Rational, slope: number): string {
  const denominator: number = Number(offset.denominator);
  const numerator: number = Number(offset.numerator);
  if (!isFinite(denominator) || !isFinite(numerator) || denominator === 0) {
    return '';
  }
  return familyText(coeffN * denominator, numerator, denominator * slope);
}

/** 追加 arctan 型相位项：−sign·arctan(t)/slope */
function appendArctanPhase(base: string, sign: number, value: Rational, slope: number): string {
  if (sign === 0) {
    return base;
  }
  const body: string = 'arctan(' + plainRationalText(value) + ')';
  const term: string = slope === 1 ? body : body + '/' + slope.toString();
  return base + (sign > 0 ? ' − ' : ' + ') + term;
}

/** 正弦族 A·sin(kx + δ) 的完整面板数据 */
function buildSineFamilyData(spec: SineFamilySpec): GraphAnalysisData {
  const half: Rational = new Rational(1n, 2n);
  const threeHalf: Rational = new Rational(3n, 2n);
  const fiveHalf: Rational = new Rational(5n, 2n);
  const amplitudeText: string = spec.amplitude.text;
  // 零点/拐点只依赖相位模 π；极值/单调族依赖相位模 2π
  const zeroPhase: Rational = phaseModuloOne(spec.phasePi);
  const extremumPhase: Rational = phaseModuloTwo(spec.phasePi);
  const zeroX: string = appendArctanPhase(
    piFamilyText(1, zeroPhase.negate(), spec.slope), spec.arctanSign,
    spec.arctanValue, spec.slope);
  const maximumX: string = appendArctanPhase(
    piFamilyText(2, half.subtract(extremumPhase), spec.slope), spec.arctanSign,
    spec.arctanValue, spec.slope);
  const minimumX: string = appendArctanPhase(
    piFamilyText(2, threeHalf.subtract(extremumPhase), spec.slope), spec.arctanSign,
    spec.arctanValue, spec.slope);
  const nextMaximumX: string = appendArctanPhase(
    piFamilyText(2, fiveHalf.subtract(extremumPhase), spec.slope), spec.arctanSign,
    spec.arctanValue, spec.slope);

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.domain = IntervalSet.all();
  data.range = IntervalSet.closed(-spec.amplitude.value, spec.amplitude.value);
  data.monotoneStatus = MONOTONE_STATUS_OK;

  overrides.domain = 'x ∈ ℝ';
  overrides.range = 'y ∈ [-' + amplitudeText + ', ' + amplitudeText + ']';
  overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
  overrides.inflections = ['(' + zeroX + ', 0), n₁ ∈ ℤ'];
  overrides.maxima = ['(' + maximumX + ', ' + amplitudeText + '), n₁ ∈ ℤ'];
  overrides.minima = ['(' + minimumX + ', −' + amplitudeText + '), n₁ ∈ ℤ'];
  overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  overrides.periodicity = periodText(spec.slope, false);
  overrides.monotoneRows = [
    new AnalysisGridRow('(' + maximumX + ', ' + minimumX + '), n₁ ∈ ℤ', MONOTONE_DECREASING),
    new AnalysisGridRow('(' + minimumX + ', ' + nextMaximumX + '), n₁ ∈ ℤ', MONOTONE_INCREASING),
  ];

  // 奇偶性由合相位决定：δ ≡ 0 (mod π) 为奇函数，δ ≡ π/2 (mod π) 为偶函数
  if (spec.arctanSign !== 0) {
    data.parity = PARITY_NEITHER;
  } else {
    const modulo: Rational = phaseModuloOne(spec.phasePi);
    if (modulo.isZero()) {
      data.parity = PARITY_ODD;
    } else if (modulo.numerator * 2n === modulo.denominator) {
      data.parity = PARITY_EVEN;
    } else {
      data.parity = PARITY_NEITHER;
    }
  }
  return data;
}

/** 叠加形态的 y 截距（相量为零时恰为 cos 项系数） */
function applyYIntercept(data: GraphAnalysisData, coefficient: RadicalCoefficient): void {
  const value: number = coefficient.value();
  data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
  if (data.overrides === null) {
    return;
  }
  if (coefficient.isRational()) {
    data.overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
    return;
  }
  const magnitude: RadicalCoefficient = coefficient.rational.isNegative()
    ? coefficient.negate() : coefficient;
  const numerator: number = Number(magnitude.rational.numerator);
  const denominator: number = Number(magnitude.rational.denominator);
  let body: string = (numerator === 1 ? '' : numerator.toString()) + '√' + coefficient.radical.toString();
  if (denominator !== 1) {
    body += '/' + denominator.toString();
  }
  data.overrides.yIntercepts = ['y = ' + (coefficient.rational.isNegative() ? '−' : '') + body];
}

/** A·sin(kx) + B·cos(kx) 的精确分析；不匹配返回 null */
function analyzeSum(node: ExprNode): GraphAnalysisData | null {
  const terms: TrigTerm[] = [];
  if (!collectSumTerms(node, 1, terms, 0) || terms.length !== 2) {
    return null;
  }
  const first: TrigTerm = terms[0];
  const second: TrigTerm = terms[1];
  if (first.name === second.name || first.slope !== second.slope) {
    return null;
  }
  const sinTerm: TrigTerm = first.name === 'sin' ? first : second;
  const cosTerm: TrigTerm = first.name === 'cos' ? first : second;
  const a: RadicalCoefficient = sinTerm.coefficient;
  const b: RadicalCoefficient = cosTerm.coefficient;

  // R² = A² + B²（根式平方后为有理数）
  const square: Rational = a.rational.multiply(a.rational)
    .multiply(new Rational(BigInt(a.radical)))
    .add(b.rational.multiply(b.rational).multiply(new Rational(BigInt(b.radical))));
  if (square.isZero()) {
    return null;
  }
  const amplitude: Amplitude | null = amplitudeFromSquare(square);
  if (amplitude === null) {
    return null;
  }
  const phase: PhaseSplit | null = splitCombinedPhase(a, b);
  if (phase === null) {
    return null;
  }
  const data: GraphAnalysisData = buildSineFamilyData(
    new SineFamilySpec(sinTerm.slope, amplitude, phase.pi, phase.arctanSign,
      phase.arctanValue));
  applyYIntercept(data, b);
  return data;
}

/** sin(kx)·cos(kx) = sin(2kx)/2 的精确分析；不匹配返回 null */
function analyzeProduct(node: ExprNode): GraphAnalysisData | null {
  const scan: ProductScan = new ProductScan();
  if (!collectProductFactors(node, scan, 0)) {
    return null;
  }
  if (scan.names.length !== 2 || scan.slopes.length !== 2) {
    return null;
  }
  if (scan.names[0] === scan.names[1] || scan.slopes[0] !== scan.slopes[1]) {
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
  const slope: number = scan.slopes[0] * 2;
  const data: GraphAnalysisData = buildSineFamilyData(
    new SineFamilySpec(slope, amplitude, phasePi, 0, Rational.zero()));
  // sin(kx)·cos(kx) 在 x = 0 处为 0
  data.yIntercept = 0;
  if (data.overrides !== null) {
    data.overrides.yIntercepts = ['y = 0'];
  }
  return data;
}

/**
 * 同频正余弦叠加/乘积的精确分析；不匹配返回 null（调用方保留数值结果）。
 * 只处理弧度制下的裸参数 kx。
 */
export function analyzeTrigCombination(node: ExprNode): GraphAnalysisData | null {
  const sum: GraphAnalysisData | null = analyzeSum(node);
  if (sum !== null) {
    return sum;
  }
  return analyzeProduct(node);
}
