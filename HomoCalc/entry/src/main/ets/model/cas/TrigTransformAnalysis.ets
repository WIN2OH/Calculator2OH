/**
 * 三角函数的线性外层变换 A·f(x) + c 分析。
 *
 * 数值兜底在 ±100 内取 2000 点，`2*sin(x)` 的值域会写成 [-1.9999929, 1.9999929]，
 * 极值/单调区间也是 8 个采样点；`sin(x)+1` 的零点更会被漏掉（相切不变号）。
 * 这里对内层已可精确分析的三角函数做仿射变换：
 *   - x 方向的族（零点位置、渐近线、周期、单调区间）原样继承；
 *   - y 值统一按 (sign·|A|)·y + c 映射（取负时极小/极大互换、单调方向翻转）；
 *   - 值域按区间映射重新计算，让页面直接排版（不再用旧文本）。
 * 仅当外层系数与常数可精确表示、且零点仍能用周期族表达时才接管。
 */

import {
  ExprNode,
  BinaryNode,
  UnaryNode,
  FunctionNode,
  NumberNode,
} from './Ast';
import { Rational } from './Rational';
import { Interval, IntervalSet } from './IntervalSet';
import { analyzeSimpleTrig, formatTrigValue } from './TrigAnalysis';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  PARITY_EVEN,
  PARITY_NEITHER,
  PARITY_ODD,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

/** 外层系数的数值上限：超过后不再做符号推演 */
const MAX_FACTOR: number = 1e6;
/** 递归深度上限（防御深层括号） */
const MAX_DEPTH: number = 12;

/** 三角函数名 */
const TRIG_NAMES: string[] = ['sin', 'cos', 'tan', 'sec', 'csc', 'cot'];

/** 形如 A·f(x) + c 的中间表示；core 为 null 表示纯常数项 */
class ScaledTerm {
  readonly core: FunctionNode | null;
  readonly scale: Rational;
  readonly offset: Rational;

  constructor(core: FunctionNode | null, scale: Rational, offset: Rational) {
    this.core = core;
    this.scale = scale;
    this.offset = offset;
  }

  static constant(value: Rational): ScaledTerm {
    return new ScaledTerm(null, Rational.zero(), value);
  }

  hasCore(): boolean {
    return this.core !== null;
  }
}

/** 字面量常数（NumberNode）；其它返回 null */
function numericConstant(node: ExprNode): Rational | null {
  if (node instanceof NumberNode) {
    return node.value;
  }
  return null;
}

/** 三角函数节点；其它返回 null */
function trigNode(node: ExprNode): FunctionNode | null {
  if (node instanceof FunctionNode && TRIG_NAMES.includes(node.name)) {
    return node;
  }
  return null;
}

/** 线性组合叠加：两侧不能同时含三角项（f+f 不做） */
function combine(left: ScaledTerm, right: ScaledTerm, subtract: boolean): ScaledTerm | null {
  const rightScale: Rational = subtract ? right.scale.negate() : right.scale;
  const rightOffset: Rational = subtract ? right.offset.negate() : right.offset;
  if (left.hasCore() && right.hasCore()) {
    return null;
  }
  if (right.hasCore()) {
    if (!left.scale.isZero()) {
      return null;
    }
    return new ScaledTerm(right.core, rightScale, left.offset.add(rightOffset));
  }
  if (!left.hasCore()) {
    return new ScaledTerm(null, Rational.zero(), left.offset.add(rightOffset));
  }
  return new ScaledTerm(left.core, left.scale, left.offset.add(rightOffset));
}

/** 解析 A·f(x) + c；不匹配返回 null */
function parseTerm(node: ExprNode, depth: number): ScaledTerm | null {
  if (depth > MAX_DEPTH) {
    return null;
  }
  const constant: Rational | null = numericConstant(node);
  if (constant !== null) {
    return ScaledTerm.constant(constant);
  }
  const trig: FunctionNode | null = trigNode(node);
  if (trig !== null) {
    return new ScaledTerm(trig, Rational.one(), Rational.zero());
  }
  if (node instanceof UnaryNode) {
    const inner: ScaledTerm | null = parseTerm(node.operand, depth + 1);
    if (inner === null) {
      return null;
    }
    if (node.operator === '-') {
      return new ScaledTerm(inner.core, inner.scale.negate(), inner.offset.negate());
    }
    return node.operator === '+' ? inner : null;
  }
  if (!(node instanceof BinaryNode)) {
    return null;
  }
  if (node.operator === '+' || node.operator === '-') {
    const left: ScaledTerm | null = parseTerm(node.left, depth + 1);
    const right: ScaledTerm | null = parseTerm(node.right, depth + 1);
    if (left === null || right === null) {
      return null;
    }
    return combine(left, right, node.operator === '-');
  }
  if (node.operator === '*') {
    const leftFactor: Rational | null = numericConstant(node.left);
    const rightFactor: Rational | null = numericConstant(node.right);
    if (leftFactor !== null) {
      const inner: ScaledTerm | null = parseTerm(node.right, depth + 1);
      if (inner === null) {
        return null;
      }
      if (leftFactor.isZero()) {
        return ScaledTerm.constant(Rational.zero());
      }
      return new ScaledTerm(inner.core, inner.scale.multiply(leftFactor),
        inner.offset.multiply(leftFactor));
    }
    if (rightFactor !== null) {
      const inner: ScaledTerm | null = parseTerm(node.left, depth + 1);
      if (inner === null) {
        return null;
      }
      if (rightFactor.isZero()) {
        return ScaledTerm.constant(Rational.zero());
      }
      return new ScaledTerm(inner.core, inner.scale.multiply(rightFactor),
        inner.offset.multiply(rightFactor));
    }
    return null;
  }
  if (node.operator === '/') {
    const divisor: Rational | null = numericConstant(node.right);
    if (divisor === null || divisor.isZero()) {
      return null;
    }
    const inner: ScaledTerm | null = parseTerm(node.left, depth + 1);
    if (inner === null) {
      return null;
    }
    return new ScaledTerm(inner.core, inner.scale.divide(divisor), inner.offset.divide(divisor));
  }
  return null;
}

