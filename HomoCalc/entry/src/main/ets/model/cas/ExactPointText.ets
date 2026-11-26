/**
 * 极值/拐点坐标的精确文本（一次有理根 + 二次根式混合）。
 *
 * 数值求根只给小数；这里对导函数（或二阶导函数）的实根做代数还原：
 *   - 分母 ≤ 1000 的有理根经多项式精确代入验证；
 *   - 剩余二次因式用求根公式写出 α + β√r；
 *   - 再把 x 代回 P(x)/Q(x)（在 ℚ(√r) 上做除法），得到 y 的分数/根式形式。
 *
 * 例：x³−2x²−3x+2 的极值 `((2 ± √13)/3, …)`；
 *     x⁴+x³−2x²−3x+2 的极大 `(−3/4, 773/256)`、拐点 `((−3 ± √57)/12, …)`。
 *
 * 任一点无法精确还原时整组返回 null，调用方保留数值排版。
 */

import { AnalysisPoint } from './Types';
import { Polynomial } from './Polynomial';
import { Rational } from './Rational';
import { RationalFunction } from './RationalFunction';
import { ExactZero, exactQuadraticZeros } from './QuadraticRoots';
import {
  ExactExpression,
  ExactTerm,
  exactExpressionText,
  EXACT_MINUS,
  radicalFormOf,
  RadicalForm,
  rationalText,
} from './ExactFormat';

const MAX_RATIONAL_DENOMINATOR: number = 1000;
const RECOGNIZE_TOLERANCE: number = 1e-9;
const MATCH_TOLERANCE: number = 1e-6;

/** 一个实根的精确形式：有理数或 α + β√r */
class ExactRootForm {
  readonly value: number;
  readonly rational: Rational | null;
  readonly alpha: Rational;
  readonly beta: Rational;
  readonly radicand: number;

  constructor(value: number, rational: Rational | null, alpha: Rational, beta: Rational,
    radicand: number) {
    this.value = value;
    this.rational = rational;
    this.alpha = alpha;
    this.beta = beta;
    this.radicand = radicand;
  }

  static fromRational(value: Rational): ExactRootForm {
    return new ExactRootForm(value.toNumber(), value, value, Rational.zero(), 1);
  }
}

/** a + b√r 形式的数（域 ℚ(√r) 上的元素） */
class QuadraticField {
  readonly rational: Rational;
  readonly radical: Rational;
  readonly radicand: number;

  constructor(rational: Rational, radical: Rational, radicand: number) {
    this.rational = rational;
    this.radical = radical;
    this.radicand = radicand;
  }

  value(): number {
    return this.rational.toNumber() + this.radical.toNumber() * Math.sqrt(this.radicand);
  }
}

function matchRationalRoot(value: number, polynomial: Polynomial): Rational | null {
  if (!isFinite(value)) {
    return null;
  }
  const scale: number = Math.max(1, Math.abs(value));
  for (let denominator = 1; denominator <= MAX_RATIONAL_DENOMINATOR; denominator++) {
    const numerator: number = Math.round(value * denominator);
    if (Math.abs(value - numerator / denominator) > RECOGNIZE_TOLERANCE * scale) {
      continue;
    }
    const candidate: Rational = new Rational(BigInt(numerator), BigInt(denominator));
    if (polynomial.evaluate(candidate).isZero()) {
      return candidate;
    }
  }
  return null;
}

/** 综合除法：p(x) / (x − root)，要求整除 */
function divideByLinear(polynomial: Polynomial, root: Rational): Polynomial | null {
  const degree: number = polynomial.degree();
  if (degree < 1) {
    return null;
  }
  const quotient: Rational[] = [];
  for (let i = 0; i < degree; i++) {
    quotient.push(Rational.zero());
  }
  let carry: Rational = polynomial.coefficient(degree);
  quotient[degree - 1] = carry;
  for (let i = degree - 1; i >= 1; i--) {
    carry = polynomial.coefficient(i).add(root.multiply(carry));
    quotient[i - 1] = carry;
  }
  const remainder: Rational = polynomial.coefficient(0).add(root.multiply(carry));
  if (!remainder.isZero()) {
    return null;
  }
  return new Polynomial(quotient);
}

