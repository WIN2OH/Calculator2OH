/**
 * 实系数多项式的全部实根（数值隔离 + 二分）。
 *
 * 思路：递归求导数的实根，用这些临界点把实轴切成单调区间；每个区间内
 * 至多一个根，端点异号则二分，临界点本身为零则记录（处理偶重根）。
 * 对一次、二次直接给出公式解；次数过高或系数溢出时标记 incomplete，
 * 调用方应保留原有数值结果而不是把“没找到根”当成“没有根”。
 * 对应计划 docs/cas-port-plan.md M1-4。
 */

import { Polynomial } from './Polynomial';
import { Rational } from './Rational';

/** 可控的分析规模上限：超过后不保证隔离完整 */
export const MAX_ROOT_DEGREE: number = 40;

const MAX_BISECTION_STEPS: number = 200;
const MAX_BRACKET_STEPS: number = 80;
const ZERO_RELATIVE_TOLERANCE: number = 1e-11;
const ROOT_MERGE_TOLERANCE: number = 1e-7;

/** roots 为实根（已排序、去重）；complete=false 表示无法保证完整 */
export class RealRootResult {
  roots: number[];
  complete: boolean;

  constructor(roots: number[], complete: boolean) {
    this.roots = roots;
    this.complete = complete;
  }
}

function signOf(value: number): number {
  if (value > 0) {
    return 1;
  }
  if (value < 0) {
    return -1;
  }
  return 0;
}

/** 由首项系数与次数推断 x → ±∞ 时的符号 */
function signAtInfinity(polynomial: Polynomial, positiveDirection: boolean): number {
  const lead = polynomial.leading();
  if (lead === null) {
    return 0;
  }
  const leadSign: number = lead.isNegative() ? -1 : 1;
  if (positiveDirection) {
    return leadSign;
  }
  return polynomial.degree() % 2 === 0 ? leadSign : -leadSign;
}

/** |系数| 的加权和，用来给“接近零”一个相对尺度 */
function magnitudeBound(polynomial: Polynomial, x: number): number {
  const scale: number = Math.max(1, Math.abs(x));
  let power: number = 1;
  let bound: number = 0;
  for (let i = 0; i < polynomial.coefficients.length; i++) {
    bound += Math.abs(polynomial.coefficients[i].toNumber()) * power;
    power *= scale;
  }
  return bound;
}

function isNearZero(polynomial: Polynomial, x: number): boolean {
  const value: number = polynomial.evaluateNumber(x);
  if (value === 0) {
    return true;
  }
  if (!isFinite(value)) {
    return false;
  }
  return Math.abs(value) <= ZERO_RELATIVE_TOLERANCE * Math.max(1, magnitudeBound(polynomial, x));
}

/** 单根区间：[low, high] 且 low 侧符号为 lowSign */
class RootBracket {
  low: number;
  high: number;
  lowSign: number;

  constructor(low: number, high: number, lowSign: number) {
    this.low = low;
    this.high = high;
    this.lowSign = lowSign;
  }
}

/** 导数没有实根时整条实轴是一个区间：从 0 向两侧扩张找变号点 */
function findBracketAcrossInfinity(polynomial: Polynomial): RootBracket | null {
  const zeroValue: number = polynomial.evaluateNumber(0);
  if (zeroValue === 0) {
    return null;
  }
  const zeroSign: number = signOf(zeroValue);
  let distance: number = 1;
  for (let i = 0; i < MAX_BRACKET_STEPS; i++) {
    const rightValue: number = polynomial.evaluateNumber(distance);
    if (isFinite(rightValue) && signOf(rightValue) === -zeroSign) {
      return new RootBracket(0, distance, zeroSign);
    }
    const leftValue: number = polynomial.evaluateNumber(-distance);
    if (isFinite(leftValue) && signOf(leftValue) === -zeroSign) {
      return new RootBracket(-distance, 0, signOf(leftValue));
    }
    distance *= 2;
    if (!isFinite(distance)) {
      return null;
    }
  }
  return null;
}