/** 数值文本：与三角族文本一致，负号用 U+2212 */
function valueText(value: number): string {
  const text: string = formatTrigValue(value);
  return text.startsWith('-') ? '−' + text.substring(1) : text;
}

/** 解析点文本里的 y 值（"(x, y), n₁ ∈ ℤ"）；失败返回 null */
function pointYValue(text: string): number | null {
  const closeIndex: number = text.lastIndexOf(')');
  if (closeIndex <= 0 || !text.startsWith('(')) {
    return null;
  }
  const inner: string = text.substring(1, closeIndex);
  const separator: number = inner.lastIndexOf(', ');
  if (separator < 0) {
    return null;
  }
  const yText: string = inner.substring(separator + 2).replace('−', '-');
  const value: number = Number(yText);
  return isFinite(value) ? value : null;
}

/** 把一个周期的点族按 (sign·|A|)·y + c 映射，x 文本与 "n₁ ∈ ℤ" 后缀保持不变 */
function remapPoints(points: string[] | null, sign: number, magnitude: number,
  offset: number): string[] | null {
  if (points === null) {
    return null;
  }
  const mapped: string[] = [];
  for (let i = 0; i < points.length; i++) {
    const text: string = points[i];
    const closeIndex: number = text.lastIndexOf(')');
    const start: number = text.indexOf('(');
    if (closeIndex <= start) {
      mapped.push(text);
      continue;
    }
    const inner: string = text.substring(start + 1, closeIndex);
    const separator: number = inner.lastIndexOf(', ');
    if (separator < 0) {
      mapped.push(text);
      continue;
    }
    const yValue: number | null = pointYValue(text);
    if (yValue === null) {
      mapped.push(text);
      continue;
    }
    const xText: string = inner.substring(0, separator);
    const suffix: string = text.substring(closeIndex + 1);
    mapped.push('(' + xText + ', ' + valueText(sign * magnitude * yValue + offset) + ')' + suffix);
  }
  return mapped;
}

/** 区间集合按 (sign·|A|)·y + c 映射（sign 为 ±1） */
function transformRange(set: IntervalSet | null, sign: number, magnitude: number,
  offset: number): IntervalSet | null {
  if (set === null) {
    return null;
  }
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const a: number = sign * magnitude * iv.low + offset;
    const b: number = sign * magnitude * iv.high + offset;
    const low: number = Math.min(a, b);
    const high: number = Math.max(a, b);
    const lowClosed: boolean = sign > 0 ? iv.lowClosed : iv.highClosed;
    const highClosed: boolean = sign > 0 ? iv.highClosed : iv.lowClosed;
    result = result.union(new IntervalSet([new Interval(low, high, lowClosed, highClosed)]));
  }
  return result;
}

/** 单调方向翻转（取负时上升变下降） */
function flipDirection(direction: string): string {
  if (direction === MONOTONE_INCREASING) {
    return MONOTONE_DECREASING;
  }
  if (direction === MONOTONE_DECREASING) {
    return MONOTONE_INCREASING;
  }
  return direction;
}

function copyRows(rows: AnalysisGridRow[] | null, flip: boolean): AnalysisGridRow[] | null {
  if (rows === null) {
    return null;
  }
  const copied: AnalysisGridRow[] = [];
  for (let i = 0; i < rows.length; i++) {
    copied.push(new AnalysisGridRow(rows[i].interval, flip ? flipDirection(rows[i].direction) : rows[i].direction));
  }
  return copied;
}

/**
 * A·f(x) + c 的精确分析；不匹配（无外层线性变换、内含两个三角项、或其他函数）返回 null。
 */
