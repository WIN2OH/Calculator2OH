/**
 * 受控代数化简（M1-1 首条切片）。
 *
 * 只做不会改变定义域的改写：
 *   - 精确常量折叠（+ − × ÷、整数幂、常见函数在特殊点的精确值）；
 *   - 中性元素：x+0、x·1、x−0、x^1、−(−x)；
 *   - 多项式子树的规范展开与同类项合并（定义域恒为 ℝ）；
 *   - sin²(g)+cos²(g)=1；ln(exp(g))=g；sqrt(g²)=|g|。
 *
 * 明确不做 x/x→1、0/x→0、x^0→1、exp(ln x)→x 这类会缩小定义域的改写。
 * 对应计划 docs/cas-port-plan.md M1-1。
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
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';

const MAX_POLYNOMIAL_DEGREE: number = 12;
const MAX_FOLD_EXPONENT: number = 1000;

/** 精确整数平方根（向下取整） */
function integerSqrt(value: bigint): bigint {
  if (value < 0n) {
    return -1n;
  }
  if (value < 2n) {
    return value;
  }
  let guess: bigint = value;
  let next: bigint = (guess + 1n) / 2n;
  while (next < guess) {
    guess = next;
    next = (guess + value / guess) / 2n;
  }
  return guess;
}

function perfectSquareRoot(value: Rational): Rational | null {
  if (value.isNegative()) {
    return null;
  }
  const numeratorRoot: bigint = integerSqrt(value.numerator);
  if (numeratorRoot * numeratorRoot !== value.numerator) {
    return null;
  }
  const denominatorRoot: bigint = integerSqrt(value.denominator);
  if (denominatorRoot * denominatorRoot !== value.denominator) {
    return null;
  }
  return new Rational(numeratorRoot, denominatorRoot);
}

function floorRational(value: Rational): Rational {
  let quotient: bigint = value.numerator / value.denominator;
  const remainder: bigint = value.numerator % value.denominator;
  if (remainder < 0n) {
    quotient -= 1n;
  }
  return new Rational(quotient);
}

function ceilRational(value: Rational): Rational {
  let quotient: bigint = value.numerator / value.denominator;
  const remainder: bigint = value.numerator % value.denominator;
  if (remainder > 0n) {
    quotient += 1n;
  }
  return new Rational(quotient);
}

function roundRational(value: Rational): Rational {
  const negative: boolean = value.isNegative();
  const magnitude: Rational = value.abs();
  let quotient: bigint = magnitude.numerator / magnitude.denominator;
  const remainder: bigint = magnitude.numerator % magnitude.denominator;
  if (remainder * 2n >= magnitude.denominator) {
    quotient += 1n;
  }
  return new Rational(negative ? -quotient : quotient);
}

function foldBinary(operator: string, left: Rational, right: Rational): Rational | null {
  try {
    if (operator === '+') {
      return left.add(right);
    }
    if (operator === '-') {
      return left.subtract(right);
    }
    if (operator === '*') {
      return left.multiply(right);
    }
    if (operator === '/') {
      if (right.isZero()) {
        return null;
      }
      return left.divide(right);
    }
    if (operator === '^') {
      if (!right.isInteger()) {
        return null;
      }
      const exponent: number = Number(right.numerator);
      if (!isFinite(exponent) || Math.abs(exponent) > MAX_FOLD_EXPONENT) {
        return null;
      }
      return left.pow(exponent);
    }
  } catch (error) {
    return null;
  }
  return null;
}

function foldFunction(name: string, argument: Rational): Rational | null {
  const zero: Rational = Rational.zero();
  const one: Rational = Rational.one();
  if (name === 'abs') {
    return argument.abs();
  }
  if (name === 'sign') {
    if (argument.isZero()) {
      return zero;
    }
    return new Rational(argument.isNegative() ? -1n : 1n);
  }
  if (name === 'floor') {
    return floorRational(argument);
  }
  if (name === 'ceil') {
    return ceilRational(argument);
  }
  if (name === 'round') {
    return roundRational(argument);
  }
  if (name === 'sqrt') {
    return perfectSquareRoot(argument);
  }
  if ((name === 'ln' || name === 'log') && argument.equals(one)) {
    return zero;
  }
  if (name === 'exp' && argument.isZero()) {
    return one;
  }
  if (argument.isZero()) {
    if (name === 'sin' || name === 'tan' || name === 'asin' || name === 'atan'
      || name === 'sinh' || name === 'tanh' || name === 'asinh' || name === 'atanh') {
      return zero;
    }
    if (name === 'cos' || name === 'cosh' || name === 'sec' || name === 'sech') {
      return one;
    }
  }
  if (name === 'acosh' && argument.equals(one)) {
    return zero;
  }
  if (name === 'acos' && argument.equals(one)) {
    return zero;
  }
  return null;
}

