/**
 * 复合函数值域组合分析。
 *
 * 数值回退只给采样值域（如 sin(tan(x)) → y ∈ [−0.999973, 0.999973]）；
 * 这里对可证明的复合结构给出精确值域：range(outer ∘ inner) = outer(inner 的精确值域)：
 *   - 内层精确值域：仿射线性/奇数幂 → ℝ，偶数幂 → [0, ∞)，tan/cot（无界参数）→ ℝ，
 *     sin/cos → [−1, 1]，sec/csc → (−∞, −1] ∪ [1, ∞)，常系数缩放；
 *   - 外层组合：sin/cos 取候选极值（端点 + 内部 π/2 + kπ / kπ 采样）、
 *     tan/cot 逐段单调并在极点处返回 ℝ、abs/exp 按区间映射、ln/log 只取正值段
 *     （ln(sin(x)+√2) → [ln(√2−1), ln(√2+1)]、ln(x²+1) → [0, ∞)）。
 * 无法证明时返回 null，调用方保留数值结果。
 */

import {
  ExprNode,
  BinaryNode,
  UnaryNode,
  FunctionNode,
  NumberNode,
  ConstantNode,
  VariableNode,
} from './Ast';
import { Interval, IntervalSet } from './IntervalSet';

const TWO_PI: number = 2 * Math.PI;
const HALF_PI: number = Math.PI / 2;
/** 极大区间长度上限保护（避免端点值巨大时循环过久） */
const MAX_SCAN: number = 1e9;
const MAX_CONSTANT_DEPTH: number = 32;

/**
 * 纯代数常数子树的数值：数字、π/e、取负/四则/幂，以及
 * sqrt/abs/exp/ln/log/floor/ceil/round/sign。
 * 解析器把 `√2` 保留为 sqrt(2) 节点而不是数字，因此 `sin(x)+√2`
 * 的常数平移必须在这里折叠，复合值域才能拿到精确内层值域。
 */
function constantValueAt(node: ExprNode, depth: number): number | null {
  if (depth > MAX_CONSTANT_DEPTH) {
    return null;
  }
  if (node instanceof NumberNode) {
    const value: number = node.value.toNumber();
    return isFinite(value) ? value : null;
  }
  if (node instanceof ConstantNode) {
    if (node.name === 'pi') {
      return Math.PI;
    }
    if (node.name === 'e') {
      return Math.E;
    }
    return null;
  }
  if (node instanceof UnaryNode) {
    const inner: number | null = constantValueAt(node.operand, depth + 1);
    if (inner === null) {
      return null;
    }
    if (node.operator === '+') {
      return inner;
    }
    if (node.operator === '-') {
      return -inner;
    }
    return null;
  }
  if (node instanceof BinaryNode) {
    const left: number | null = constantValueAt(node.left, depth + 1);
    if (left === null) {
      return null;
    }
    const right: number | null = constantValueAt(node.right, depth + 1);
    if (right === null) {
      return null;
    }
    let value: number = 0;
    if (node.operator === '+') {
      value = left + right;
    } else if (node.operator === '-') {
      value = left - right;
    } else if (node.operator === '*') {
      value = left * right;
    } else if (node.operator === '/') {
      if (right === 0) {
        return null;
      }
      value = left / right;
    } else if (node.operator === '^') {
      value = Math.pow(left, right);
    } else {
      return null;
    }
    return isFinite(value) ? value : null;
  }
  if (node instanceof FunctionNode) {
    const argument: number | null = constantValueAt(node.argument, depth + 1);
    if (argument === null) {
      return null;
    }
    let value: number = 0;
    if (node.name === 'sqrt') {
      if (argument < 0) {
        return null;
      }
      value = Math.sqrt(argument);
    } else if (node.name === 'abs') {
      value = Math.abs(argument);
    } else if (node.name === 'exp') {
      value = Math.exp(argument);
    } else if (node.name === 'ln') {
      if (argument <= 0) {
        return null;
      }
      value = Math.log(argument);
    } else if (node.name === 'log') {
      if (argument <= 0) {
        return null;
      }
      value = Math.log10(argument);
    } else if (node.name === 'floor') {
      value = Math.floor(argument);
    } else if (node.name === 'ceil') {
      value = Math.ceil(argument);
    } else if (node.name === 'round') {
      value = Math.round(argument);
    } else if (node.name === 'sign') {
      value = Math.sign(argument);
    } else {
      return null;
    }
    return isFinite(value) ? value : null;
  }
  return null;
}

