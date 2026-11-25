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
 * 复合定义域（analyzeDomainDetailed，allowFamilies 开启）：tan/sec/csc/cot 在
 * 仿射参数（kx 或 kx + φπ）下给出极点周期族文本（如 sin(tan(x)) → 
 * x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ）；周期族与多项式约束混用、非仿射参数或原始弧度
 * 常数相位时不支持，返回 null 由调用方保留数值结果。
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
import { poleDomainFamily } from './TrigAnalysis';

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

/** AST 走查状态：多项式约束 + 至多一个极点周期族 */
class DomainWalkState {
  constraints: DomainConstraint[] = [];
  poleFamily: string = '';
  poleCount: number = 0;
}

/** 定义域分析结果：set 与 familyText 二选一（familyText 非空时 set 为 null） */
export class DomainAnalysisResult {
  set: IntervalSet | null;
  familyText: string;

  constructor(set: IntervalSet | null, familyText: string) {
    this.set = set;
    this.familyText = familyText;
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

/** 常值多项式的数值；非恒定返回 null */
function constantPolynomialValue(polynomial: Polynomial): number | null {
  if (!polynomial.isConstant()) {
    return null;
  }
  return polynomial.evaluateNumber(0);
}

function addNonnegative(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  // 非负常数恒成立（如 sqrt(2)、偶次幂常量）：无约束可记
  const constantValue: number | null = constantPolynomialValue(polynomial);
  if (constantValue !== null && constantValue >= 0) {
    return true;
  }
  constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial));
  return true;
}

function addPositive(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  // 正常数恒成立（如 ln(2)、sqrt(2) 的真数/被开方数）：无约束可记
  const constantValue: number | null = constantPolynomialValue(polynomial);
  if (constantValue !== null && constantValue > 0) {
    return true;
  }
  constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial));
  return true;
}

function addExclusion(node: ExprNode, constraints: DomainConstraint[]): boolean {
  const polynomial: Polynomial | null = polynomialOf(node);
  if (polynomial === null) {
    return false;
  }
  // 非零常数恒不为 0（如 x/2 的分母 2）：无约束可记
  if (polynomial.isConstant() && !polynomial.isZero()) {
    return true;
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

function collect(node: ExprNode, state: DomainWalkState, allowFamilies: boolean): boolean {
  if (node instanceof NumberNode || node instanceof ConstantNode) {
    return true;
  }
  if (node instanceof VariableNode) {
    return node.name === 'x';
  }
  if (node instanceof UnaryNode) {
    return collect(node.operand, state, allowFamilies);
  }
  if (node instanceof BinaryNode) {
    return collectBinary(node, state, allowFamilies);
  }
  if (node instanceof FunctionNode) {
    return collectFunction(node, state, allowFamilies);
  }
  return false;
}

function collectBinary(node: BinaryNode, state: DomainWalkState, allowFamilies: boolean): boolean {
  const constraints: DomainConstraint[] = state.constraints;
  if (node.operator === '+' || node.operator === '-' || node.operator === '*') {
    return collect(node.left, state, allowFamilies) && collect(node.right, state, allowFamilies);
  }
  if (node.operator === '/') {
    if (!collect(node.left, state, allowFamilies) || !collect(node.right, state, allowFamilies)) {
      return false;
    }
    return addNonzero(node.right, constraints);
  }
  if (node.operator === '^') {
    if (!collect(node.left, state, allowFamilies)) {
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

function collectFunction(node: FunctionNode, state: DomainWalkState, allowFamilies: boolean): boolean {
  if (!collect(node.argument, state, allowFamilies)) {
    return false;
  }
  const name: string = node.name;
  // tan/sec/csc/cot：周期型排除点无法用有限区间并集表达，但仿射参数下
  // 可给出极点周期族文本（如 sin(tan(x)) 的 x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ）
  if (name === 'tan' || name === 'sec' || name === 'cot' || name === 'csc') {
    if (!allowFamilies || state.poleCount >= 1) {
      return false;
    }
    const family: string | null = poleDomainFamily(name, node.argument);
    if (family === null) {
      return false;
    }
    state.poleFamily = family;
    state.poleCount += 1;
    return true;
  }
  if (name === 'sqrt') {
    return addNonnegative(node.argument, state.constraints);
  }
  if (name === 'ln' || name === 'log') {
    return addPositive(node.argument, state.constraints);
  }
  if (name === 'asin' || name === 'acos') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    state.constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial.add(Polynomial.one())));
    state.constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'acosh') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    state.constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, polynomial.subtract(Polynomial.one())));
    return true;
  }
  if (name === 'atanh') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    state.constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial.add(Polynomial.one())));
    state.constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'asech') {
    const polynomial: Polynomial | null = polynomialOf(node.argument);
    if (polynomial === null) {
      return false;
    }
    state.constraints.push(new DomainConstraint(CONSTRAINT_POSITIVE, polynomial));
    state.constraints.push(new DomainConstraint(CONSTRAINT_NONNEGATIVE, Polynomial.one().subtract(polynomial)));
    return true;
  }
  if (name === 'csch' || name === 'coth' || name === 'acsch') {
    return addExclusion(node.argument, state.constraints);
  }
  // 此处列出的函数在实数上处处有定义（参数自身的约束已在上方收集）
  if (name === 'sin' || name === 'cos' || name === 'abs' || name === 'exp'
    || name === 'floor' || name === 'ceil' || name === 'round' || name === 'sign'
    || name === 'sinh' || name === 'cosh' || name === 'tanh' || name === 'sech'
    || name === 'atan' || name === 'asinh' || name === 'acot') {
    return true;
  }
  // asec/acsc 的定义域无法用有限区间并集表达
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
  const result: DomainAnalysisResult | null = analyzeDomainDetailed(node, false);
  return result === null ? null : result.set;
}

/**
 * 复合定义域分析：在多项式约束之外，还支持 tan/sec/csc/cot（仿射参数）的
 * 极点周期族。`allowFamilies` 关闭时与旧版行为完全一致（周期型函数返回 null）。
 *
 * 返回 null 表示无法可靠确定；familyText 非空时 set 为 null（周期族只能以
 * 文本呈现，调用方应写入 overrides.domain）。
 */
export function analyzeDomainDetailed(node: ExprNode, allowFamilies: boolean): DomainAnalysisResult | null {
  const state: DomainWalkState = new DomainWalkState();
  if (!collect(node, state, allowFamilies)) {
    return null;
  }
  if (state.poleCount > 0) {
    // 周期族与多项式约束混用（如 sin(tan(x))/x）暂不支持，交回数值结果
    if (state.constraints.length > 0) {
      return null;
    }
    return new DomainAnalysisResult(null, state.poleFamily);
  }
  let domain: IntervalSet = IntervalSet.all();
  for (let i = 0; i < state.constraints.length; i++) {
    const set: IntervalSet | null = constraintSet(state.constraints[i]);
    if (set === null) {
      return null;
    }
    domain = domain.intersect(set);
  }
  return new DomainAnalysisResult(domain, '');
}