function isZeroNumber(node: ExprNode): boolean {
  return node instanceof NumberNode && node.value.isZero();
}

function isOneNumber(node: ExprNode): boolean {
  return node instanceof NumberNode && node.value.equals(Rational.one());
}

function simplifyUnary(node: UnaryNode): ExprNode {
  const operand: ExprNode = simplify(node.operand);
  if (node.operator === '+') {
    return operand;
  }
  if (operand instanceof NumberNode) {
    return new NumberNode(operand.value.negate());
  }
  if (operand instanceof UnaryNode && operand.operator === '-') {
    return operand.operand;
  }
  return new UnaryNode(node.operator, operand);
}

function simplifyFunction(node: FunctionNode): ExprNode {
  const argument: ExprNode = simplify(node.argument);
  if (argument instanceof NumberNode) {
    const folded: Rational | null = foldFunction(node.name, argument.value);
    if (folded !== null) {
      return new NumberNode(folded);
    }
  }
  if (node.name === 'ln' && argument instanceof FunctionNode && argument.name === 'exp') {
    return argument.argument;
  }
  if (node.name === 'sqrt' && argument instanceof BinaryNode && argument.operator === '^'
    && argument.right instanceof NumberNode && argument.right.value.equals(new Rational(2n))) {
    return simplify(new FunctionNode('abs', argument.left));
  }
  return new FunctionNode(node.name, argument);
}

class TrigSquare {
  name: string;
  argument: ExprNode;
  coefficient: Rational;

  constructor(name: string, argument: ExprNode, coefficient: Rational) {
    this.name = name;
    this.argument = argument;
    this.coefficient = coefficient;
  }
}

function sameExpr(left: ExprNode, right: ExprNode): boolean {
  if (left instanceof NumberNode && right instanceof NumberNode) {
    return left.value.equals(right.value);
  }
  if (left instanceof VariableNode && right instanceof VariableNode) {
    return left.name === right.name;
  }
  if (left instanceof ConstantNode && right instanceof ConstantNode) {
    return left.name === right.name;
  }
  if (left instanceof UnaryNode && right instanceof UnaryNode) {
    return left.operator === right.operator && sameExpr(left.operand, right.operand);
  }
  if (left instanceof BinaryNode && right instanceof BinaryNode) {
    return left.operator === right.operator && sameExpr(left.left, right.left)
      && sameExpr(left.right, right.right);
  }
  if (left instanceof FunctionNode && right instanceof FunctionNode) {
    return left.name === right.name && sameExpr(left.argument, right.argument);
  }
  return false;
}

function matchTrigSquare(node: ExprNode): TrigSquare | null {
  if (node instanceof BinaryNode && node.operator === '^') {
    if (node.left instanceof FunctionNode && (node.left.name === 'sin' || node.left.name === 'cos')
      && node.right instanceof NumberNode && node.right.value.equals(new Rational(2n))) {
      return new TrigSquare(node.left.name, node.left.argument, Rational.one());
    }
    return null;
  }
  if (node instanceof BinaryNode && node.operator === '*') {
    if (node.left instanceof NumberNode) {
      const inner: TrigSquare | null = matchTrigSquare(node.right);
      if (inner !== null) {
        return new TrigSquare(inner.name, inner.argument, node.left.value.multiply(inner.coefficient));
      }
    }
    if (node.right instanceof NumberNode) {
      const inner: TrigSquare | null = matchTrigSquare(node.left);
      if (inner !== null) {
        return new TrigSquare(inner.name, inner.argument, node.right.value.multiply(inner.coefficient));
      }
    }
  }
  return null;
}

/** sin²(g)+cos²(g)=1（系数相同时成立） */
function combineTrigSquares(left: ExprNode, right: ExprNode): ExprNode | null {
  const first: TrigSquare | null = matchTrigSquare(left);
  if (first === null) {
    return null;
  }
  const second: TrigSquare | null = matchTrigSquare(right);
  if (second === null) {
    return null;
  }
  if (first.name === second.name) {
    return null;
  }
  if (!first.coefficient.equals(second.coefficient)) {
    return null;
  }
  if (!sameExpr(first.argument, second.argument)) {
    return null;
  }
  return new NumberNode(first.coefficient);
}