function constantValueOf(node: ExprNode): number | null {
  return constantValueAt(node, 0);
}

function isUnbounded(interval: Interval): boolean {
  return interval.low === Number.NEGATIVE_INFINITY || interval.high === Number.POSITIVE_INFINITY;
}

/** 区间集合整体乘以常数（c ≠ 0） */
function scaleSet(set: IntervalSet, c: number): IntervalSet {
  let result: IntervalSet = IntervalSet.empty();
  const intervals: Interval[] = set.getIntervals();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const a: number = iv.low * c;
    const b: number = iv.high * c;
    const low: number = Math.min(a, b);
    const high: number = Math.max(a, b);
    const lowClosed: boolean = c > 0 ? iv.lowClosed : iv.highClosed;
    const highClosed: boolean = c > 0 ? iv.highClosed : iv.lowClosed;
    result = result.union(new IntervalSet([new Interval(low, high, lowClosed, highClosed)]));
  }
  return result;
}

/** 区间集合取负 */
function negateSet(set: IntervalSet): IntervalSet {
  return scaleSet(set, -1);
}

/** 区间集合整体平移常数（单调变换，保持精确性） */
function shiftSet(set: IntervalSet, c: number): IntervalSet {
  let result: IntervalSet = IntervalSet.empty();
  const intervals: Interval[] = set.getIntervals();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    result = result.union(new IntervalSet([
      new Interval(iv.low + c, iv.high + c, iv.lowClosed, iv.highClosed),
    ]));
  }
  return result;
}

/**
 * 内层表达式的精确值域；无法证明返回 null。
 * 只覆盖仿射/幂/常系数与基础三角函数，足够复合值域组合使用。
 */
