/**
 * 精确数值排版工具：有理数（最简分数）与 α + β√r 形式。
 *
 * 供二次/三次零点、极值点坐标与 y 截距复用；所有文本使用数学减号 `−`，
 * 有理数写成 `p/q` 而不是小数，根式写成 `q√r`（系数 1 省略）。
 */

import { Rational } from './Rational';

export const EXACT_MINUS: string = '−';

const MAX_RADICAND: number = 1e12;

class SquareSplit {
  readonly square: number;
  readonly residual: number;

  constructor(square: number, residual: number) {
    this.square = square;
    this.residual = residual;
  }
}

export function gcdBig(left: bigint, right: bigint): bigint {
  let a: bigint = left < 0n ? -left : left;
  let b: bigint = right < 0n ? -right : right;
  while (b !== 0n) {
    const remainder: bigint = a % b;
    a = b;
    b = remainder;
  }
  return a;
}

export function absBig(value: bigint): bigint {
  return value < 0n ? -value : value;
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

/** 最简分数文本（整数或 p/q），减号用数学符号 */
export function rationalText(value: Rational): string {
  return rationalTextWithSign(value, EXACT_MINUS);
}

/** 最简分数文本，可指定负号字符（区间文本用 ASCII '-'） */
export function rationalTextWithSign(value: Rational, minusSign: string): string {
  if (value.isZero()) {
    return '0';
  }
  const magnitude: bigint = absBig(value.numerator);
  const sign: string = value.numerator < 0n ? minusSign : '';
  if (value.denominator === 1n) {
    return sign + magnitude.toString();
  }
  return sign + magnitude.toString() + '/' + value.denominator.toString();
}

/** 系数 q·√r（r 为无平方因子整数，r = 1 表示有理数） */
export class RadicalForm {
  readonly coefficient: Rational;
  readonly radicand: number;

  constructor(coefficient: Rational, radicand: number) {
    this.coefficient = coefficient;
    this.radicand = radicand;
  }

  value(): number {
    return this.coefficient.toNumber() * Math.sqrt(this.radicand);
  }

  isRational(): boolean {
    return this.radicand === 1;
  }
}

/** √value = q·√r（value > 0）；规模过大返回 null */
export function radicalFormOf(value: Rational): RadicalForm | null {
  if (value.isNegative() || value.isZero()) {
    return null;
  }
  const numerator: number = Number(value.numerator);
  const denominator: number = Number(value.denominator);
  if (!isFinite(numerator) || !isFinite(denominator)
    || numerator <= 0 || denominator <= 0
    || numerator > MAX_RADICAND || denominator > MAX_RADICAND) {
    return null;
  }
  // √(n/d) = √(n·d)/d
  const product: number = numerator * denominator;
  if (!isFinite(product) || product > MAX_RADICAND) {
    return null;
  }
  const split: SquareSplit = squareSplitOf(product);
  const coefficient: Rational = new Rational(BigInt(split.square), BigInt(denominator));
  return new RadicalForm(coefficient, split.residual);
}

/** q·√r 再乘一个有理数因子 */
export function multiplyRadical(form: RadicalForm, factor: Rational): RadicalForm {
  return new RadicalForm(form.coefficient.multiply(factor), form.radicand);
}

/**
 * q·√r 再乘 √factor（factor 为正整数）：
 * √r·√factor = S·√residual，S²·residual = r·factor。
 */
export function scaleRadicand(form: RadicalForm, factor: number): RadicalForm | null {
  if (!Number.isInteger(factor) || factor <= 0) {
    return null;
  }
  const split: SquareSplit = squareSplitOf(form.radicand * factor);
  const coefficient: Rational = form.coefficient.multiply(new Rational(BigInt(split.square)));
  return new RadicalForm(coefficient, split.residual);
}

/** 带符号的根式文本：`−√13/3`、`8√13/169`、`−2` */
export function radicalFormText(form: RadicalForm, minusSign: string): string {
  return radicalTermText(form.coefficient, form.radicand, minusSign);
}

/** 系数·√r 的文本（系数可为正负、可为分数；r = 1 退化为有理文本） */
export function radicalTermText(coefficient: Rational, radicand: number, minusSign: string): string {
  if (radicand <= 1) {
    return rationalTextWithSign(coefficient, minusSign);
  }
  const magnitude: bigint = absBig(coefficient.numerator);
  const sign: string = coefficient.numerator < 0n ? minusSign : '';
  const head: string = (magnitude === 1n ? '' : magnitude.toString())
    + '√' + radicand.toString();
  if (coefficient.denominator === 1n) {
    return sign + head;
  }
  return sign + head + '/' + coefficient.denominator.toString();
}

/** 精确表达式的一项：coefficient·√radicand·suffix（suffix 可为空） */
export class ExactTerm {
  readonly coefficient: Rational;
  readonly radicand: number;
  readonly suffix: string;

  constructor(coefficient: Rational, radicand: number, suffix: string) {
    this.coefficient = coefficient;
    this.radicand = radicand;
    this.suffix = suffix;
  }
}

/** 精确表达式：rational + Σ coefficient·√radicand·suffix */
export class ExactExpression {
  readonly rational: Rational;
  readonly terms: ExactTerm[];

  constructor(rational: Rational, terms: ExactTerm[]) {
    this.rational = rational;
    this.terms = terms;
  }
}

function lcmBig(left: bigint, right: bigint): bigint {
  if (left === 0n || right === 0n) {
    return 0n;
  }
  return left / gcdBig(left, right) * right;
}

/** 一项的分子文本：`2√13 cos(...)`（系数 1 时省略） */
function termNumeratorText(numerator: bigint, radicand: number, suffix: string): string {
  const magnitude: bigint = absBig(numerator);
  let text: string = magnitude === 1n ? '' : magnitude.toString();
  if (radicand > 1) {
    text += '√' + radicand.toString();
  }
  if (suffix.length > 0) {
    text += ' ' + suffix;
  }
  return text;
}

/**
 * 表达式文本：各项通分后写成单个分数或和式。
 * 例：2/3 + (2/3)√13 cos(θ) → `(2 + 2√13 cos(θ))/3`；
 *     1/2 − √3/2 → `(1 − √3)/2`。
 */
export function exactExpressionText(expression: ExactExpression,
  minusSign: string): string {
  let denominator: bigint = expression.rational.denominator;
  for (let i = 0; i < expression.terms.length; i++) {
    denominator = lcmBig(denominator, expression.terms[i].coefficient.denominator);
  }
  if (denominator <= 0n) {
    return '';
  }
  const numerators: bigint[] = [];
  const rationalNumerator: bigint = expression.rational.numerator
    * (denominator / expression.rational.denominator);
  let divisor: bigint = denominator;
  for (let i = 0; i < expression.terms.length; i++) {
    const term: ExactTerm = expression.terms[i];
    const numerator: bigint = term.coefficient.numerator * (denominator / term.coefficient.denominator);
    numerators.push(numerator);
    divisor = gcdBig(divisor, absBig(numerator));
  }
  divisor = gcdBig(divisor, absBig(rationalNumerator));
  if (divisor <= 0n) {
    divisor = 1n;
  }
  const reducedDenominator: bigint = denominator / divisor;
  const firstNumerator: bigint = rationalNumerator / divisor;

  let body: string = '';
  if (firstNumerator !== 0n) {
    body = (firstNumerator < 0n ? minusSign : '') + absBig(firstNumerator).toString();
  }
  for (let i = 0; i < expression.terms.length; i++) {
    const numerator: bigint = numerators[i] / divisor;
    if (numerator === 0n) {
      continue;
    }
    const part: string = termNumeratorText(numerator, expression.terms[i].radicand,
      expression.terms[i].suffix);
    if (body.length === 0) {
      body = (numerator < 0n ? minusSign : '') + part;
    } else {
      body += (numerator < 0n ? ' ' + minusSign + ' ' : ' + ') + part;
    }
  }
  if (body.length === 0) {
    return '0';
  }
  if (reducedDenominator === 1n) {
    return body;
  }
  return '(' + body + ')/' + reducedDenominator.toString();
}

/** 只有一个根式项的表达式（α + β√r）的文本 */
export function radicalSumText(rational: Rational, coefficient: Rational,
  radicand: number, minusSign: string): string {
  if (coefficient.isZero()) {
    return rationalTextWithSign(rational, minusSign);
  }
  if (radicand <= 1) {
    return rationalTextWithSign(rational.add(coefficient), minusSign);
  }
  return exactExpressionText(new ExactExpression(rational,
    [new ExactTerm(coefficient, radicand, '')]), minusSign);
}