/** 端点异号的区间内二分求根 */
function bisect(polynomial: Polynomial, low: number, high: number, lowSign: number): number {
  let left: number = low;
  let right: number = high;
  let leftSign: number = lowSign;
  for (let i = 0; i < MAX_BISECTION_STEPS; i++) {
    const mid: number = (left + right) / 2;
    if (mid === left || mid === right) {
      break;
    }
    const midValue: number = polynomial.evaluateNumber(mid);
    const midSign: number = signOf(midValue);
    if (midSign === 0) {
      return mid;
    }
    if (midSign === leftSign) {
      left = mid;
      leftSign = midSign;
    } else {
      right = mid;
    }
  }
  return (left + right) / 2;
}

/** 在 (-∞, right] 上找到一个与无穷远同号的点，用于构造二分区间 */
function findLeftBracket(polynomial: Polynomial, right: number, infinitySign: number): number | null {
  let distance: number = 1;
  for (let i = 0; i < MAX_BRACKET_STEPS; i++) {
    const candidate: number = right - distance;
    if (!isFinite(candidate)) {
      return null;
    }
    const value: number = polynomial.evaluateNumber(candidate);
    if (!isFinite(value)) {
      return null;
    }
    if (signOf(value) === infinitySign) {
      return candidate;
    }
    distance *= 2;
  }
  return null;
}

/** 在 [left, +∞) 上找到一个与无穷远同号的点 */
function findRightBracket(polynomial: Polynomial, left: number, infinitySign: number): number | null {
  let distance: number = 1;
  for (let i = 0; i < MAX_BRACKET_STEPS; i++) {
    const candidate: number = left + distance;
    if (!isFinite(candidate)) {
      return null;
    }
    const value: number = polynomial.evaluateNumber(candidate);
    if (!isFinite(value)) {
      return null;
    }
    if (signOf(value) === infinitySign) {
      return candidate;
    }
    distance *= 2;
  }
  return null;
}

function pushRoot(roots: number[], value: number): void {
  for (let i = 0; i < roots.length; i++) {
    const tolerance: number = ROOT_MERGE_TOLERANCE * Math.max(1, Math.abs(value));
    if (Math.abs(roots[i] - value) <= tolerance) {
      return;
    }
  }
  roots.push(value);
}

function quadraticRoots(polynomial: Polynomial): RealRootResult {
  const a = polynomial.coefficient(2);
  const b = polynomial.coefficient(1);
  const c = polynomial.coefficient(0);
  const discriminant = b.multiply(b).subtract(new Rational(4n).multiply(a).multiply(c));
  if (discriminant.isNegative()) {
    return new RealRootResult([], true);
  }
  const denominator: number = 2 * a.toNumber();
  if (!isFinite(denominator) || denominator === 0) {
    return new RealRootResult([], false);
  }
  if (discriminant.isZero()) {
    return new RealRootResult([-b.toNumber() / denominator], true);
  }
  const root: number = Math.sqrt(discriminant.toNumber());
  if (!isFinite(root)) {
    return new RealRootResult([], false);
  }
  const first: number = (-b.toNumber() + root) / denominator;
  const second: number = (-b.toNumber() - root) / denominator;
  const roots: number[] = [];
  pushRoot(roots, first);
  pushRoot(roots, second);
  roots.sort((left: number, right: number) => left - right);
  return new RealRootResult(roots, true);
}