export function innerRangeOf(node: ExprNode): IntervalSet | null {
  if (node instanceof ConstantNode || node instanceof NumberNode) {
    const value: number | null = constantValueOf(node);
    return value === null ? null : IntervalSet.point(value);
  }
  if (node instanceof VariableNode) {
    return node.name === 'x' ? IntervalSet.all() : null;
  }
  if (node instanceof UnaryNode) {
    const inner: IntervalSet | null = innerRangeOf(node.operand);
    if (inner === null) {
      return null;
    }
    return node.operator === '-' ? negateSet(inner) : inner;
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '+' || node.operator === '-') {
      // 只有「非常数 ± 常数」是精确的；两个非常数部分相加不做（f+g 的值域
      // 不是值域之和，会给出过宽的结论）
      const rightShift: number | null = constantValueOf(node.right);
      if (rightShift !== null) {
        const base: IntervalSet | null = innerRangeOf(node.left);
        if (base === null) {
          return null;
        }
        return shiftSet(base, node.operator === '-' ? -rightShift : rightShift);
      }
      const leftShift: number | null = constantValueOf(node.left);
      if (node.operator === '+' && leftShift !== null) {
        const base: IntervalSet | null = innerRangeOf(node.right);
        if (base === null) {
          return null;
        }
        return shiftSet(base, leftShift);
      }
      return null;
    }
    if (node.operator === '*') {
      const leftConstant: number | null = constantValueOf(node.left);
      if (leftConstant !== null) {
        return leftConstant === 0 ? IntervalSet.point(0) : scaleSetOf(node.right, leftConstant);
      }
      const rightConstant: number | null = constantValueOf(node.right);
      if (rightConstant !== null) {
        return rightConstant === 0 ? IntervalSet.point(0) : scaleSetOf(node.left, rightConstant);
      }
      return null;
    }
    if (node.operator === '/') {
      const divisor: number | null = constantValueOf(node.right);
      if (divisor === null || divisor === 0) {
        return null;
      }
      return scaleSetOf(node.left, 1 / divisor);
    }
    if (node.operator === '^') {
      const exponent: number | null = constantValueOf(node.right);
      const base: IntervalSet | null = innerRangeOf(node.left);
      if (exponent === null || base === null || !Number.isInteger(exponent)) {
        return null;
      }
      if (!base.isAll()) {
        // 仅对 ℝ 上的奇/偶次幂给出无界值域，避免不精确
        return null;
      }
      if (Math.abs(exponent) > 1000 || exponent === 0) {
        return null;
      }
      if (exponent % 2 === 0) {
        return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, true, false)]);
      }
      return IntervalSet.all();
    }
    return null;
  }
  if (node instanceof FunctionNode) {
    const name: string = node.name;
    const argument: IntervalSet | null = innerRangeOf(node.argument);
    if (argument === null) {
      return null;
    }
    if (name === 'tan' || name === 'cot') {
      // 参数无界时 tan/cot 取遍全体实数
      return hasUnboundedInterval(argument) ? IntervalSet.all() : null;
    }
    if (name === 'sin' || name === 'cos') {
      return sinCosRangeOf(argument, name === 'sin');
    }
    if (name === 'sec' || name === 'csc') {
      return hasUnboundedInterval(argument)
        ? new IntervalSet([
          new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
          new Interval(1, Number.POSITIVE_INFINITY, true, false),
        ])
        : null;
    }
    if (name === 'exp') {
      return expRangeOf(argument);
    }
    if (name === 'abs') {
      return absRangeOf(argument);
    }
    // ln/log 只在正数上有定义：内层值域直接映射（ln(sin(x)+√2) → 有限区间，
    // ln(x²+1) → [0, ∞)）；整段 ≤ 0 的区间不贡献
    if (name === 'ln' || name === 'log') {
      return logRangeOf(argument, name === 'log' ? Math.LN10 : 1);
    }
    return null;
  }
  return null;
}

/** 内层值域缩放：inner 的值域乘以常数 */
function scaleSetOf(innerNode: ExprNode, c: number): IntervalSet | null {
  const inner: IntervalSet | null = innerRangeOf(innerNode);
  return inner === null ? null : scaleSet(inner, c);
}

function hasUnboundedInterval(set: IntervalSet): boolean {
  const intervals: Interval[] = set.getIntervals();
  for (let i = 0; i < intervals.length; i++) {
    if (isUnbounded(intervals[i])) {
      return true;
    }
  }
  return false;
}

/** sin/cos 在区间集合上的值域：端点 + 内部极值点采样 */
function sinCosRangeOf(set: IntervalSet, sine: boolean): IntervalSet {
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  const extremumBase: number = sine ? HALF_PI : 0;
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    if (isUnbounded(iv) || iv.high - iv.low >= TWO_PI) {
      return IntervalSet.closed(-1, 1);
    }
    if (!isFinite(iv.low) || !isFinite(iv.high)
      || Math.abs(iv.low) > MAX_SCAN || Math.abs(iv.high) > MAX_SCAN) {
      return IntervalSet.closed(-1, 1);
    }
    let lo: number = Number.POSITIVE_INFINITY;
    let hi: number = Number.NEGATIVE_INFINITY;
    const candidates: number[] = [iv.low, iv.high];
    // 极值点：sin 在 π/2 + kπ，cos 在 kπ
    const kMin: number = Math.ceil((iv.low - extremumBase) / Math.PI);
    const kMax: number = Math.floor((iv.high - extremumBase) / Math.PI);
    for (let k = kMin; k <= kMax; k++) {
      const x: number = extremumBase + k * Math.PI;
      if (x > iv.low && x < iv.high) {
        candidates.push(x);
      }
    }
    for (let c = 0; c < candidates.length; c++) {
      const value: number = sine ? Math.sin(candidates[c]) : Math.cos(candidates[c]);
      lo = Math.min(lo, value);
      hi = Math.max(hi, value);
    }
    result = result.union(IntervalSet.closed(lo, hi));
  }
  return result;
}

