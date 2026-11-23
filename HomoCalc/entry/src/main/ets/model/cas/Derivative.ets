/**
 * 符号求导（M2-2 基础设施）。
 *
 * 对 CAS AST 做四则、幂、链式、乘积、商与常见初等函数的解析求导；
 * 结果统一经 `simplify` 化简。floor/ceil/round/sign 等分段函数在
 * 不连续点没有统一导数，返回 null，调用方保留数值结果。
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
import { simplify } from './Simplifier';

const LN10_TEXT: string = '2.302585092994046';

function rationalValue(text: string): Rational {
  const value: Rational | null = Rational.fromString(text);
  return value === null ? Rational.zero() : value;
}

function number(value: string): NumberNode {
  return new NumberNode(rationalValue(value));
}

function numberFrom(value: number): NumberNode {
  return new NumberNode(rationalValue(value.toString()));
}

function zero(): ExprNode {
  return number('0');
}

function one(): ExprNode {
  return number('1');
}

function add(left: ExprNode, right: ExprNode): ExprNode {
  return new BinaryNode('+', left, right);
}

function subtract(left: ExprNode, right: ExprNode): ExprNode {
  return new BinaryNode('-', left, right);
}

function multiply(left: ExprNode, right: ExprNode): ExprNode {
  return new BinaryNode('*', left, right);
}

function divide(left: ExprNode, right: ExprNode): ExprNode {
  return new BinaryNode('/', left, right);
}

function power(base: ExprNode, exponent: ExprNode): ExprNode {
  return new BinaryNode('^', base, exponent);
}

function negate(value: ExprNode): ExprNode {
  return new UnaryNode('-', value);
}

function call(name: string, argument: ExprNode): ExprNode {
  return new FunctionNode(name, argument);
}

/** 对函数节点求导；unknown/分段函数返回 null */
function differentiateFunction(node: FunctionNode, inner: ExprNode): ExprNode | null {
  const argument: ExprNode = node.argument;
  switch (node.name) {
    case 'sin':
      return multiply(call('cos', argument), inner);
    case 'cos':
      return negate(multiply(call('sin', argument), inner));
    case 'tan':
      return divide(inner, power(call('cos', argument), number('2')));
    case 'sec':
      return multiply(multiply(call('sec', argument), call('tan', argument)), inner);
    case 'csc':
      return negate(multiply(multiply(call('csc', argument), call('cot', argument)), inner));
    case 'cot':
      return negate(divide(inner, power(call('sin', argument), number('2'))));
    case 'asin':
      return divide(inner, call('sqrt', subtract(one(), power(argument, number('2')))));
    case 'acos':
      return negate(divide(inner, call('sqrt', subtract(one(), power(argument, number('2'))))));
    case 'atan':
      return divide(inner, add(one(), power(argument, number('2'))));
    case 'asec':
      return divide(inner, multiply(call('abs', argument),
        call('sqrt', subtract(power(argument, number('2')), one()))));
    case 'acsc':
      return negate(divide(inner, multiply(call('abs', argument),
        call('sqrt', subtract(power(argument, number('2')), one())))));
    case 'acot':
      return negate(divide(inner, add(one(), power(argument, number('2')))));
    case 'sinh':
      return multiply(call('cosh', argument), inner);
    case 'cosh':
      return multiply(call('sinh', argument), inner);
    case 'tanh':
      return divide(inner, power(call('cosh', argument), number('2')));
    case 'sech':
      return negate(multiply(multiply(call('sech', argument), call('tanh', argument)), inner));
    case 'csch':
      return negate(multiply(multiply(call('csch', argument), call('coth', argument)), inner));
    case 'coth':
      return negate(divide(inner, power(call('sinh', argument), number('2'))));
    case 'asinh':
      return divide(inner, call('sqrt', add(power(argument, number('2')), one())));
    case 'acosh':
      return divide(inner, call('sqrt', subtract(power(argument, number('2')), one())));
    case 'atanh':
      return divide(inner, subtract(one(), power(argument, number('2'))));
    case 'asech':
      return negate(divide(inner, multiply(argument,
        call('sqrt', subtract(one(), power(argument, number('2')))))));
    case 'acsch':
      return negate(divide(inner, multiply(call('abs', argument),
        call('sqrt', add(one(), power(argument, number('2')))))));
    case 'acoth':
      return divide(inner, subtract(one(), power(argument, number('2'))));
    case 'ln':
      return divide(inner, argument);
    case 'log':
      return divide(inner, multiply(argument, number(LN10_TEXT)));
    case 'sqrt':
      return divide(inner, multiply(number('2'), call('sqrt', argument)));
    case 'abs':
      return multiply(call('sign', argument), inner);
    case 'exp':
      return multiply(call('exp', argument), inner);
    default:
      return null;
  }
}