/** 二次式的两个精确根（实根；判别式为完全平方时给出有理根） */
function quadraticRootForms(polynomial: Polynomial): ExactRootForm[] {
  const a: Rational = polynomial.coefficient(2);
  const b: Rational = polynomial.coefficient(1);
  const c: Rational = polynomial.coefficient(0);
  const discriminant: Rational = b.multiply(b).subtract(new Rational(4n).multiply(a).multiply(c));
  if (discriminant.isNegative()) {
    return [];
  }
  const twoA: Rational = new Rational(2n).multiply(a);
  const alpha: Rational = b.negate().divide(twoA);
  if (discriminant.isZero()) {
    return [ExactRootForm.fromRational(alpha)];
  }
  const sqrtForm: RadicalForm | null = radicalFormOf(discriminant);
  if (sqrtForm === null) {
    return [];
  }
  const beta: Rational = sqrtForm.coefficient.divide(twoA);
  const valueA: number = alpha.toNumber() + beta.toNumber() * Math.sqrt(sqrtForm.radicand);
  const valueB: number = alpha.toNumber() - beta.toNumber() * Math.sqrt(sqrtForm.radicand);
  if (sqrtForm.radicand === 1) {
    return [
      ExactRootForm.fromRational(alpha.add(beta)),
      ExactRootForm.fromRational(alpha.subtract(beta)),
    ];
  }
  return [
    new ExactRootForm(valueA, null, alpha, beta, sqrtForm.radicand),
    new ExactRootForm(valueB, null, alpha, beta.negate(), sqrtForm.radicand),
  ];
}

/**
 * 由导函数多项式与数值实根还原每个根的精确形式。
 * 支持次数 ≤ 4（有理根逐步除 + 剩余二次），其它次数返回 null。
 */
function exactRootForms(polynomial: Polynomial, realRoots: number[]): ExactRootForm[] | null {
  if (polynomial.degree() > 12) {
    return null;
  }
  let remaining: Polynomial = polynomial;
  const forms: ExactRootForm[] = [];
  const used: Rational[] = [];
  for (let i = 0; i < realRoots.length; i++) {
    let duplicate: boolean = false;
    for (let j = 0; j < used.length; j++) {
      if (Math.abs(used[j].toNumber() - realRoots[i]) <= MATCH_TOLERANCE) {
        duplicate = true;
        break;
      }
    }
    if (duplicate) {
      continue;
    }
    const root: Rational | null = matchRationalRoot(realRoots[i], polynomial);
    if (root === null) {
      continue;
    }
    used.push(root);
    forms.push(ExactRootForm.fromRational(root));
    // 重根：反复做精确除法，直到该因式除尽
    for (let guard = 0; guard <= polynomial.degree(); guard++) {
      const quotient: Polynomial | null = divideByLinear(remaining, root);
      if (quotient === null) {
        break;
      }
      remaining = quotient;
    }
  }
  const degree: number = remaining.degree();
  if (degree === 2 && remaining.coefficient(2).isZero() === false) {
    const quadraticForms: ExactRootForm[] = quadraticRootForms(remaining);
    for (let i = 0; i < quadraticForms.length; i++) {
      forms.push(quadraticForms[i]);
    }
  } else if (degree === 1 && remaining.coefficient(1).isZero() === false) {
    forms.push(ExactRootForm.fromRational(
      remaining.coefficient(0).negate().divide(remaining.coefficient(1))));
  } else if (degree > 2) {
    return null;
  }
  // 每个数值实根都必须命中一个精确形式
  for (let i = 0; i < realRoots.length; i++) {
    let matched: boolean = false;
    const scale: number = Math.max(1, Math.abs(realRoots[i]));
    for (let j = 0; j < forms.length; j++) {
      if (Math.abs(forms[j].value - realRoots[i]) <= MATCH_TOLERANCE * scale) {
        matched = true;
        break;
      }
    }
    if (!matched) {
      return null;
    }
  }
  return forms;
}

function matchForm(forms: ExactRootForm[], value: number): ExactRootForm | null {
  const scale: number = Math.max(1, Math.abs(value));
  for (let i = 0; i < forms.length; i++) {
    if (Math.abs(forms[i].value - value) <= MATCH_TOLERANCE * scale) {
      return forms[i];
    }
  }
  return null;
}

function polynomialAtField(polynomial: Polynomial, x: QuadraticField): QuadraticField {
  let result: QuadraticField = new QuadraticField(Rational.zero(), Rational.zero(), x.radicand);
  for (let index = polynomial.degree(); index >= 0; index--) {
    // result * (a + b√r)
    const rational: Rational = result.rational.multiply(x.rational)
      .add(result.radical.multiply(x.radical).multiply(new Rational(BigInt(x.radicand))));
    const radical: Rational = result.rational.multiply(x.radical)
      .add(result.radical.multiply(x.rational));
    result = new QuadraticField(rational.add(polynomial.coefficient(index)), radical, x.radicand);
  }
  return result;
}