/** tan/cot 在区间集合上的值域：逐段单调，极点给出 ℝ */
function tanCotRangeOf(set: IntervalSet, tangent: boolean): IntervalSet {
  const intervals: Interval[] = set.getIntervals();
  const poleBase: number = tangent ? HALF_PI : 0;
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    if (isUnbounded(iv)) {
      return IntervalSet.all();
    }
    if (!isFinite(iv.low) || !isFinite(iv.high)
      || Math.abs(iv.low) > MAX_SCAN || Math.abs(iv.high) > MAX_SCAN) {
      return IntervalSet.all();
    }
    if (iv.high - iv.low >= Math.PI) {
      return IntervalSet.all();
    }
    // 区间内部含极点 π/2 + kπ（tan/sec）或 kπ（cot/csc）时取遍 ℝ
    const kMin: number = Math.ceil((iv.low - poleBase) / Math.PI);
    const kMax: number = Math.floor((iv.high - poleBase) / Math.PI);
    for (let k = kMin; k <= kMax; k++) {
      const pole: number = poleBase + k * Math.PI;
      if (pole > iv.low && pole < iv.high) {
        return IntervalSet.all();
      }
    }
    const left: number = tangent ? Math.tan(iv.low) : 1 / Math.tan(iv.low);
    const right: number = tangent ? Math.tan(iv.high) : 1 / Math.tan(iv.high);
    if (!isFinite(left) || !isFinite(right)) {
      return IntervalSet.all();
    }
    result = result.union(IntervalSet.closed(Math.min(left, right), Math.max(left, right)));
  }
  return result;
}

/** abs 在区间集合上的值域 */
function absRangeOf(set: IntervalSet): IntervalSet {
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const low: number = iv.low;
    const high: number = iv.high;
    if (low <= 0 && high >= 0) {
      // 跨 0：取到 0 与更远端点
      const far: number = Math.max(Math.abs(low === Number.NEGATIVE_INFINITY ? 0 : low),
        high === Number.POSITIVE_INFINITY ? 0 : high);
      if (high === Number.POSITIVE_INFINITY || low === Number.NEGATIVE_INFINITY) {
        result = result.union(new IntervalSet([
          new Interval(0, Number.POSITIVE_INFINITY, true, false),
        ]));
        continue;
      }
      result = result.union(IntervalSet.closed(0, far));
      continue;
    }
    if (!isFinite(low) || !isFinite(high)) {
      result = result.union(new IntervalSet([
        new Interval(Math.abs(high === Number.POSITIVE_INFINITY ? low : high), Number.POSITIVE_INFINITY, true, false),
      ]));
      continue;
    }
    const first: number = Math.abs(low);
    const second: number = Math.abs(high);
    result = result.union(IntervalSet.closed(Math.min(first, second), Math.max(first, second)));
  }
  return result;
}

