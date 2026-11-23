/**
 * 通用极限引擎（M2-1 第一条切片）。
 *
 * 目标不是做完整的级数展开，而是为函数分析提供可证明的极限结论：
 *   - 多项式/有理函数：按次数与首项系数精确判定；
 *   - 常见初等函数与复合：exp/ln/log/sqrt/abs、三角/反三角、双曲；
 *   - 常见乘积/商：指数衰减乘多项式/有界量、对数除多项式、多项式除指数增长等；
 *   - 规则未覆盖时返回 `unknown`，绝不把数值采样当作结论。
 *
 * 所有 `LimitValue` 都带 `positiveApproach`：当极限为 0 时，记录从正侧还是
 * 负侧趋近，供 `ln(0+)`、`1/x` 等外层规则继续推导。
 */

import {
  ExprNode,
  NumberNode,
  VariableNode,
  ConstantNode,
  UnaryNode,
  BinaryNode,
  FunctionNode,
} from './Ast';
import { Rational } from './Rational';
import { RationalFunction } from './RationalFunction';
import { CasEvaluator } from './Evaluator';

export const LIMIT_FINITE: string = 'finite';
export const LIMIT_POSITIVE_INFINITY: string = '+inf';
export const LIMIT_NEGATIVE_INFINITY: string = '-inf';
export const LIMIT_UNKNOWN: string = 'unknown';

export class LimitValue {
  readonly kind: string;
  readonly value: number;
  /** 极限为 0 时：true 表示从正侧趋近，false 表示从负侧趋近 */
  readonly positiveApproach: boolean;

  constructor(kind: string, value: number, positiveApproach: boolean = false) {
    this.kind = kind;
    this.value = value;
    this.positiveApproach = positiveApproach;
  }

  static finite(value: number, positiveApproach: boolean = true): LimitValue {
    return new LimitValue(LIMIT_FINITE, value, positiveApproach);
  }

  static positiveInfinity(): LimitValue {
    return new LimitValue(LIMIT_POSITIVE_INFINITY, Number.POSITIVE_INFINITY, true);
  }

  static negativeInfinity(): LimitValue {
    return new LimitValue(LIMIT_NEGATIVE_INFINITY, Number.NEGATIVE_INFINITY, false);
  }

  static unknown(): LimitValue {
    return new LimitValue(LIMIT_UNKNOWN, NaN, false);
  }

  isFinite(): boolean {
    return this.kind === LIMIT_FINITE;
  }

  isInfinite(): boolean {
    return this.kind === LIMIT_POSITIVE_INFINITY || this.kind === LIMIT_NEGATIVE_INFINITY;
  }

  isZero(): boolean {
    return this.isFinite() && this.value === 0;
  }
}

function signOfNumber(value: number): number {
  if (value > 0) {
    return 1;
  }
  if (value < 0) {
    return -1;
  }
  return 0;
}

function signOfRational(value: Rational): number {
  if (value.isZero()) {
    return 0;
  }
  return value.isNegative() ? -1 : 1;
}

function negate(value: LimitValue): LimitValue {
  if (value.kind === LIMIT_POSITIVE_INFINITY) {
    return LimitValue.negativeInfinity();
  }
  if (value.kind === LIMIT_NEGATIVE_INFINITY) {
    return LimitValue.positiveInfinity();
  }
  if (value.isFinite()) {
    return LimitValue.finite(-value.value, value.positiveApproach);
  }
  return LimitValue.unknown();
}

function addValues(left: LimitValue, right: LimitValue): LimitValue {
  if (!left.isFinite() || !right.isFinite()) {
    if (left.kind === LIMIT_UNKNOWN || right.kind === LIMIT_UNKNOWN) {
      return LimitValue.unknown();
    }
    if (left.kind === LIMIT_POSITIVE_INFINITY || left.kind === LIMIT_NEGATIVE_INFINITY) {
      if (right.isFinite()) {
        return left;
      }
      return left.kind === right.kind ? left : LimitValue.unknown();
    }
    if (right.isInfinite()) {
      return right;
    }
    return LimitValue.unknown();
  }
  return LimitValue.finite(left.value + right.value);
}

function scaleInfinite(value: LimitValue, factor: number): LimitValue {
  if (factor === 0) {
    return LimitValue.unknown();
  }
  const sign: number = (value.kind === LIMIT_POSITIVE_INFINITY ? 1 : -1) * signOfNumber(factor);
  return sign > 0 ? LimitValue.positiveInfinity() : LimitValue.negativeInfinity();
}

