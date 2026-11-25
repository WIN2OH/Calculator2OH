/**
 * 简单三角组合的周期识别（M3-1 首条切片）。
 *
 * 只处理由 sin/cos/tan/sec/csc/cot 的线性参数经加、减、常数倍、
 * sin/cos 的乘积与平方组合而成的表达式；频率按整数 k 处理。
 * 不支持的组合返回 null，避免给出错误周期。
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

const MAX_FREQUENCY: number = 12;

class FrequencySet {
  frequencies: number[] = [];
  sinCosFrequencies: number[] = [];
  hasSinCos: boolean = false;
  hasTangent: boolean = false;
}

function gcd(left: number, right: number): number {
  let a: number = Math.abs(left);
  let b: number = Math.abs(right);
  while (b !== 0) {
    const remainder: number = a % b;
    a = b;
    b = remainder;
  }
  return a;
}

function containsVariable(node: ExprNode): boolean {
  if (node instanceof VariableNode) {
    return true;
  }
  if (node instanceof UnaryNode) {
    return containsVariable(node.operand);
  }
  if (node instanceof BinaryNode) {
    return containsVariable(node.left) || containsVariable(node.right);
  }
  if (node instanceof FunctionNode) {
    return containsVariable(node.argument);
  }
  return false;
}

/** 线性参数 k·x + 常数 的频率 k；其它形式返回 null */
function argumentFrequency(node: ExprNode): number | null {
  if (node instanceof VariableNode) {
    return node.name === 'x' ? 1 : null;
  }
  if (node instanceof UnaryNode) {
    return node.operator === '+' ? argumentFrequency(node.operand) : null;
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '*') {
      if (node.left instanceof NumberNode && node.right instanceof VariableNode) {
        return integerSlope(node.left);
      }
      if (node.right instanceof NumberNode && node.left instanceof VariableNode) {
        return integerSlope(node.right);
      }
      return null;
    }
    if (node.operator === '/') {
      const leftFrequency: number | null = argumentFrequency(node.left);
      if (leftFrequency === null || !(node.right instanceof NumberNode)) {
        return null;
      }
      const divisor: number = Number(node.right.value.numerator);
      if (divisor <= 0 || leftFrequency % divisor !== 0) {
        return null;
      }
      const slope: number = leftFrequency / divisor;
      return slope >= 1 && slope <= MAX_FREQUENCY ? slope : null;
    }
    if (node.operator === '+' || node.operator === '-') {
      const leftFrequency: number | null = argumentFrequency(node.left);
      const rightFrequency: number | null = argumentFrequency(node.right);
      if (leftFrequency !== null && !containsVariable(node.right)) {
        return leftFrequency;
      }
      if (rightFrequency !== null && !containsVariable(node.left) && node.operator === '+') {
        return rightFrequency;
      }
      return null;
    }
  }
  return null;
}

function integerSlope(numberNode: NumberNode): number | null {
  if (!numberNode.value.isInteger()) {
    return null;
  }
  const slope: number = Number(numberNode.value.numerator);
  if (slope < 1 || slope > MAX_FREQUENCY) {
    return null;
  }
  return slope;
}

function productFrequencies(left: FrequencySet, right: FrequencySet): FrequencySet {
  const result: FrequencySet = new FrequencySet();
  result.hasSinCos = true;
  if (left.frequencies.length === 0) {
    result.frequencies = right.frequencies.slice();
    result.sinCosFrequencies = result.frequencies.slice();
    return result;
  }
  if (right.frequencies.length === 0) {
    result.frequencies = left.frequencies.slice();
    result.sinCosFrequencies = result.frequencies.slice();
    return result;
  }
  for (let i = 0; i < left.frequencies.length; i++) {
    for (let j = 0; j < right.frequencies.length; j++) {
      const difference: number = Math.abs(left.frequencies[i] - right.frequencies[j]);
      const sum: number = left.frequencies[i] + right.frequencies[j];
      if (difference > 0) {
        result.frequencies.push(difference);
      }
      if (sum > 0) {
        result.frequencies.push(sum);
      }
    }
  }
  result.sinCosFrequencies = result.frequencies.slice();
  return result;
}