/** exp 在区间集合上的值域 */
function expRangeOf(set: IntervalSet): IntervalSet {  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const lowInfinite: boolean = iv.low === Number.NEGATIVE_INFINITY;
    const highInfinite: boolean = iv.high === Number.POSITIVE_INFINITY;
    if (lowInfinite && highInfinite) {
      result = result.union(new IntervalSet([
        new Interval(0, Number.POSITIVE_INFINITY, false, false),
      ]));
      continue;
    }
    if (lowInfinite) {
      result = result.union(new IntervalSet([
        new Interval(0, Math.exp(iv.high), false, iv.highClosed),
      ]));
      continue;
    }
    if (highInfinite) {
      result = result.union(new IntervalSet([
        new Interval(Math.exp(iv.low), Number.POSITIVE_INFINITY, iv.lowClosed, false),
      ]));
      continue;
    }
    result = result.union(new IntervalSet([
      new Interval(Math.exp(iv.low), Math.exp(iv.high), iv.lowClosed, iv.highClosed),
    ]));
  }
  return result;
}

/**
 * ln/log 在区间集合上的值域：定义域只含正值。
 * 完全落在 (−∞, 0] 的区间无贡献；跨 0 的区间映射成 (−∞, ln high]；
 * 端点开闭随内层保持，0 与 ∞ 永远取不到。
 * divisor：ln 为 1，log（十进）为 ln 10，结果即 ln(x)/divisor。
 */
function logRangeOf(set: IntervalSet, divisor: number): IntervalSet {
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    if (!(iv.high > 0)) {
      continue;
    }
    let low: number;
    let lowClosed: boolean;
    if (iv.low <= 0) {
      low = Number.NEGATIVE_INFINITY;
      lowClosed = false;
    } else {
      low = Math.log(iv.low) / divisor;
      lowClosed = iv.lowClosed;
    }
    let high: number;
    let highClosed: boolean;
    if (iv.high === Number.POSITIVE_INFINITY) {
      high = Number.POSITIVE_INFINITY;
      highClosed = false;
    } else {
      high = Math.log(iv.high) / divisor;
      highClosed = iv.highClosed;
    }
    result = result.union(new IntervalSet([new Interval(low, high, lowClosed, highClosed)]));
  }
  return result;
}

/** 反三角外层的值域结果：set 供数值排版，text 为可精确写出的 π 文本（否则空串） */
export class InverseTrigRange {
  readonly set: IntervalSet;
  readonly text: string;

  constructor(set: IntervalSet, text: string) {
    this.set = set;
    this.text = text;
  }
}

/** π 倍数文本：±π、±π/2、±3π/4 …（区间文本用 ASCII 负号） */
function piFractionText(value: number): string | null {
  if (!isFinite(value)) {
    return null;
  }
  if (Math.abs(value) <= 1e-12) {
    return '0';
  }
  const ratio: number = value / Math.PI;
  for (let denominator = 1; denominator <= 12; denominator++) {
    const numerator: number = Math.round(ratio * denominator);
    if (Math.abs(ratio - numerator / denominator) <= 1e-9) {
      if (numerator === 0) {
        return '0';
      }
      const sign: string = numerator < 0 ? '-' : '';
      const magnitude: number = Math.abs(numerator);
      const head: string = magnitude === 1 ? 'π' : magnitude.toString() + 'π';
      return sign + (denominator === 1 ? head : head + '/' + denominator.toString());
    }
  }
  return null;
}

/** 区间集合 → 精确 π 文本；任一端点不是 π 分数时返回空串 */
function piRangeText(set: IntervalSet): string {
  const intervals: Interval[] = set.getIntervals();
  if (intervals.length === 0) {
    return 'y ∈ ∅';
  }
  const parts: string[] = [];
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    if (!isFinite(iv.low) || !isFinite(iv.high)) {
      return '';
    }
    const lowText: string | null = piFractionText(iv.low);
    const highText: string | null = piFractionText(iv.high);
    if (lowText === null || highText === null) {
      return '';
    }
    if (iv.isPoint()) {
      parts.push('{' + lowText + '}');
      continue;
    }
    parts.push((iv.lowClosed ? '[' : '(') + lowText + ', ' + highText
      + (iv.highClosed ? ']' : ')'));
  }
  return 'y ∈ ' + parts.join(' ∪ ');
}

