/**
 * 三次多项式零点的精确文本。
 *
 * 两种可写出的情形：
 *   1. 三次式含有理根：综合除法降为二次，复用求根公式
 *      （x³ − x → x = −1, 0, 1；x³ − 3x + 1 这类无有理根的三实根不走这里）；
 *   2. 无有理根且三个实根（判别式 > 0）：三角解法
 *      x_k = 2√(−p/3)·cos( (1/3)arccos( (3q/(2p))·√(−3/p) ) − 2πk/3 ) + shift，
 *      文本保留根式与 arccos，如 x³−2x²−3x+2 的根写成
 *      `(2 + 2√13 cos(arccos(8√13/169)/3))/3` 等形式。
 *
 * 其余情形（无有理根且只有一个实根）返回 null，保留数值排版。
 */

import { Polynomial } from './Polynomial';
import { Rational } from './Rational';
import { ExactZero, exactQuadraticZeros } from './QuadraticRoots';
import {
  ExactExpression,
  ExactTerm,
  exactExpressionText,
  EXACT_MINUS,
  multiplyRadical,
  radicalFormOf,
  radicalFormText,
  RadicalForm,
  rationalText,
  scaleRadicand,
} from './ExactFormat';

const MAX_RATIONAL_DENOMINATOR: number = 1000;
const RECOGNIZE_TOLERANCE: number = 1e-9;
const TWO_PI: number = 2 * Math.PI;

/** 数值根若是有理数（分母 ≤ 1000）且精确代入多项式为零，返回该有理数 */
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

/** 有理根 + 二次因式 */
function exactWithRationalRoot(polynomial: Polynomial, root: Rational): ExactZero[] | null {
  const a: Rational = polynomial.coefficient(3);
  const b: Rational = polynomial.coefficient(2);
  const c: Rational = polynomial.coefficient(1);
  // (x − r)(a x² + (b + a r)x + (c + b r + a r²))
  const quadratic: Rational = a;
  const linear: Rational = b.add(a.multiply(root));
  const constant: Rational = c.add(b.multiply(root)).add(a.multiply(root).multiply(root));
  const quotient: Polynomial = new Polynomial([constant, linear, quadratic]);
  const zeros: ExactZero[] = [];
  const quadraticZeros: ExactZero[] | null = exactQuadraticZeros(quotient);
  if (quadraticZeros !== null) {
    for (let i = 0; i < quadraticZeros.length; i++) {
      zeros.push(quadraticZeros[i]);
    }
  }
  zeros.push(new ExactZero(root.toNumber(), rationalText(root)));
  zeros.sort((left: ExactZero, right: ExactZero) => left.value - right.value);
  const deduped: ExactZero[] = [];
  for (let i = 0; i < zeros.length; i++) {
    const scale: number = Math.max(1, Math.abs(zeros[i].value));
    let duplicate: boolean = false;
    for (let j = 0; j < deduped.length; j++) {
      if (Math.abs(deduped[j].value - zeros[i].value) <= 1e-9 * scale) {
        duplicate = true;
        break;
      }
    }
    if (!duplicate) {
      deduped.push(zeros[i]);
    }
  }
  return deduped;
}