function findRootsRecursive(polynomial: Polynomial, depth: number): RealRootResult {
  const degree: number = polynomial.degree();
  if (degree <= 0) {
    return new RealRootResult([], true);
  }
  if (degree > MAX_ROOT_DEGREE || depth > MAX_ROOT_DEGREE) {
    return new RealRootResult([], false);
  }
  if (degree === 1) {
    const lead = polynomial.coefficient(1);
    const constant = polynomial.coefficient(0);
    const root: number = constant.negate().divide(lead).toNumber();
    return isFinite(root) ? new RealRootResult([root], true) : new RealRootResult([], false);
  }
  if (degree === 2) {
    return quadraticRoots(polynomial);
  }

  const critical: RealRootResult = findRootsRecursive(polynomial.derivative(), depth + 1);
  if (!critical.complete) {
    return new RealRootResult([], false);
  }
  const criticalPoints: number[] = critical.roots.slice();
  criticalPoints.sort((left: number, right: number) => left - right);

  const roots: number[] = [];
  const boundaries: number[] = [Number.NEGATIVE_INFINITY];
  for (let i = 0; i < criticalPoints.length; i++) {
    boundaries.push(criticalPoints[i]);
  }
  boundaries.push(Number.POSITIVE_INFINITY);

  for (let i = 0; i + 1 < boundaries.length; i++) {
    const left: number = boundaries[i];
    const right: number = boundaries[i + 1];
    const leftFinite: boolean = isFinite(left);
    const rightFinite: boolean = isFinite(right);

    if (leftFinite && isNearZero(polynomial, left)) {
      pushRoot(roots, left);
    }
    if (rightFinite && isNearZero(polynomial, right)) {
      pushRoot(roots, right);
    }
    if (leftFinite && isNearZero(polynomial, left)) {
      continue;
    }
    if (rightFinite && isNearZero(polynomial, right)) {
      continue;
    }

    let leftSign: number;
    let rightSign: number;
    if (leftFinite) {
      leftSign = signOf(polynomial.evaluateNumber(left));
    } else {
      leftSign = signAtInfinity(polynomial, false);
    }
    if (rightFinite) {
      rightSign = signOf(polynomial.evaluateNumber(right));
    } else {
      rightSign = signAtInfinity(polynomial, true);
    }
    if (leftSign === 0 || rightSign === 0) {
      continue;
    }
    if (!leftFinite && !rightFinite) {
      if (isNearZero(polynomial, 0)) {
        pushRoot(roots, 0);
        continue;
      }
      const bracket: RootBracket | null = findBracketAcrossInfinity(polynomial);
      if (bracket === null) {
        return new RealRootResult([], false);
      }
      pushRoot(roots, bisect(polynomial, bracket.low, bracket.high, bracket.lowSign));
      continue;
    }
    if (leftSign * rightSign > 0) {
      continue;
    }

    let bracketLow: number;
    let bracketHigh: number;
    let bracketLowSign: number;
    if (!leftFinite) {
      const bracket: number | null = findLeftBracket(polynomial, right, leftSign);
      if (bracket === null) {
        return new RealRootResult([], false);
      }
      bracketLow = bracket;
      bracketHigh = right;
      bracketLowSign = leftSign;
    } else if (!rightFinite) {
      const bracket: number | null = findRightBracket(polynomial, left, rightSign);
      if (bracket === null) {
        return new RealRootResult([], false);
      }
      bracketLow = left;
      bracketHigh = bracket;
      bracketLowSign = leftSign;
    } else {
      bracketLow = left;
      bracketHigh = right;
      bracketLowSign = leftSign;
    }
    pushRoot(roots, bisect(polynomial, bracketLow, bracketHigh, bracketLowSign));
  }

  roots.sort((left: number, right: number) => left - right);
  return new RealRootResult(roots, true);
}

/** 求多项式的全部实根；complete=false 时 roots 不可作为完整结论 */
export function findRealRoots(polynomial: Polynomial): RealRootResult {
  if (polynomial.isZero()) {
    // 零多项式的根是全体实数，无法用有限列表表达
    return new RealRootResult([], false);
  }
  if (!areCoefficientsFinite(polynomial)) {
    return new RealRootResult([], false);
  }
  return findRootsRecursive(polynomial, 0);
}

function areCoefficientsFinite(polynomial: Polynomial): boolean {
  for (let i = 0; i < polynomial.coefficients.length; i++) {
    if (!isFinite(polynomial.coefficients[i].toNumber())) {
      return false;
    }
  }
  return true;
}