/** 多项式 → AST（降幂求和） */
function polynomialToAst(polynomial: Polynomial): ExprNode {
  let result: ExprNode | null = null;
  for (let degree = polynomial.degree(); degree >= 0; degree--) {
    const coefficient: Rational = polynomial.coefficient(degree);
    if (coefficient.isZero()) {
      continue;
    }
    let term: ExprNode;
    if (degree === 0) {
      term = new NumberNode(coefficient);
    } else {
      let power: ExprNode;
      if (degree === 1) {
        power = new VariableNode('x');
      } else {
        power = new BinaryNode('^', new VariableNode('x'),
          new NumberNode(new Rational(BigInt(degree))));
      }
      if (coefficient.equals(Rational.one())) {
        term = power;
      } else if (coefficient.equals(new Rational(-1n))) {
        term = new UnaryNode('-', power);
      } else {
        term = new BinaryNode('*', new NumberNode(coefficient), power);
      }
    }
    if (result === null) {
      result = term;
    } else {
      result = new BinaryNode('+', result, term);
    }
  }
  return result === null ? new NumberNode(Rational.zero()) : result;
}

/** 结构上是否为多项式（不含除法、负指数、函数、π/e），避免约分改变定义域 */
function isPolynomialExpression(node: ExprNode): boolean {
  if (node instanceof NumberNode) {
    return true;
  }
  if (node instanceof VariableNode) {
    return node.name === 'x';
  }
  if (node instanceof UnaryNode) {
    return isPolynomialExpression(node.operand);
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '+' || node.operator === '-' || node.operator === '*') {
      return isPolynomialExpression(node.left) && isPolynomialExpression(node.right);
    }
    if (node.operator === '^') {
      if (!(node.right instanceof NumberNode)) {
        return false;
      }
      if (!node.right.value.isInteger() || node.right.value.isNegative()) {
        return false;
      }
      return isPolynomialExpression(node.left);
    }
    return false;
  }
  return false;
}

function asPolynomialAst(node: BinaryNode): ExprNode | null {
  if (!isPolynomialExpression(node)) {
    return null;
  }
  try {
    const rational: RationalFunction | null = RationalFunction.fromExpr(node);
    if (rational === null || !rational.denominator.isConstant()) {
      return null;
    }
    if (rational.numerator.degree() > MAX_POLYNOMIAL_DEGREE) {
      return null;
    }
    return polynomialToAst(rational.numerator);
  } catch (error) {
    return null;
  }
}

function simplifyBinary(node: BinaryNode): ExprNode {
  const left: ExprNode = simplify(node.left);
  const right: ExprNode = simplify(node.right);
  if (left instanceof NumberNode && right instanceof NumberNode) {
    const folded: Rational | null = foldBinary(node.operator, left.value, right.value);
    if (folded !== null) {
      return new NumberNode(folded);
    }
  }
  if (node.operator === '+') {
    if (isZeroNumber(right)) {
      return left;
    }
    if (isZeroNumber(left)) {
      return right;
    }
    const trig: ExprNode | null = combineTrigSquares(left, right);
    if (trig !== null) {
      return trig;
    }
  } else if (node.operator === '-') {
    if (isZeroNumber(right)) {
      return left;
    }
    if (isZeroNumber(left)) {
      return simplifyUnary(new UnaryNode('-', right));
    }
  } else if (node.operator === '*') {
    if (isOneNumber(right)) {
      return left;
    }
    if (isOneNumber(left)) {
      return right;
    }
  } else if (node.operator === '/') {
    if (isOneNumber(right)) {
      return left;
    }
  } else if (node.operator === '^') {
    if (isOneNumber(right)) {
      return left;
    }
    if (right instanceof NumberNode && right.value.isZero()) {
      if (left instanceof NumberNode && !left.value.isZero()) {
        return new NumberNode(Rational.one());
      }
      if (left instanceof ConstantNode) {
        return new NumberNode(Rational.one());
      }
    }
  }
  const combined = new BinaryNode(node.operator, left, right);
  const polynomialAst: ExprNode | null = asPolynomialAst(combined);
  return polynomialAst === null ? combined : polynomialAst;
}

/** 化简表达式；保证定义域不变 */
export function simplify(node: ExprNode): ExprNode {
  if (node instanceof NumberNode || node instanceof VariableNode || node instanceof ConstantNode) {
    return node;
  }
  if (node instanceof UnaryNode) {
    return simplifyUnary(node);
  }
  if (node instanceof BinaryNode) {
    return simplifyBinary(node);
  }
  if (node instanceof FunctionNode) {
    return simplifyFunction(node);
  }
  return node;
}