/** 三个实根：三角解法（判别式 > 0） */
function exactTrigonometric(polynomial: Polynomial, realRoots: number[]): ExactZero[] | null {
  if (realRoots.length !== 3) {
    return null;
  }
  const a: Rational = polynomial.coefficient(3);
  const b: Rational = polynomial.coefficient(2);
  const c: Rational = polynomial.coefficient(1);
  const d: Rational = polynomial.coefficient(0);
  const three: Rational = new Rational(3n);
  const shift: Rational = b.negate().divide(three.multiply(a));
  const p: Rational = three.multiply(a).multiply(c).subtract(b.multiply(b))
    .divide(three.multiply(a).multiply(a));
  if (!p.isNegative()) {
    return null;
  }
  const q: Rational = new Rational(2n).multiply(b).multiply(b).multiply(b)
    .subtract(new Rational(9n).multiply(a).multiply(b).multiply(c))
    .add(new Rational(27n).multiply(a).multiply(a).multiply(d))
    .divide(new Rational(27n).multiply(a).multiply(a).multiply(a));

  const minusThree: Rational = new Rational(-3n);
  const sqrtArgument: Rational = minusThree.divide(p); // −3/p > 0
  const sqrtForm: RadicalForm | null = radicalFormOf(sqrtArgument);
  if (sqrtForm === null) {
    return null;
  }
  const ratio: Rational = new Rational(3n).multiply(q).divide(new Rational(2n).multiply(p));
  const kForm: RadicalForm = multiplyRadical(sqrtForm, ratio);
  const kValue: number = kForm.value();
  if (!isFinite(kValue) || Math.abs(kValue) > 1 + 1e-12) {
    return null;
  }
  const amplitudeArgument: Rational = Rational.one().divide(sqrtArgument); // −p/3
  const sqrtAmplitude: RadicalForm | null = radicalFormOf(amplitudeArgument);
  if (sqrtAmplitude === null) {
    return null;
  }
  const amplitude: RadicalForm = multiplyRadical(sqrtAmplitude, new Rational(2n));
  const halfAmplitude: RadicalForm = multiplyRadical(amplitude, new Rational(1n, 2n));
  const sineAmplitude: RadicalForm | null = scaleRadicand(halfAmplitude, 3);
  if (sineAmplitude === null) {
    return null;
  }
  const arccosText: string = 'arccos(' + radicalFormText(kForm, EXACT_MINUS) + ')';
  const cosineSuffix: string = 'cos(' + arccosText + '/3)';
  const sineSuffix: string = 'sin(' + arccosText + '/3)';

  const first: ExactExpression = new ExactExpression(shift,
    [new ExactTerm(amplitude.coefficient, amplitude.radicand, cosineSuffix)]);
  const second: ExactExpression = new ExactExpression(shift, [
    new ExactTerm(halfAmplitude.coefficient.negate(), halfAmplitude.radicand, cosineSuffix),
    new ExactTerm(sineAmplitude.coefficient, sineAmplitude.radicand, sineSuffix),
  ]);
  const third: ExactExpression = new ExactExpression(shift, [
    new ExactTerm(halfAmplitude.coefficient.negate(), halfAmplitude.radicand, cosineSuffix),
    new ExactTerm(sineAmplitude.coefficient.negate(), sineAmplitude.radicand, sineSuffix),
  ]);

  const angle: number = Math.acos(kValue);
  const amplitudeValue: number = amplitude.value();
  const shiftValue: number = shift.toNumber();
  const roots: ExactZero[] = [
    new ExactZero(shiftValue + amplitudeValue * Math.cos(angle / 3),
      exactExpressionText(first, EXACT_MINUS)),
    new ExactZero(shiftValue + amplitudeValue * Math.cos(angle / 3 - TWO_PI / 3),
      exactExpressionText(second, EXACT_MINUS)),
    new ExactZero(shiftValue + amplitudeValue * Math.cos(angle / 3 - 2 * TWO_PI / 3),
      exactExpressionText(third, EXACT_MINUS)),
  ];
  roots.sort((left: ExactZero, right: ExactZero) => left.value - right.value);
  // 数值解与公式值必须一致，避免复数/多根判断失误时输出错误文本
  for (let i = 0; i < roots.length; i++) {
    let matched: boolean = false;
    for (let j = 0; j < realRoots.length; j++) {
      const scale: number = Math.max(1, Math.abs(realRoots[j]));
      if (Math.abs(realRoots[j] - roots[i].value) <= 1e-6 * scale) {
        matched = true;
        break;
      }
    }
    if (!matched) {
      return null;
    }
  }
  return roots;
}

/**
 * 三次多项式的精确零点（升序）；无法精确表达时返回 null。
 * realRoots 为数值求根结果，用于识别有理根与确认三个实根。
 */
export function exactCubicZeros(polynomial: Polynomial, realRoots: number[]): ExactZero[] | null {
  if (polynomial.degree() !== 3) {
    return null;
  }
  for (let i = 0; i < realRoots.length; i++) {
    const root: Rational | null = matchRationalRoot(realRoots[i], polynomial);
    if (root !== null) {
      return exactWithRationalRoot(polynomial, root);
    }
  }
  return exactTrigonometric(polynomial, realRoots);
}

/**
 * 把已有数值零点映射成带 `x = ` 前缀的精确文本；
 * 数量或数值不能一一对应时返回 null。
 */
export function exactCubicZeroTextsFor(polynomial: Polynomial, realRoots: number[],
  zeros: number[]): string[] | null {
  const exact: ExactZero[] | null = exactCubicZeros(polynomial, realRoots);
  if (exact === null) {
    return null;
  }
  const texts: string[] = [];
  for (let i = 0; i < zeros.length; i++) {
    const scale: number = Math.max(1, Math.abs(zeros[i]));
    let matched: ExactZero | null = null;
    for (let j = 0; j < exact.length; j++) {
      if (Math.abs(exact[j].value - zeros[i]) <= 1e-6 * scale) {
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