/** (numerator)/(denominator) 在 ℚ(√r) 上的值；分母为零返回 null */
function divideFields(numerator: QuadraticField, denominator: QuadraticField): QuadraticField | null {
  const norm: Rational = denominator.rational.multiply(denominator.rational)
    .subtract(denominator.radical.multiply(denominator.radical)
      .multiply(new Rational(BigInt(denominator.radicand))));
  if (norm.isZero()) {
    return null;
  }
  const rational: Rational = numerator.rational.multiply(denominator.rational)
    .subtract(numerator.radical.multiply(denominator.radical)
      .multiply(new Rational(BigInt(numerator.radicand)))).divide(norm);
  const radical: Rational = numerator.radical.multiply(denominator.rational)
    .subtract(numerator.rational.multiply(denominator.radical)).divide(norm);
  return new QuadraticField(rational, radical, numerator.radicand);
}

/** y 的精确文本：有理数或 α + β√r */
function exactValueText(value: QuadraticField): string {
  if (value.radical.isZero()) {
    return rationalText(value.rational);
  }
  if (value.radicand <= 1) {
    return rationalText(value.rational.add(value.radical));
  }
  return exactExpressionText(new ExactExpression(value.rational,
    [new ExactTerm(value.radical, value.radicand, '')]), EXACT_MINUS);
}

/** x 的精确文本 */
function exactRootText(form: ExactRootForm): string {
  if (form.rational !== null) {
    return rationalText(form.rational);
  }
  return exactExpressionText(new ExactExpression(form.alpha,
    [new ExactTerm(form.beta, form.radicand, '')]), EXACT_MINUS);
}

/** 精确根值 + 文本（用于单调区间端点） */
export class ExactRootText {
  readonly value: number;
  readonly text: string;

  constructor(value: number, text: string) {
    this.value = value;
    this.text = text;
  }
}

/**
 * 导函数（或分母）实根的精确文本列表；无法全部还原时返回 null。
 * 顺序按数值升序，调用方按容差匹配端点。
 */
export function exactRootTexts(polynomial: Polynomial,
  realRoots: number[]): ExactRootText[] | null {
  const forms: ExactRootForm[] | null = exactRootForms(polynomial, realRoots);
  if (forms === null) {
    return null;
  }
  const texts: ExactRootText[] = [];
  for (let i = 0; i < forms.length; i++) {
    texts.push(new ExactRootText(forms[i].value, exactRootText(forms[i])));
  }
  texts.sort((left: ExactRootText, right: ExactRootText) => left.value - right.value);
  return texts;
}

/** 计算函数在精确根处的 y 值文本 */
function exactFunctionValue(fn: RationalFunction, form: ExactRootForm): QuadraticField | null {
  if (form.rational !== null) {
    const denominator: Rational = fn.denominator.evaluate(form.rational);
    if (denominator.isZero()) {
      return null;
    }
    return new QuadraticField(fn.numerator.evaluate(form.rational).divide(denominator),
      Rational.zero(), 1);
  }
  const x: QuadraticField = new QuadraticField(form.alpha, form.beta, form.radicand);
  const numerator: QuadraticField = polynomialAtField(fn.numerator, x);
  const denominator: QuadraticField = polynomialAtField(fn.denominator, x);
  return divideFields(numerator, denominator);
}

/**
 * 一组极值/拐点的精确 `(x, y)` 文本；任一点无法还原时返回 null。
 */
export function exactPointTexts(fn: RationalFunction, polynomial: Polynomial,
  realRoots: number[], points: AnalysisPoint[]): string[] | null {
  if (points.length === 0) {
    return null;
  }
  const forms: ExactRootForm[] | null = exactRootForms(polynomial, realRoots);
  if (forms === null) {
    return null;
  }
  const texts: string[] = [];
  for (let i = 0; i < points.length; i++) {
    const form: ExactRootForm | null = matchForm(forms, points[i].x);
    if (form === null) {
      return null;
    }
    const value: QuadraticField | null = exactFunctionValue(fn, form);
    if (value === null) {
      return null;
    }
    const scale: number = Math.max(1, Math.abs(points[i].y));
    if (Math.abs(value.value() - points[i].y) > MATCH_TOLERANCE * scale) {
      return null;
    }
    texts.push('(' + exactRootText(form) + ', ' + exactValueText(value) + ')');
  }
  return texts;
}

/** 单个点（如仅需极值集合中的某一点）的精确文本；内部按整组还原 */
export function exactPointText(fn: RationalFunction, polynomial: Polynomial,
  realRoots: number[], point: AnalysisPoint): string | null {
  const texts: string[] | null = exactPointTexts(fn, polynomial, realRoots, [point]);
  return texts === null ? null : texts[0];
}

/** 供测试/调试：二次因式的精确根文本 */
export function quadraticRootTexts(polynomial: Polynomial): string[] | null {
  const zeros: ExactZero[] | null = exactQuadraticZeros(polynomial);
  if (zeros === null) {
    return null;
  }
  const texts: string[] = [];
  for (let i = 0; i < zeros.length; i++) {
    texts.push(zeros[i].text);
  }
  return texts;
}