/** atan 在区间集合上的值域：单调递增，±∞ 映射到 ∓π/2（开） */
function atanRangeOf(set: IntervalSet): IntervalSet {
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const low: number = iv.low === Number.NEGATIVE_INFINITY ? -HALF_PI : Math.atan(iv.low);
    const high: number = iv.high === Number.POSITIVE_INFINITY ? HALF_PI : Math.atan(iv.high);
    const lowClosed: boolean = iv.low !== Number.NEGATIVE_INFINITY && iv.lowClosed;
    const highClosed: boolean = iv.high !== Number.POSITIVE_INFINITY && iv.highClosed;
    result = result.union(new IntervalSet([new Interval(low, high, lowClosed, highClosed)]));
  }
  return result;
}

/** asin 在区间集合上的值域：先与 [-1, 1] 求交，再单调递增映射 */
function asinRangeOf(set: IntervalSet): IntervalSet {
  const restricted: IntervalSet = set.intersect(IntervalSet.closed(-1, 1));
  const intervals: Interval[] = restricted.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const current: Interval = intervals[i];
    result = result.union(new IntervalSet([new Interval(Math.asin(current.low),
      Math.asin(current.high), current.lowClosed, current.highClosed)]));
  }
  return result;
}

/** acos 在区间集合上的值域：先与 [-1, 1] 求交，再单调递减映射（端点互换） */
function acosRangeOf(set: IntervalSet): IntervalSet {
  const restricted: IntervalSet = set.intersect(IntervalSet.closed(-1, 1));
  const intervals: Interval[] = restricted.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const current: Interval = intervals[i];
    result = result.union(new IntervalSet([new Interval(Math.acos(current.high),
      Math.acos(current.low), current.highClosed, current.lowClosed)]));
  }
  return result;
}

/**
 * 反三角外层 atan/asin/acos 的精确值域（含 π 文本）。
 * 内层值域不可证明时返回 null。
 */
export function composeInverseTrigRange(node: ExprNode): InverseTrigRange | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'atan' && name !== 'asin' && name !== 'acos') {
    return null;
  }
  const inner: IntervalSet | null = innerRangeOf(node.argument);
  if (inner === null || inner.isEmpty()) {
    return null;
  }
  let set: IntervalSet;
  if (name === 'atan') {
    set = atanRangeOf(inner);
  } else if (name === 'asin') {
    set = asinRangeOf(inner);
    if (set.isEmpty()) {
      return null;
    }
  } else {
    set = acosRangeOf(inner);
    if (set.isEmpty()) {
      return null;
    }
  }
  return new InverseTrigRange(set, piRangeText(set));
}

/**
 * 复合函数 outer(inner) 的精确值域；无法证明时返回 null。
 * 外层覆盖 sin/cos/tan/cot/abs/exp 与 ln/log（单调映射），
 * 其余外层（含反三角）由专用分析或数值结果处理。
 */
