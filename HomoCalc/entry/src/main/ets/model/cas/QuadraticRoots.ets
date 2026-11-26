/**
 * 二次多项式零点的精确文本（求根公式化简）。
 *
 * 数值求根只给 ±1.41421，原版面板应写成 `x = −√2`、`x = √2`；
 * 求根公式 x = (−b ± √Δ)/(2a) 在有理系数下总能化成
 *   p ± q√r   或   (P ± Q√r)/D
 * 其中 Δ 的平方因子已经提出（Δ = S²·r）。例如：
 *   x² − 2        → x = −√2, x = √2
 *   x² + x − 1    → x = (−1 − √5)/2, x = (−1 + √5)/2
 *   2x² − 2x − 1  → x = (1 − √3)/2, x = (1 + √3)/2
 *   x² + 2x + 1   → x = −1（重根只写一次）
 *   x² − 4        → x = −2, x = 2
 *
 * 判别式为负、系数规模过大（超出 Number 安全范围）时返回 null，
 * 调用方保留原有数值排版。
 */

import { Polynomial } from './Polynomial';
import { Rational } from './Rational';

const MAX_RADICAND: number = 1e12;
const MAX_INTEGER: bigint = 9007199254740991n;
const MINUS: string = '−';

/** 一个精确零点：数值（用于排序/过滤）与排版文本 */
export class ExactZero {
  readonly value: number;
  readonly text: string;