function differentiatePower(node: BinaryNode): ExprNode | null {
  const leftDerivative: ExprNode | null = differentiate(node.left);
  const rightDerivative: ExprNode | null = differentiate(node.right);
  if (leftDerivative === null || rightDerivative === null) {
    return null;
  }
  if (node.right instanceof NumberNode) {
    const exponent: Rational = node.right.value;
    if (exponent.isZero()) {
      return zero();
    }
    if (exponent.compare(Rational.one()) === 0) {
      return leftDerivative;
    }
    const powerPart: ExprNode = power(node.left, number(exponent.subtract(Rational.one()).toString()));
    return multiply(multiply(new NumberNode(exponent), powerPart), leftDerivative);
  }
  if (node.left instanceof NumberNode) {
    const base: number = node.left.value.toNumber();
    if (base <= 0) {
      return null;
    }
    return multiply(multiply(power(node.left, node.right), numberFrom(Math.log(base))), rightDerivative);
  }
  // 一般 u^v：u^v (v' ln u + v u'/u)
  const first: ExprNode = multiply(rightDerivative, call('ln', node.left));
  const second: ExprNode = divide(multiply(node.right, leftDerivative), node.left);
  return multiply(power(node.left, node.right), add(first, second));
}

/**
 * 对 AST 求导。成功返回化简后的导数表达式；不支持的函数或非 x 变量返回 null。
 */
export function differentiate(node: ExprNode): ExprNode | null {
  if (node instanceof NumberNode || node instanceof ConstantNode) {
    return zero();
  }
  if (node instanceof VariableNode) {
    return node.name === 'x' ? one() : null;
  }
  if (node instanceof UnaryNode) {
    const inner: ExprNode | null = differentiate(node.operand);
    if (inner === null) {
      return null;
    }
    return node.operator === '-' ? simplify(negate(inner)) : inner;
  }
  if (node instanceof BinaryNode) {
    const leftDerivative: ExprNode | null = differentiate(node.left);
    const rightDerivative: ExprNode | null = differentiate(node.right);
    if (leftDerivative === null || rightDerivative === null) {
      return null;
    }
    if (node.operator === '+') {
      return simplify(add(leftDerivative, rightDerivative));
    }
    if (node.operator === '-') {
      return simplify(subtract(leftDerivative, rightDerivative));
    }
    if (node.operator === '*') {
      return simplify(add(multiply(leftDerivative, node.right), multiply(node.left, rightDerivative)));
    }
    if (node.operator === '/') {
      const numerator: ExprNode = subtract(multiply(leftDerivative, node.right),
        multiply(node.left, rightDerivative));
      return simplify(divide(numerator, power(node.right, number('2'))));
    }
    if (node.operator === '^') {
      const result: ExprNode | null = differentiatePower(node);
      return result === null ? null : simplify(result);
    }
    return null;
  }
  if (node instanceof FunctionNode) {
    const inner: ExprNode | null = differentiate(node.argument);
    if (inner === null) {
      return null;
    }
    const result: ExprNode | null = differentiateFunction(node, inner);
    return result === null ? null : simplify(result);
  }
  return null;
}