export function composeCompositeRange(node: ExprNode): IntervalSet | null {
  // 外层仿射包装（−f、c·f、f+c）按单调映射逐层作用，便于形如
  // 2·ln(sin(x)+√2)、sin(tan(x))+1 的组合也拿到精确值域。
  if (node instanceof UnaryNode) {
    const inner: IntervalSet | null = composeCompositeRange(node.operand);
    if (inner === null) {
      return null;
    }
    return node.operator === '-' ? negateSet(inner) : inner;
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '+' || node.operator === '-') {
      const rightShift: number | null = constantValueOf(node.right);
      if (rightShift !== null) {
        const base: IntervalSet | null = composeCompositeRange(node.left);
        if (base === null) {
          return null;
        }
        return shiftSet(base, node.operator === '+' ? rightShift : -rightShift);
      }
      if (node.operator === '+') {
        const leftShift: number | null = constantValueOf(node.left);
        if (leftShift !== null) {
          const base: IntervalSet | null = composeCompositeRange(node.right);
          return base === null ? null : shiftSet(base, leftShift);
        }
      }
      return null;
    }
    if (node.operator === '*') {
      const leftConstant: number | null = constantValueOf(node.left);
      if (leftConstant !== null) {
        const base: IntervalSet | null = composeCompositeRange(node.right);
        return base === null ? null : scaleSet(base, leftConstant);
      }
      const rightConstant: number | null = constantValueOf(node.right);
      if (rightConstant !== null) {
        const base: IntervalSet | null = composeCompositeRange(node.left);
        return base === null ? null : scaleSet(base, rightConstant);
      }
      return null;
    }
    if (node.operator === '/') {
      const divisor: number | null = constantValueOf(node.right);
      if (divisor === null || divisor === 0) {
        return null;
      }
      const base: IntervalSet | null = composeCompositeRange(node.left);
      return base === null ? null : scaleSet(base, 1 / divisor);
    }
    return null;
  }
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const inner: IntervalSet | null = innerRangeOf(node.argument);
  if (inner === null || inner.isEmpty()) {
    return null;
  }
  const name: string = node.name;
  if (name === 'sin' || name === 'cos') {
    return sinCosRangeOf(inner, name === 'sin');
  }
  if (name === 'tan' || name === 'cot') {
    return tanCotRangeOf(inner, name === 'tan');
  }
  if (name === 'abs') {
    return absRangeOf(inner);
  }
  if (name === 'exp') {
    return expRangeOf(inner);
  }
  if (name === 'ln' || name === 'log') {
    return logRangeOf(inner, name === 'log' ? Math.LN10 : 1);
  }
  return null;
}

/** 指数函数在区间集合上的值域：b^(区间)，端点按单调性映射 */
function powRangeOf(set: IntervalSet, base: number): IntervalSet {
  const increasing: boolean = base > 1;
  const intervals: Interval[] = set.getIntervals();
  let result: IntervalSet = IntervalSet.empty();
  for (let i = 0; i < intervals.length; i++) {
    const iv: Interval = intervals[i];
    const lowExp: number = increasing ? iv.low : iv.high;
    const highExp: number = increasing ? iv.high : iv.low;
    const lowOpen: boolean = !(increasing ? iv.lowClosed : iv.highClosed);
    const highOpen: boolean = !(increasing ? iv.highClosed : iv.lowClosed);
    const low: number = lowExp === Number.NEGATIVE_INFINITY ? 0 : Math.pow(base, lowExp);
    const high: number = highExp === Number.POSITIVE_INFINITY ? Number.POSITIVE_INFINITY : Math.pow(base, highExp);
    // 指数函数取不到 0 与 ∞ 之外的边界：0 永远开、∞ 永远开
    const lowClosed: boolean = low === 0 ? false : !lowOpen;
    const highClosed: boolean = high === Number.POSITIVE_INFINITY ? false : !highOpen;
    result = result.union(new IntervalSet([new Interval(low, high, lowClosed, highClosed)]));
  }
  return result;
}

/**
 * exp(inner) 与常数底指数 b^inner 的精确值域（b > 0，b ≠ 1）。
 * 指数对任意实数都有定义，故调用方可同时把定义域置为 ℝ。
 */
export function composeExponentialRange(node: ExprNode): IntervalSet | null {
  let argument: ExprNode | null = null;
  let base: number = 0;
  if (node instanceof FunctionNode && node.name === 'exp') {
    argument = node.argument;
    base = Math.E;
  } else if (node instanceof BinaryNode && node.operator === '^') {
    const baseValue: number | null = constantValueOf(node.left);
    if (baseValue === null || baseValue <= 0 || baseValue === 1) {
      return null;
    }
    base = baseValue;
    argument = node.right;
  }
  if (argument === null) {
    return null;
  }
  const inner: IntervalSet | null = innerRangeOf(argument);
  if (inner === null || inner.isEmpty()) {
    return null;
  }
  return powRangeOf(inner, base);
}
