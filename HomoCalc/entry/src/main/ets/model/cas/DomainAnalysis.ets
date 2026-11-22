/**
 * 定义域约束分析（M1-3 首条切片）。
 *
 * 在 AST 上收集“必须满足”的约束，再逐条化成区间集合求交：
 *   - 除法/负整数幂 → 分母不为 0；
 *   - sqrt(g) → g ≥ 0，偶次根 → g ≥ 0；
 *   - ln(g)/log(g) → g > 0；
 *   - asin/acos(g) → −1 ≤ g ≤ 1；acosh(g) → g ≥ 1；atanh(g) → |g| < 1；
 *   - csch/coth/acsch(g) → g ≠ 0。
 *
 * 约束中的表达式必须是多项式；三角函数（tan/sec/csc/cot）与 asec/acsc 的
 * 周期或并集型定义域暂不支持，返回 null 由调用方保留数值结果。
 * 对应计划 docs/cas-port-plan.md M1-3。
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
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { RationalFunction } from './RationalFunction';
import { Interval, IntervalSet } from './IntervalSet';

/** 约束类型 */
const CONSTRAINT_EXCLUDE: string = 'exclude';
const CONSTRAINT_NONNEGATIVE: string = 'nonnegative';
const CONSTRAINT_POSITIVE: string = 'positive';

class DomainConstraint {
  kind: string;
  polynomial: Polynomial;

  constructor(kind: string, polynomial: Polynomial) {
    this.kind = kind;
    this.polynomial = polynomial;
  }
}

/** 只接受“多项式”作为约束表达式；分式/函数参数返回 null */
function polynomialOf(node: ExprNode): Polynomial | null {
  const rational: RationalFunction | null = RationalFunction.fromExpr(node);
  if (rational === null || !rational.denominator.isConstant()) {
    return null;
  }
  return rational.numerator;
}

function addNonnegative(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial));
  return true;
}

function addPositive(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial));
  return true;
}

function addExclusion(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  constraints.push(new DomainConstraint(CONSTRAINT_EXCLUDE, polynomial));
  return true;
}

/** 分母不为 0；对 sqrt/ln/abs 等常见形态给出更紧的约束 */
function addNonzero(node: ExprNode, constraints: DomainConstraint[]): boolean {
  if (node instanceof FunctionNode) {
    const name: string = node.name;
    if (name === 'sqrt') {
      return addPositive(node.argument, constraints);
    }
    if (name === 'exp' || name === 'cosh' || name === 'sech') {
      return true;
    }
    if (name === 'ln' || name === 'log') {
      const polynomial: Polynomial | null = polynomialOf(node.argument);
      if (polynomial === null) {
        return false;
      }
      constraints.push(new DomainConstraint(CONSTRAINT_EXCLUDE, polynomial.subtract(Polynomial.one())));
      return true;
    }
    if (name === 'abs') {
      return addExclusion(node.argument, constraints);
    }
    return false;
  }
  return addExclusion(node, constraints);
}

function collect(node: ExprNode, constraints: DomainConstraint[]): boolean {
  if (node instanceof NumberNode || node instanceof ConstantNode) {
    return true;
  }
  if (node instanceof VariableNode) {
    return node.name === 'x';
  }
  if (node instanceof UnaryNode) {
    return collect(node.operand, constraints);
  }
  if (node instanceof BinaryNode) {
    return collectBinary(node, constraints);
  }
  if (node instanceof FunctionNode) {
    return collectFunction(node, constraints);
  }
  return false;
}

function collectBinary(node: BinaryNode, constraints: DomainConstraint[]): boolean {
  if (node.operator === '+' || node.operator === '-' || node.operator === '*') {
    return collect(node.left, constraints) && collect(node.right, constraints);
  }
  if (node.operator === '/') {
    if (!collect(node.left, constraints) || !collect(node.right, constraints)) {
      return false;
    }
    return addNonzero(node.right, constraints);
  }
  if (node.operator === '^') {
    if (!collect(node.left, constraints)) {
      return false;
    }
    if (!(node.right instanceof NumberNode)) {
      return false;
    }
    const exponent: Rational = node.right.value;
    if (exponent.isInteger()) {
      const value: number = Number(exponent.numerator);
      if (!isFinite(value)) {
        return false;
      }
      if (value >= 0) {
        return true;
      }
      return addExclusion(node.left, constraints);
    }
    const denominator: bigint = exponent.denominator;
    const evenRoot: boolean = denominator % 2n === 0n;
    if (!evenRoot) {
      return exponent.isNegative() ? addExclusion(node.left, constraints) : true;
    }
    return exponent.isNegative()
      ? addPositive(node.left, constraints)
      : addNonnegative(node.left, constraints);
  }
  return false;
}

