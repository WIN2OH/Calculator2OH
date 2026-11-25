/**
 * 指数函数族分析：常数底的幂 a^(k·x+c)（含 e^x）与其取负。
 *
 * 曾经的缺口：`exp(x)` 由 ElementaryAnalysis 精确处理，但用户手写的 `e^x`、`2^x`
 * 是幂节点（`^` 的左操作数是常数），落到数值兜底后给出 `(0, ∞)` 的下界
 * 3.7e-44、把 e^(−x) 的极小值当成零点，`-e^x` 的值域也带一个伪端点。
 *
 * 本族只处理可证明的形态：底为常数 b > 0、b ≠ 1，指数为有理斜率的仿射式
 * （k·x + c），可选一层取负。其余（变量底、非常数指数、负底）返回 null。
 */

import {
  ExprNode,
  BinaryNode,
  UnaryNode,
  FunctionNode,
  NumberNode,
  ConstantNode,
} from './Ast';
import { AffineParameter, parseAffine } from './AffineParameter';
import { Interval, IntervalSet } from './IntervalSet';
import { AnalysisTextOverrides, GraphAnalysisData, MonotoneIntervalData,
  PARITY_NEITHER, MONOTONE_INCREASING, MONOTONE_DECREASING, MONOTONE_STATUS_OK } from './Types';

/**
 * 把 AST 里的 e^u 改写成 exp(u)。
 *
 * 分析管道对 `exp(...)` 有一套完整的分支（初等、二次/高次 log-exp、复合值域），
 * 而对幂节点只有本文件的仿射形式；用户在输入框手写的 `e^x`、`e^(x^2)` 因此
 * 会落到数值兜底（e^x 曾给出下界 3.7e-44 与假零点）。归一化后两种写法分析结果
 * 一致，且 `e^(x^2)` 能复用 quadratic-log-exp 的精确单调区间。
 */
export function rewriteEulerPowers(node: ExprNode): ExprNode {
  if (node instanceof UnaryNode) {
    const operand: ExprNode = rewriteEulerPowers(node.operand);
    return operand === node.operand ? node : new UnaryNode(node.operator, operand);
  }
  if (node instanceof BinaryNode) {
    const left: ExprNode = rewriteEulerPowers(node.left);
    const right: ExprNode = rewriteEulerPowers(node.right);
    if (node.operator === '^' && left instanceof ConstantNode && left.name === 'e') {
      return new FunctionNode('exp', right);
    }
    return left === node.left && right === node.right ? node : new BinaryNode(node.operator, left, right);
  }
  if (node instanceof FunctionNode) {
    const argument: ExprNode = rewriteEulerPowers(node.argument);
    return argument === node.argument ? node : new FunctionNode(node.name, argument);
  }
  return node;
}

/** 解析出的指数形态：multiplier · base^(slope·x + offset)，符号并入 negative */
class ExponentialForm {
  readonly base: number;
  readonly slope: number;
  readonly offset: number;
  /** 整体取负（含常数因子为负） */
  readonly negative: boolean;
  /** 常数因子的绝对值（1 表示没有外层缩放） */
  readonly scale: number;

  constructor(base: number, slope: number, offset: number, negative: boolean, scale: number) {
    this.base = base;
    this.slope = slope;
    this.offset = offset;
    this.negative = negative;
    this.scale = scale;
  }
}

/** 常数因子：数字字面量；其它返回 null */
function numericFactorOf(node: ExprNode): number | null {
  if (node instanceof NumberNode) {
    const value: number = node.value.toNumber();
    return isFinite(value) && value !== 0 ? value : null;
  }
  return null;
}

/** 常数底：数字字面量或 e；其它底返回 null */
function baseValueOf(node: ExprNode): number | null {
  if (node instanceof NumberNode) {
    const value: number = node.value.toNumber();
    return isFinite(value) ? value : null;
  }
  if (node instanceof ConstantNode && node.name === 'e') {
    return Math.E;
  }
  return null;
}

/** 识别 base^(仿射指数) 与 -(base^(仿射指数))；不匹配返回 null */
function parseExponential(node: ExprNode): ExponentialForm | null {
  let target: ExprNode = node;
  let negative: boolean = false;
  if (target instanceof UnaryNode && target.operator === '-') {
    negative = true;
    target = target.operand;
  }
  // 一层常数因子：2·e^x、-3·2^x
  let scale: number = 1;
  if (target instanceof BinaryNode && target.operator === '*') {
    const leftFactor: number | null = numericFactorOf(target.left);
    const rightFactor: number | null = numericFactorOf(target.right);
    if (leftFactor !== null) {
      scale = Math.abs(leftFactor);
      negative = negative !== (leftFactor < 0);
      target = target.right;
    } else if (rightFactor !== null) {
      scale = Math.abs(rightFactor);
      negative = negative !== (rightFactor < 0);
      target = target.left;
    }
  }
  let base: number | null = null;
  let exponent: ExprNode | null = null;
  if (target instanceof BinaryNode && target.operator === '^') {
    base = baseValueOf(target.left);
    exponent = target.right;
  } else if (target instanceof FunctionNode && target.name === 'exp' && (negative || scale !== 1)) {
    // 只接管带常数因子/取负的 exp：裸 exp(...) 属于初等/对数复合族，避免规则重叠
    base = Math.E;
    exponent = target.argument;
  }
  if (base === null || exponent === null || base <= 0 || base === 1) {
    return null;
  }
  const parameter: AffineParameter | null = parseAffine(exponent);
  if (parameter === null) {
    return null;
  }
  return new ExponentialForm(base, parameter.slope.toNumber(), parameter.offset.toNumber(), negative, scale);
}

/** a^(k·x+c) 的精确分析；不匹配返回 null */
export function analyzeExponential(node: ExprNode): GraphAnalysisData | null {
  const form: ExponentialForm | null = parseExponential(node);
  if (form === null) {
    return null;
  }
  const increasing: boolean = (form.base > 1) === (form.slope > 0);
  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.domain = IntervalSet.all();
  // 值域 (0, ∞) 不取 0：指数函数永不为 0
  data.range = form.negative
    ? new IntervalSet([new Interval(Number.NEGATIVE_INFINITY, 0, false, false)])
    : new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, false, false)]);
  data.horizontalAsymptotes = [0];
  data.yIntercept = (form.negative ? -form.scale : form.scale) * Math.pow(form.base, form.offset);
  data.parity = PARITY_NEITHER;
  overrides.xIntercepts = [];
  overrides.minima = [];
  overrides.maxima = [];
  overrides.inflections = [];
  overrides.verticalAsymptotes = [];
  data.monotoneStatus = MONOTONE_STATUS_OK;
  const rows: MonotoneIntervalData[] = [];
  const increasingAfterSign: boolean = form.negative ? !increasing : increasing;
  rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
    increasingAfterSign ? MONOTONE_INCREASING : MONOTONE_DECREASING));
  data.monotone = rows;
  return data;
}