function infinityWithSign(sign: number): LimitValue {
  if (sign > 0) {
    return LimitValue.positiveInfinity();
  }
  if (sign < 0) {
    return LimitValue.negativeInfinity();
  }
  return LimitValue.unknown();
}

function tryRational(node: ExprNode): RationalFunction | null {
  try {
    return RationalFunction.fromExpr(node);
  } catch (error) {
    return null;
  }
}

function rationalInfinity(fn: RationalFunction, towardPositive: boolean): LimitValue {
  const numeratorDegree: number = fn.numerator.degree();
  const denominatorDegree: number = fn.denominator.degree();
  const numeratorLead = fn.numerator.leading();
  const denominatorLead = fn.denominator.leading();
  if (numeratorLead === null || denominatorLead === null) {
    return LimitValue.unknown();
  }
  if (numeratorDegree < denominatorDegree) {
    const degreeGap: number = denominatorDegree - numeratorDegree;
    let sign: number = signOfRational(numeratorLead);
    if (!towardPositive && degreeGap % 2 === 1) {
      sign = -sign;
    }
    return LimitValue.finite(0, sign > 0);
  }
  if (numeratorDegree === denominatorDegree) {
    return LimitValue.finite(numeratorLead.toNumber() / denominatorLead.toNumber());
  }
  const degreeGap: number = numeratorDegree - denominatorDegree;
  let sign: number = signOfRational(numeratorLead.divide(denominatorLead));
  if (!towardPositive && degreeGap % 2 === 1) {
    sign = -sign;
  }
  return infinityWithSign(sign);
}

/** 供导数/值域分析复用的有理函数无穷远极限 */
export function limitOfRationalAtInfinity(fn: RationalFunction, towardPositive: boolean): LimitValue {
  return rationalInfinity(fn, towardPositive);
}

function isPolynomialLike(node: ExprNode): boolean {
  const fn: RationalFunction | null = tryRational(node);
  return fn !== null && fn.denominator.isConstant();
}

function isLogLike(node: ExprNode): boolean {
  return node instanceof FunctionNode && (node.name === 'ln' || node.name === 'log');
}

function isBounded(node: ExprNode): boolean {
  return node instanceof FunctionNode && (node.name === 'sin' || node.name === 'cos');
}

function isGrowingExponential(node: ExprNode, towardPositive: boolean): boolean {
  if (!(node instanceof FunctionNode) || node.name !== 'exp') {
    return false;
  }
  return limitAtInfinity(node.argument, towardPositive).kind === LIMIT_POSITIVE_INFINITY;
}

function isDecayingExponential(node: ExprNode, towardPositive: boolean): boolean {
  if (!(node instanceof FunctionNode) || node.name !== 'exp') {
    return false;
  }
  return limitAtInfinity(node.argument, towardPositive).kind === LIMIT_NEGATIVE_INFINITY;
}

/** 多项式按次数符号；对数在 +∞ 为正；其余返回 0（未知） */
function signAtInfinity(node: ExprNode, towardPositive: boolean): number {
  const fn: RationalFunction | null = tryRational(node);
  if (fn !== null && fn.denominator.isConstant()) {
    const leading = fn.numerator.leading();
    if (leading === null) {
      return 0;
    }
    let sign: number = signOfRational(leading);
    if (!towardPositive && fn.numerator.degree() % 2 === 1) {
      sign = -sign;
    }
    return sign;
  }
  if (isLogLike(node) && towardPositive) {
    return 1;
  }
  if (node instanceof FunctionNode && node.name === 'exp') {
    const inner: LimitValue = limitAtInfinity(node.argument, towardPositive);
    if (inner.kind === LIMIT_POSITIVE_INFINITY) {
      return 1;
    }
  }
  return 0;
}