export function analyzeScaledTrig(node: ExprNode): GraphAnalysisData | null {
  const term: ScaledTerm | null = parseTerm(node, 0);
  if (term === null || term.core === null || term.scale.isZero()) {
    return null;
  }
  const base: GraphAnalysisData | null = analyzeSimpleTrig(term.core);
  if (base === null || base.overrides === null) {
    return null;
  }
  const scale: number = term.scale.toNumber();
  const offset: number = term.offset.toNumber();
  if (!isFinite(scale) || !isFinite(offset) || scale === 0) {
    return null;
  }
  if (Math.abs(scale) > MAX_FACTOR || Math.abs(offset) > MAX_FACTOR) {
    return null;
  }
  const sign: number = scale > 0 ? 1 : -1;
  const magnitude: number = Math.abs(scale);
  const baseOverrides: AnalysisTextOverrides = base.overrides;

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.parity = base.parity;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  // x 方向的结构原样继承
  data.domain = base.domain;
  overrides.domain = baseOverrides.domain;
  overrides.periodicity = baseOverrides.periodicity;
  overrides.verticalAsymptotes = baseOverrides.verticalAsymptotes;
  overrides.horizontalAsymptotes = baseOverrides.horizontalAsymptotes;
  overrides.obliqueAsymptotes = baseOverrides.obliqueAsymptotes;

  // 单调区间：取负时方向翻转
  overrides.monotoneRows = copyRows(baseOverrides.monotoneRows, sign < 0);
  const monotone: MonotoneIntervalData[] = [];
  for (let i = 0; i < base.monotone.length; i++) {
    const row: MonotoneIntervalData = base.monotone[i];
    monotone.push(new MonotoneIntervalData(row.low, row.high,
      sign < 0 ? flipDirection(row.direction) : row.direction));
  }
  data.monotone = monotone;

  // 值域与极值：y → (sign·|A|)·y + c；取负时极小/极大互换
  data.range = transformRange(base.range, sign, magnitude, offset);
  overrides.range = '';
  const remappedMinima: string[] | null = remapPoints(baseOverrides.minima, sign, magnitude, offset);
  const remappedMaxima: string[] | null = remapPoints(baseOverrides.maxima, sign, magnitude, offset);
  if (sign < 0) {
    overrides.minima = remappedMaxima;
    overrides.maxima = remappedMinima;
  } else {
    overrides.minima = remappedMinima;
    overrides.maxima = remappedMaxima;
  }
  overrides.inflections = remapPoints(baseOverrides.inflections, sign, magnitude, offset);

  // y 截距
  if (base.yIntercept !== null && isFinite(base.yIntercept)) {
    data.yIntercept = sign * magnitude * base.yIntercept + offset;
    overrides.yIntercepts = ['y = ' + valueText(data.yIntercept)];
  } else {
    data.yIntercept = null;
    overrides.yIntercepts = [];
  }

  // 零点：只在能继续用周期族表达时接管；相切（|c| = |A|）用极值点位置表达
  const hasExtrema: boolean =
    (baseOverrides.minima !== null && baseOverrides.minima.length > 0)
      || (baseOverrides.maxima !== null && baseOverrides.maxima.length > 0);
  const baseName: string = term.core.name;
  // sin/cos 取遍 [-1,1]；sec/csc 取遍 (-∞,-1] ∪ [1, ∞)；tan/cot 为 ℝ
  const bounded: boolean = baseName === 'sin' || baseName === 'cos';
  const reciprocal: boolean = baseName === 'sec' || baseName === 'csc';
  if (offset === 0) {
    overrides.xIntercepts = baseOverrides.xIntercepts;
  } else if (bounded && Math.abs(offset) > magnitude) {
    overrides.xIntercepts = [];
  } else if (reciprocal && Math.abs(offset) < magnitude) {
    overrides.xIntercepts = [];
  } else if (Math.abs(offset) === magnitude && hasExtrema) {
    const target: number = -offset / (sign * magnitude);
    const source: string[] | null = target < 0 ? baseOverrides.minima : baseOverrides.maxima;
    const zeros: string[] = [];
    if (source !== null) {
      for (let i = 0; i < source.length; i++) {
        const closeIndex: number = source[i].lastIndexOf(')');
        if (closeIndex <= 0) {
          continue;
        }
        const inner: string = source[i].substring(1, closeIndex);
        const separator: number = inner.lastIndexOf(', ');
        if (separator < 0) {
          continue;
        }
        zeros.push('(' + inner.substring(0, separator) + ', 0)' + source[i].substring(closeIndex + 1));
      }
    }
    overrides.xIntercepts = zeros;
  } else {
    // 零点不在极值上（|c| < |A|）：保留数值采样结果（由调用方填回）
    overrides.xIntercepts = null;
  }

  // 垂直平移会破坏奇偶性（f 本身为偶/奇且 c ≠ 0 时变为非奇非偶）
  if (offset !== 0 && (base.parity === PARITY_EVEN || base.parity === PARITY_ODD)) {
    data.parity = PARITY_NEITHER;
  }

  return data;
}
