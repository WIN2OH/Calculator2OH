/**
 * 一般表达式的结构奇偶性。
 *
 * 只依据 AST 结构与已知函数的奇偶性判定，不依赖数值采样：
 *   - x 为奇，数字/常数为偶；
 *   - 和/差同奇偶才保留，否则非奇非偶；
 *   - 积/商按奇偶乘法表组合；
 *   - 整数次幂按指数奇偶；
 *   - sin/atan/sinh 等奇函数保持参数奇偶，cos/abs 等偶函数把奇参数变为偶；
 *   - sqrt/ln/log/exp 仅在参数为偶时判偶。
 * 无法确定时返回 null，由调用方保留原值。
 */

import {
  ExprNode,
  BinaryNode,
  UnaryNode,
  FunctionNode,
  NumberNode,
  VariableNode,
  ConstantNode,
} from './Ast';
import { PARITY_EVEN, PARITY_ODD, PARITY_NEITHER } from './Types';

/** 奇函数：f(−x) = −f(x)（定义域需对称，调用方只用于已知对称场景） */
const ODD_FUNCTIONS: string[] = [
  'sin', 'tan', 'csc', 'cot', 'asin', 'atan', 'acsc', 'sinh', 'tanh', 'csch',
  'coth', 'asinh', 'atanh', 'acsch', 'acoth',
];

/** 偶函数：f(−x) = f(x) */
const EVEN_FUNCTIONS: string[] = [
  'cos', 'sec', 'cosh', 'sech', 'abs',
];

function combineProduct(left: string, right: string): string {
  if (left === PARITY_NEITHER || right === PARITY_NEITHER) {
    return PARITY_NEITHER;
  }
  if (left === PARITY_EVEN && right === PARITY_EVEN) {
    return PARITY_EVEN;
  }
  if (left === PARITY_ODD && right === PARITY_ODD) {
    return PARITY_EVEN;
  }
  return PARITY_ODD;
}

function integerExponent(node: ExprNode): number | null {
  if (!(node instanceof NumberNode) || !node.value.isInteger()) {
    return null;
  }
  const value: number = Number(node.value.numerator);
  if (!isFinite(value) || Math.abs(value) > 1000) {
    return null;
  }
  return value;
}

/** 返回 PARITY_* 或 null（无法确定） */
export function analyzeParity(node: ExprNode): string | null {
  if (node instanceof NumberNode || node instanceof ConstantNode) {
    return PARITY_EVEN;
  }
  if (node instanceof VariableNode) {
    return node.name === 'x' ? PARITY_ODD : null;
  }
  if (node instanceof UnaryNode) {
    return analyzeParity(node.operand);
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '+' || node.operator === '-') {
      const left: string | null = analyzeParity(node.left);
      const right: string | null = analyzeParity(node.right);
      if (left === null || right === null) {
        return null;
      }
      return left === right ? left : PARITY_NEITHER;
    }
    if (node.operator === '*' || node.operator === '/') {
      const left: string | null = analyzeParity(node.left);
      const right: string | null = analyzeParity(node.right);
      if (left === null || right === null) {
        return null;
      }
      return combineProduct(left, right);
    }
    if (node.operator === '^') {
      const base: string | null = analyzeParity(node.left);
      const exponent: number | null = integerExponent(node.right);
      if (base === null || exponent === null) {
        return null;
      }
      if (exponent % 2 === 0) {
        return base === PARITY_NEITHER ? PARITY_NEITHER : PARITY_EVEN;
      }
      return base;
    }
    return null;
  }
  if (node instanceof FunctionNode) {
    const argument: string | null = analyzeParity(node.argument);
    if (argument === null) {
      return null;
    }
    if (ODD_FUNCTIONS.includes(node.name)) {
      return argument;
    }
    if (EVEN_FUNCTIONS.includes(node.name)) {
      return argument === PARITY_NEITHER ? PARITY_NEITHER : PARITY_EVEN;
    }
    if (node.name === 'sqrt' || node.name === 'ln' || node.name === 'log'
      || node.name === 'exp') {
      return argument === PARITY_EVEN ? PARITY_EVEN : PARITY_NEITHER;
    }
    if (node.name === 'acos' || node.name === 'acot' || node.name === 'asec'
      || node.name === 'acosh' || node.name === 'asech') {
      return PARITY_NEITHER;
    }
    return null;
  }
  return null;
}