  constructor(value: number, text: string) {
    this.value = value;
    this.text = text;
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

function gcdBig(left: bigint, right: bigint): bigint {
  let a: bigint = left < 0n ? -left : left;
  let b: bigint = right < 0n ? -right : right;
  while (b !== 0n) {
    const remainder: bigint = a % b;
    a = b;
    b = remainder;
  }
  return a;
}

function absBig(value: bigint): bigint {
  return value < 0n ? -value : value;
}

function unsignedText(value: bigint): string {
  return absBig(value).toString();
}

function signedText(value: bigint): string {
  return (value < 0n ? MINUS : '') + unsignedText(value);
}

/** 有理数的精确文本：整数或最简分数（负数用数学减号） */
function rationalText(value: Rational): string {
  if (value.denominator === 1n) {
    return signedText(value.numerator);
  }
  return (value.numerator < 0n ? MINUS : '') + unsignedText(value.numerator)
    + '/' + value.denominator.toString();
}

/**
 * (P + sign·Q√r)/D 的文本；D = 1 时省略分母，P = 0 时省略有理部。
 * P、Q 为整数（Q > 0），sign 为 +1 / −1。
 */
function radicalText(prefix: bigint, coefficient: bigint, sign: number,
  radicand: number, denominator: bigint): string {
  const radical: string = (coefficient === 1n ? '' : coefficient.toString())
    + '√' + radicand.toString();
  const operator: string = sign < 0 ? ' − ' : ' + ';
  if (denominator === 1n) {
    if (prefix === 0n) {
      return (sign < 0 ? MINUS : '') + radical;
    }
    return signedText(prefix) + operator + radical;
  }
  if (prefix === 0n) {
    return (sign < 0 ? MINUS : '') + radical + '/' + denominator.toString();
  }
  return '(' + signedText(prefix) + operator + radical + ')/' + denominator.toString();
}

/** 按数值升序排列 */
function sortZeros(zeros: ExactZero[]): ExactZero[] {
  zeros.sort((left: ExactZero, right: ExactZero) => left.value - right.value);
  return zeros;
}

/**
 * 二次多项式的精确零点；非二次、无实根或规模过大返回 null。
 * 返回值已按 x 升序排列。
 */
export function exactQuadraticZeros(polynomial: Polynomial): ExactZero[] | null {
  if (polynomial.degree() !== 2) {
    return null;
  }
  const a: Rational = polynomial.coefficient(2);
  const b: Rational = polynomial.coefficient(1);
  const c: Rational = polynomial.coefficient(0);
  if (a.isZero()) {
    return null;
  }
  const discriminant: Rational = b.multiply(b)
    .subtract(new Rational(4n).multiply(a).multiply(c));
  if (discriminant.isNegative()) {
    return null;
  }
  const twoA: Rational = new Rational(2n).multiply(a);
  if (discriminant.isZero()) {
    const root: Rational = b.negate().divide(twoA);
    return [new ExactZero(root.toNumber(), rationalText(root))];
  }
  const discriminantNumerator: number = Number(discriminant.numerator);
  const discriminantDenominator: number = Number(discriminant.denominator);
  if (!isFinite(discriminantNumerator) || !isFinite(discriminantDenominator)
    || discriminantNumerator <= 0 || discriminantDenominator <= 0
    || discriminantNumerator > MAX_RADICAND || discriminantDenominator > MAX_RADICAND) {
    return null;
  }
  const product: number = discriminantNumerator * discriminantDenominator;
  if (!isFinite(product) || product <= 0 || product > MAX_RADICAND) {
    return null;
  }
  // √Δ = √(n/d) = √(n·d)/d = S·√r/d
  const split: SquareSplit = squareSplitOf(product);
  const rationalPart: Rational = b.negate().divide(twoA);
  const radicalCoefficient: Rational = new Rational(BigInt(split.square),
    BigInt(discriminantDenominator)).divide(twoA);
  if (radicalCoefficient.isZero()) {
    return null;
  }
  if (split.residual === 1) {
    const first: Rational = rationalPart.add(radicalCoefficient);
    const second: Rational = rationalPart.subtract(radicalCoefficient);
    return sortZeros([
      new ExactZero(first.toNumber(), rationalText(first)),
      new ExactZero(second.toNumber(), rationalText(second)),
    ]);
  }
  const magnitude: Rational = radicalCoefficient.abs();
  const radicalValue: number = Math.sqrt(split.residual);
  const plusValue: number = rationalPart.toNumber() + radicalCoefficient.toNumber() * radicalValue;
  const minusValue: number = rationalPart.toNumber() - radicalCoefficient.toNumber() * radicalValue;
  // 通分 P + sign·|Q|√r：common 为两个分母的最小公倍数
  const rationalDenominator: bigint = rationalPart.denominator;
  const radicalDenominator: bigint = magnitude.denominator;
  const common: bigint = rationalDenominator / gcdBig(rationalDenominator, radicalDenominator)
    * radicalDenominator;
  if (common <= 0n || common > MAX_INTEGER) {
    return null;
  }
  const prefixNumerator: bigint = rationalPart.numerator * (common / rationalDenominator);
  const radicalNumerator: bigint = magnitude.numerator * (common / radicalDenominator);
  const divisor: bigint = gcdBig(gcdBig(absBig(prefixNumerator), radicalNumerator), common);
  if (divisor <= 0n) {
    return null;
  }
  const prefix: bigint = prefixNumerator / divisor;
  const coefficient: bigint = radicalNumerator / divisor;
  const denominator: bigint = common / divisor;
  const positiveText: string = radicalText(prefix, coefficient, 1, split.residual, denominator);
  const negativeText: string = radicalText(prefix, coefficient, -1, split.residual, denominator);
  // 根号系数为负时，数学上的“加”对应 negativeText
  const plusText: string = radicalCoefficient.isNegative() ? negativeText : positiveText;
  const minusText: string = radicalCoefficient.isNegative() ? positiveText : negativeText;
  return sortZeros([
    new ExactZero(plusValue, plusText),
    new ExactZero(minusValue, minusText),
  ]);
}

/** 精确零点文本的完整面板行（带 `x = ` 前缀） */
export function exactZeroTexts(polynomial: Polynomial): string[] | null {
  const zeros: ExactZero[] | null = exactQuadraticZeros(polynomial);
  if (zeros === null) {
    return null;
  }
  const texts: string[] = [];
  for (let i = 0; i < zeros.length; i++) {
    texts.push('x = ' + zeros[i].text);
  }
  return texts;
}

/**
 * 把已有数值零点映射成精确文本；数量或数值不能一一对应时返回 null，
 * 调用方保留数值排版。用于分子/根式内部的二次多项式。
 */
export function exactZeroTextsFor(polynomial: Polynomial, zeros: number[]): string[] | null {
  if (zeros.length === 0) {
    return null;
  }
  const exact: ExactZero[] | null = exactQuadraticZeros(polynomial);
  if (exact === null) {
    return null;
  }
  const texts: string[] = [];
  for (let i = 0; i < zeros.length; i++) {
    let matched: ExactZero | null = null;
    for (let j = 0; j < exact.length; j++) {
      if (Math.abs(exact[j].value - zeros[i]) <= 1e-9) {
        matched = exact[j];
        break;
      }
    }
    if (matched === null) {
      return null;
    }
    texts.push('x = ' + matched.text);
  }
  return texts;
}