function multiplyLimits(
  leftNode: ExprNode, rightNode: ExprNode, towardPositive: boolean,
  left: LimitValue, right: LimitValue
): LimitValue {
  if (left.isZero() && isDecayingExponential(leftNode, towardPositive)
    && (isBounded(rightNode) || isPolynomialLike(rightNode) || isLogLike(rightNode))) {
    return LimitValue.finite(0, true);
  }
  if (right.isZero() && isDecayingExponential(rightNode, towardPositive)
    && (isBounded(leftNode) || isPolynomialLike(leftNode) || isLogLike(leftNode))) {
    return LimitValue.finite(0, true);
  }
  if (left.isZero() && right.isInfinite()) {
    if (isDecayingExponential(leftNode, towardPositive) && isPolynomialLike(rightNode)) {
      return LimitValue.finite(0, true);
    }
    return LimitValue.unknown();
  }
  if (right.isZero() && left.isInfinite()) {
    if (isDecayingExponential(rightNode, towardPositive) && isPolynomialLike(leftNode)) {
      return LimitValue.finite(0, true);
    }
    return LimitValue.unknown();
  }
  if (left.isFinite() && right.isFinite()) {
    return LimitValue.finite(left.value * right.value);
  }
  if (left.isInfinite() && right.isFinite()) {
    return scaleInfinite(left, right.value);
  }
  if (right.isInfinite() && left.isFinite()) {
    return scaleInfinite(right, left.value);
  }
  if (left.isInfinite() && right.isInfinite()) {
    const leftSign: number = left.kind === LIMIT_POSITIVE_INFINITY ? 1 : -1;
    const rightSign: number = right.kind === LIMIT_POSITIVE_INFINITY ? 1 : -1;
    return infinityWithSign(leftSign * rightSign);
  }
  return LimitValue.unknown();
}

function divideLimits(
  leftNode: ExprNode, rightNode: ExprNode, towardPositive: boolean,
  left: LimitValue, right: LimitValue
): LimitValue {
  if (isBounded(leftNode) && right.isInfinite()) {
    return LimitValue.finite(0, true);
  }
  if (left.isFinite() && right.isFinite()) {
    if (right.value === 0) {
      return LimitValue.unknown();
    }
    return LimitValue.finite(left.value / right.value);
  }
  if (left.isFinite() && right.isInfinite()) {
    return LimitValue.finite(0, left.value >= 0);
  }
  if (left.isInfinite() && right.isFinite()) {
    if (right.value === 0) {
      return LimitValue.unknown();
    }
    return scaleInfinite(left, 1 / right.value);
  }
  if (left.isInfinite() && right.isInfinite()) {
    if (isBounded(leftNode) && isPolynomialLike(rightNode)) {
      return LimitValue.finite(0, true);
    }
    if (isLogLike(leftNode) && isPolynomialLike(rightNode)) {
      return LimitValue.finite(0, true);
    }
    if (isPolynomialLike(leftNode) && isLogLike(rightNode)) {
      return infinityWithSign(signAtInfinity(leftNode, towardPositive));
    }
    if (isPolynomialLike(leftNode) && isGrowingExponential(rightNode, towardPositive)) {
      return LimitValue.finite(0, true);
    }
    if (isLogLike(leftNode) && isGrowingExponential(rightNode, towardPositive)) {
      return LimitValue.finite(0, true);
    }
    if (isGrowingExponential(leftNode, towardPositive)
      && (isPolynomialLike(rightNode) || isLogLike(rightNode))) {
      return infinityWithSign(signAtInfinity(leftNode, towardPositive));
    }
    return LimitValue.unknown();
  }
  return LimitValue.unknown();
}

function powerLimits(
  left: LimitValue, right: LimitValue
): LimitValue {
  if (left.isFinite() && right.isFinite()) {
    if (left.value === 0 && right.value < 0) {
      return LimitValue.unknown();
    }
    return LimitValue.finite(Math.pow(left.value, right.value));
  }
  if (left.isInfinite() && right.isFinite()) {
    if (right.value === 0) {
      return LimitValue.finite(1);
    }
    const isOddInteger: boolean = Math.abs(right.value - Math.round(right.value)) < 1e-12
      && Math.abs(Math.round(right.value) % 2) === 1;
    if (right.value > 0) {
      if (left.kind === LIMIT_POSITIVE_INFINITY) {
        return LimitValue.positiveInfinity();
      }
      return isOddInteger ? LimitValue.negativeInfinity() : LimitValue.positiveInfinity();
    }
    return LimitValue.finite(0, true);
  }
  if (left.isFinite() && right.isInfinite()) {
    const magnitude: number = Math.abs(left.value);
    if (magnitude < 1) {
      return LimitValue.finite(0, true);
    }
    if (magnitude > 1) {
      if (left.value > 0) {
        return LimitValue.positiveInfinity();
      }
      return LimitValue.unknown();
    }
    return LimitValue.unknown();
  }
  return LimitValue.unknown();
}