function collect(node: ExprNode): FrequencySet | null {
  if (node instanceof NumberNode || node instanceof ConstantNode) {
    return new FrequencySet();
  }
  if (node instanceof VariableNode) {
    return null;
  }
  if (node instanceof UnaryNode) {
    return collect(node.operand);
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '+' || node.operator === '-') {
      const left: FrequencySet | null = collect(node.left);
      const right: FrequencySet | null = collect(node.right);
      if (left === null || right === null) {
        return null;
      }
      const result: FrequencySet = new FrequencySet();
      result.frequencies = left.frequencies.concat(right.frequencies);
      result.sinCosFrequencies = left.sinCosFrequencies.concat(right.sinCosFrequencies);
      result.hasSinCos = left.hasSinCos || right.hasSinCos;
      result.hasTangent = left.hasTangent || right.hasTangent;
      return result;
    }
    if (node.operator === '*') {
      const left: FrequencySet | null = collect(node.left);
      const right: FrequencySet | null = collect(node.right);
      if (left === null || right === null || left.hasTangent || right.hasTangent) {
        return null;
      }
      return productFrequencies(left, right);
    }
    if (node.operator === '/') {
      if (containsVariable(node.right)) {
        return null;
      }
      return collect(node.left);
    }
    if (node.operator === '^' && node.right instanceof NumberNode) {
      const exponent: number = Number(node.right.value.numerator);
      if (exponent === 1) {
        return collect(node.left);
      }
      if (exponent === 2) {
        const inner: FrequencySet | null = collect(node.left);
        if (inner === null || inner.hasTangent) {
          return null;
        }
        return productFrequencies(inner, inner);
      }
      return null;
    }
    return null;
  }
  if (node instanceof FunctionNode) {
    const frequency: number | null = argumentFrequency(node.argument);
    if (frequency === null) {
      return null;
    }
    const result: FrequencySet = new FrequencySet();
    result.frequencies.push(frequency);
    if (node.name === 'sin' || node.name === 'cos' || node.name === 'sec' || node.name === 'csc') {
      result.hasSinCos = true;
      result.sinCosFrequencies.push(frequency);
    } else if (node.name === 'tan' || node.name === 'cot') {
      result.hasTangent = true;
    } else {
      return null;
    }
    return result;
  }
  return null;
}

function formatPeriod(numerator: number, denominator: number): string {
  let num: number = numerator;
  let den: number = denominator;
  const divisor: number = gcd(num, den);
  num = num / divisor;
  den = den / divisor;
  if (den === 1) {
    return num === 1 ? 'π' : num.toString() + 'π';
  }
  return (num === 1 ? '' : num.toString()) + 'π/' + den.toString();
}

/** 不改变内层周期的外层函数：f(g(x)) 的周期等于 g 的周期（abs 等折叠函数不在列） */
const PERIOD_PRESERVING_OUTER: string[] = [
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'exp', 'ln', 'log', 'sqrt',
  'sinh', 'cosh', 'tanh', 'sech', 'atan', 'asin', 'acos', 'floor', 'ceil', 'round', 'sign',
];

/**
 * 返回以 π 表示的周期文本（如 `2π`、`π`、`π/2`）；无法识别时返回 null。
 */
export function detectTrigPeriodicity(node: ExprNode): string | null {
  const direct: string | null = directPeriod(node);
  if (direct !== null) {
    return direct;
  }
  // 复合：外层函数不折叠周期时，周期与内层一致（如 sin(tan(x)) → π）
  if (node instanceof FunctionNode && PERIOD_PRESERVING_OUTER.indexOf(node.name) >= 0) {
    return detectTrigPeriodicity(node.argument);
  }
  return null;
}

/** 直接频率组合（原有逻辑，不含复合递归） */
function directPeriod(node: ExprNode): string | null {
  const frequencies: FrequencySet | null = collect(node);
  if (frequencies === null || frequencies.frequencies.length === 0) {
    return null;
  }
  let common: number = 0;
  let hasOddSinFrequency: boolean = false;
  for (let i = 0; i < frequencies.frequencies.length; i++) {
    const value: number = Math.abs(frequencies.frequencies[i]);
    if (value === 0) {
      continue;
    }
    common = common === 0 ? value : gcd(common, value);
  }
  if (common === 0) {
    return null;
  }
  if (frequencies.hasSinCos) {
    for (let i = 0; i < frequencies.sinCosFrequencies.length; i++) {
      if (Math.abs(frequencies.sinCosFrequencies[i]) / common % 2 === 1) {
        hasOddSinFrequency = true;
        break;
      }
    }
  }
  if (frequencies.hasTangent && !frequencies.hasSinCos) {
    return formatPeriod(1, common);
  }
  if (frequencies.hasTangent && frequencies.hasSinCos && !hasOddSinFrequency) {
    return formatPeriod(1, common);
  }
  return formatPeriod(2, common);
}
