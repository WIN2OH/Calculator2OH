/**
 * 仿射参数识别：k·x + c（k ≠ 0，k/c 为有理数）。
 *
 * 支持 x、k*x、x±c、k*x±c、常数倍/除法嵌套（如 2*(x+1)、x/2-1）。
 * 其它形式返回 null。供初等函数与反函数分析扩展参数形式使用。
 */

import {
  ExprNode,
  NumberNode,
  VariableNode,
  UnaryNode,
  BinaryNode,
} from './Ast';
import { Rational } from './Rational';

export class AffineParameter {
  readonly slope: Rational;
  readonly offset: Rational;

  constructor(slope: Rational, offset: Rational) {
    this.slope = slope;
    this.offset = offset;
  }
}

function affine(node: ExprNode): AffineParameter | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? new AffineParameter(Rational.one(), Rational.zero()) : null;
  }
  if (node instanceof NumberNode) {
    return new AffineParameter(Rational.zero(), node.value);
  }
  if (node instanceof UnaryNode) {
    const inner: AffineParameter | null = affine(node.operand);
    if (inner === null) {
      return null;
    }
    if (node.operator === '-') {
      return new AffineParameter(inner.slope.negate(), inner.offset.negate());
    }
    return node.operator === '+' ? inner : null;
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  const left: AffineParameter | null = affine(node.left);
  const right: AffineParameter | null = affine(node.right);
  if (left === null || right === null) {
    return null;
  }
  if (node.operator === '+') {
    return new AffineParameter(left.slope.add(right.slope), left.offset.add(right.offset));
  }
  if (node.operator === '-') {
    return new AffineParameter(left.slope.subtract(right.slope), left.offset.subtract(right.offset));
  }
  if (node.operator === '*') {
    if (left.slope.isZero()) {
      return new AffineParameter(right.slope.multiply(left.offset), right.offset.multiply(left.offset));
    }
    if (right.slope.isZero()) {
      return new AffineParameter(left.slope.multiply(right.offset), left.offset.multiply(right.offset));
    }
    return null;
  }
  if (node.operator === '/') {
    if (!right.slope.isZero() || right.offset.isZero()) {
      return null;
    }
    return new AffineParameter(left.slope.divide(right.offset), left.offset.divide(right.offset));
  }
  return null;
}

/** 识别 k·x + c；k 为 0 或非有理常数时返回 null */
export function parseAffine(node: ExprNode): AffineParameter | null {
  const result: AffineParameter | null = affine(node);
  if (result === null || result.slope.isZero()) {
    return null;
  }
  return result;
}