function functionInfinity(node: FunctionNode, towardPositive: boolean): LimitValue {
  const argument: LimitValue = limitAtInfinity(node.argument, towardPositive);
  const name: string = node.name;
  if (name === 'exp') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.finite(0, true);
    }
    if (argument.isFinite()) {
      return LimitValue.finite(Math.exp(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'ln' || name === 'log') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    if (argument.isFinite() && argument.value === 0 && argument.positiveApproach) {
      return LimitValue.negativeInfinity();
    }
    if (argument.isFinite() && argument.value > 0) {
      return LimitValue.finite(name === 'ln' ? Math.log(argument.value) : Math.log10(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'sqrt') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    if (argument.isFinite() && argument.value >= 0) {
      return LimitValue.finite(Math.sqrt(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'abs') {
    if (argument.isInfinite()) {
      return LimitValue.positiveInfinity();
    }
    if (argument.isFinite()) {
      return LimitValue.finite(Math.abs(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'sin' || name === 'cos') {
    if (argument.isInfinite()) {
      return LimitValue.unknown();
    }
    if (argument.isFinite()) {
      return LimitValue.finite(name === 'sin' ? Math.sin(argument.value) : Math.cos(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'tan' || name === 'sec' || name === 'csc' || name === 'cot') {
    if (argument.isInfinite()) {
      return LimitValue.unknown();
    }
    if (argument.isFinite()) {
      const cosine: number = Math.cos(argument.value);
      const sine: number = Math.sin(argument.value);
      if (name === 'tan') {
        return Math.abs(cosine) < 1e-12 ? LimitValue.unknown() : LimitValue.finite(Math.tan(argument.value));
      }
      if (name === 'sec') {
        return Math.abs(cosine) < 1e-12 ? LimitValue.unknown() : LimitValue.finite(1 / cosine);
      }
      if (name === 'csc') {
        return Math.abs(sine) < 1e-12 ? LimitValue.unknown() : LimitValue.finite(1 / sine);
      }
      return Math.abs(sine) < 1e-12 ? LimitValue.unknown() : LimitValue.finite(cosine / sine);
    }
    return LimitValue.unknown();
  }
  if (name === 'atan') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.finite(Math.PI / 2);
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.finite(-Math.PI / 2);
    }
    if (argument.isFinite()) {
      return LimitValue.finite(Math.atan(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'asin' || name === 'acos') {
    if (argument.isInfinite()) {
      return LimitValue.unknown();
    }
    if (argument.isFinite() && argument.value >= -1 && argument.value <= 1) {
      return LimitValue.finite(name === 'asin' ? Math.asin(argument.value) : Math.acos(argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'sinh') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.negativeInfinity();
    }
    return argument.isFinite() ? LimitValue.finite(Math.sinh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'cosh') {
    if (argument.isInfinite()) {
      return LimitValue.positiveInfinity();
    }
    return argument.isFinite() ? LimitValue.finite(Math.cosh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'tanh') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.finite(1);
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.finite(-1);
    }
    return argument.isFinite() ? LimitValue.finite(Math.tanh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'sech') {
    return argument.isInfinite() ? LimitValue.finite(0, true)
      : argument.isFinite() ? LimitValue.finite(1 / Math.cosh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'csch') {
    return argument.isInfinite() ? LimitValue.finite(0, true)
      : argument.isFinite() && argument.value !== 0 ? LimitValue.finite(1 / Math.sinh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'coth') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.finite(1);
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.finite(-1);
    }
    return argument.isFinite() && argument.value !== 0
      ? LimitValue.finite(1 / Math.tanh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'asinh') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    if (argument.kind === LIMIT_NEGATIVE_INFINITY) {
      return LimitValue.negativeInfinity();
    }
    return argument.isFinite() ? LimitValue.finite(Math.asinh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'acosh') {
    if (argument.kind === LIMIT_POSITIVE_INFINITY) {
      return LimitValue.positiveInfinity();
    }
    return argument.isFinite() && argument.value >= 1
      ? LimitValue.finite(Math.acosh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'atanh') {
    if (argument.isFinite() && argument.value === 1) {
      return LimitValue.positiveInfinity();
    }
    if (argument.isFinite() && argument.value === -1) {
      return LimitValue.negativeInfinity();
    }
    return argument.isFinite() && Math.abs(argument.value) < 1
      ? LimitValue.finite(Math.atanh(argument.value)) : LimitValue.unknown();
  }
  if (name === 'asech') {
    if (argument.isFinite() && argument.value === 0 && argument.positiveApproach) {
      return LimitValue.positiveInfinity();
    }
    if (argument.isInfinite()) {
      return LimitValue.finite(0, true);
    }
    return argument.isFinite() && argument.value > 0 && argument.value <= 1
      ? LimitValue.finite(Math.acosh(1 / argument.value)) : LimitValue.unknown();
  }
  if (name === 'acsch') {
    if (argument.isInfinite()) {
      return LimitValue.finite(0, true);
    }
    if (argument.isFinite() && argument.value !== 0) {
      return LimitValue.finite(Math.asinh(1 / argument.value));
    }
    return LimitValue.unknown();
  }
  if (name === 'acoth') {
    if (argument.isInfinite()) {
      return LimitValue.finite(0, true);
    }
    if (argument.isFinite() && Math.abs(argument.value) > 1) {
      return LimitValue.finite(Math.atanh(1 / argument.value));
    }
    return LimitValue.unknown();
  }
  return LimitValue.unknown();
}

/**
 * x → +∞ (towardPositive=true) 或 x → −∞ (false) 的极限。
 * 规则未覆盖时返回 `unknown`。
 */
export function limitAtInfinity(node: ExprNode, towardPositive: boolean): LimitValue {
  const rational: RationalFunction | null = tryRational(node);
  if (rational !== null) {
    return rationalInfinity(rational, towardPositive);
  }
  if (node instanceof NumberNode) {
    return LimitValue.finite(node.value.toNumber());
  }
  if (node instanceof ConstantNode) {
    return LimitValue.finite(node.name === 'pi' ? Math.PI : Math.E);
  }
  if (node instanceof VariableNode) {
    return towardPositive ? LimitValue.positiveInfinity() : LimitValue.negativeInfinity();
  }
  if (node instanceof UnaryNode) {
    return negate(limitAtInfinity(node.operand, towardPositive));
  }
  if (node instanceof BinaryNode) {
    const left: LimitValue = limitAtInfinity(node.left, towardPositive);
    const right: LimitValue = limitAtInfinity(node.right, towardPositive);
    if (node.operator === '+') {
      return addValues(left, right);
    }
    if (node.operator === '-') {
      return addValues(left, negate(right));
    }
    if (node.operator === '*') {
      return multiplyLimits(node.left, node.right, towardPositive, left, right);
    }
    if (node.operator === '/') {
      return divideLimits(node.left, node.right, towardPositive, left, right);
    }
    if (node.operator === '^') {
      return powerLimits(left, right);
    }
    return LimitValue.unknown();
  }
  if (node instanceof FunctionNode) {
    return functionInfinity(node, towardPositive);
  }
  return LimitValue.unknown();
}

function isDiscontinuousAt(node: ExprNode, point: number): boolean {
  if (!(node instanceof FunctionNode)) {
    return false;
  }
  const name: string = node.name;
  if (name === 'tan' || name === 'sec') {
    return Math.abs(Math.cos(point)) < 1e-12;
  }
  if (name === 'cot' || name === 'csc') {
    return Math.abs(Math.sin(point)) < 1e-12;
  }
  if (name === 'floor' || name === 'ceil' || name === 'round' || name === 'sign') {
    return Math.abs(point - Math.round(point)) < 1e-12;
  }
  return false;
}

/**
 * x → point（双侧）的极限。只对连续点、或有理函数约分后仍可求值的点返回有限值；
 * 其余情况返回 `unknown`，由调用方决定是否降级。
 */
export function limitAtPoint(node: ExprNode, point: number): LimitValue {
  if (isDiscontinuousAt(node, point)) {
    return LimitValue.unknown();
  }
  const rational: RationalFunction | null = tryRational(node);
  if (rational !== null) {
    const denominator: number = rational.denominator.evaluateNumber(point);
    const numerator: number = rational.numerator.evaluateNumber(point);
    if (denominator !== 0) {
      return LimitValue.finite(numerator / denominator);
    }
    return LimitValue.unknown();
  }
  const evaluator: CasEvaluator = new CasEvaluator();
  const value: number = evaluator.evaluateAt(node, point);
  if (isFinite(value)) {
    return LimitValue.finite(value);
  }
  return LimitValue.unknown();
}