function collectFunction(node: FunctionNode, constraints: DomainConstraint[]): boolean {
  if (!collect(node.argument, constraints)) {
    return false;
  }
  const name: string = node.name;
  if (name === 'sqrt') {
    return addNonnegative(node.argument, constraints);
  }
  if (name === 'ln' || name === 'log') {
    return addPositive(node.argument, constraints);
  }
  if (name === 'asin' || name === 'acos') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial.add(Polynomial.one())));
    constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'acosh') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial.subtract(Polynomial.one())));
    return true;
  }
  if (name === 'atanh') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial.add(Polynomial.one())));
    constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'asech') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial));
    constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'csch' || name === 'coth' || name === 'acsch') {
    return addExclusion(node.argument, constraints);
  }
  // 此处列出的函数在实数上处处有定义（参数自身的约束已在上方收集）
  if (name === 'sin' || name === 'cos' || name === 'abs' || name === 'exp'
    || name === 'floor' || name === 'ceil' || name === 'round' || name === 'sign'
    || name === 'sinh' || name === 'cosh' || name === 'tanh' || name === 'sech'
    || name === 'atan' || name === 'asinh' || name === 'acot') {
    return true;
  }
  // tan/sec/csc/cot、asec/acsc 的定义域无法用有限区间并集表达
  return false;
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

function signInSegment(polynomial: Polynomial, low: number, high: number): number {
  let sample: number;
  if (low === Number.NEGATIVE_INFINITY) {
    sample = high - 1;
  } else if (high === Number.POSITIVE_INFINITY) {
    sample = low + 1;
  } else {
    sample = (low + high) / 2;
  }
  return signOf(polynomial.evaluateNumber(sample));
}

function rootsExcludingSet(roots: number[]): IntervalSet {
  let excluded: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < roots.length; i++) {
    excluded = excluded.union(IntervalSet.point(roots[i]));
  }
  return excluded.isEmpty() ? IntervalSet.all() : excluded.complement();
}

/** 多项式 ≥ 0 / > 0 的区间集合 */
function solveInequality(polynomial: Polynomial, strict: boolean): IntervalSet | null {
  if (polynomial.isZero()) {
    return strict ? IntervalSet.empty() : IntervalSet.all();
  }
  const roots: RealRootResult = findRealRoots(polynomial);
  if (!roots.complete) {
    return null;
  }
  if (roots.roots.length === 0) {
    const value: number = polynomial.evaluateNumber(0);
    if (value === 0) {
      return null;
    }
    return value > 0 ? IntervalSet.all() : IntervalSet.empty();
  }
  const points: number[] = roots.roots;
  const intervals: Interval[] = [];
  for (let i = 0; i <= points.length; i++) {
    const low: number = i === 0 ? Number.NEGATIVE_INFINITY : points[i - 1];
    const high: number = i === points.length ? Number.POSITIVE_INFINITY : points[i];
    if (signInSegment(polynomial, low, high) > 0) {
      const lowClosed: boolean = !strict && low !== Number.NEGATIVE_INFINITY;
      const highClosed: boolean = !strict && high !== Number.POSITIVE_INFINITY;
      intervals.push(new Interval(low, high, lowClosed, highClosed));
    }
  }
  let result: IntervalSet = new IntervalSet(intervals);
  if (!strict) {
    // ≥ 0 时根本身满足条件；负区间里的偶重根会形成孤立点
    for (let i = 0; i < points.length; i++) {
      result = result.union(IntervalSet.point(points[i]));
    }
  }
  return result;
}

function constraintSet(constraint: DomainConstraint): IntervalSet | null {
  if (constraint.kind === CONSTRAINT_EXCLUDE) {
    const roots: RealRootResult = findRealRoots(constraint.polynomial);
    if (!roots.complete) {
      return null;
    }
    return rootsExcludingSet(roots.roots);
  }
  return solveInequality(constraint.polynomial, constraint.kind === CONSTRAINT_POSITIVE);
}

/** 返回表达式的定义域；null 表示无法可靠确定（调用方保留数值结果） */
export function analyzeDomain(node: ExprNode): IntervalSet | null {
  const constraints: DomainConstraint[] = [];
  if (!collect(node, constraints)) {
    return null;
  }
  let domain: IntervalSet = IntervalSet.all();
  for (let i = 0; i < constraints.length; i++) {
    const set: IntervalSet | null = constraintSet(constraints[i]);
    if (set === null) {
      return null;
    }
    domain = domain.intersect(set);
  }
  return domain;
}
