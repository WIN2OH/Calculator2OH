/**
 * 复合函数的极值/单调性（M2-2 首条切片）。
 *
 * 先用符号求导得到 f'，再在 x ∈ [-100, 100] 的采样网格上隔离 f' 的零点：
 * 变号区间二分，导数在采样点附近不连续时用左右邻域补判。极值只由导数
 * 符号变化确认，单调方向也取 f' 的符号；区间仍限制在分析窗口内，范围
 * 与截距等字段保留数值 provider 的结果。
 */

import {
  ExprNode,
} from './Ast';
import { CasEvaluator } from './Evaluator';
import { differentiate } from './Derivative';
import {
  AnalysisOptions,
  AnalysisPoint,
  MonotoneIntervalData,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_CONSTANT,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_UNKNOWN,
} from './Types';

const SAMPLE_COUNT: number = 2000;
const SAMPLE_MIN_X: number = -100;
const SAMPLE_MAX_X: number = 100;
const MAX_ITEMS: number = 8;
const MAX_CRITICAL: number = 64;
const BISECTION_STEPS: number = 80;
const SIGN_EPSILON: number = 1e-10;

export class CompositeAnalysisResult {
  minima: AnalysisPoint[] = [];
  maxima: AnalysisPoint[] = [];
  monotone: MonotoneIntervalData[] = [];
  monotoneStatus: string = MONOTONE_STATUS_UNKNOWN;
  /** 拐点：二阶导数变号点（符号求导 + 二分定位） */
  inflections: AnalysisPoint[] = [];
  /** 二阶导数可用、拐点已重新计算（即使为空也代表采样列表应被替换） */
  inflectionsComputed: boolean = false;
}

function signOf(value: number): number {
  if (!isFinite(value)) {
    return 0;
  }
  if (value > SIGN_EPSILON) {
    return 1;
  }
  if (value < -SIGN_EPSILON) {
    return -1;
  }
  return 0;
}

function pushUnique(values: number[], value: number): void {
  if (!isFinite(value)) {
    return;
  }
  for (let i = 0; i < values.length; i++) {
    if (Math.abs(values[i] - value) < 0.001) {
      return;
    }
  }
  if (values.length < MAX_CRITICAL) {
    values.push(value);
  }
}

/** 在 [low, high] 内对导数二分；端点异号 */
function bisectDerivative(evaluator: CasEvaluator, derivative: ExprNode,
  low: number, high: number, lowSign: number): number {
  let left: number = low;
  let right: number = high;
  let leftSign: number = lowSign;
  for (let i = 0; i < BISECTION_STEPS; i++) {
    const mid: number = (left + right) / 2;
    if (mid === left || mid === right) {
      break;
    }
    const value: number = evaluator.evaluateAt(derivative, mid);
    const sign: number = signOf(value);
    if (sign === 0) {
      return mid;
    }
    if (sign === leftSign) {
      left = mid;
      leftSign = sign;
    } else {
      right = mid;
    }
  }
  return (left + right) / 2;
}

function derivativeNear(evaluator: CasEvaluator, derivative: ExprNode,
  center: number, offset: number): number {
  const value: number = evaluator.evaluateAt(derivative, center + offset);
  return signOf(value);
}

function functionValue(evaluator: CasEvaluator, node: ExprNode, x: number): number {
  const value: number = evaluator.evaluateAt(node, x);
  return isFinite(value) ? value : NaN;
}

/**
 * 分析复合表达式的极值与单调性。导数不可用或没有可靠特征时返回 null。
 */
export function analyzeComposite(node: ExprNode, options: AnalysisOptions): CompositeAnalysisResult | null {
  let derivative: ExprNode | null = null;
  try {
    derivative = differentiate(node);
  } catch (error) {
    derivative = null;
  }
  if (derivative === null) {
    return null;
  }
  const evaluator: CasEvaluator = new CasEvaluator();
  if (options.trigUnit === 'deg') {
    evaluator.setTrigUnitMode(2);
  } else if (options.trigUnit === 'grad') {
    evaluator.setTrigUnitMode(3);
  } else {
    evaluator.setTrigUnitMode(1);
  }

  const count: number = SAMPLE_COUNT;
  const step: number = (SAMPLE_MAX_X - SAMPLE_MIN_X) / count;
  const values: number[] = [];
  const slopes: number[] = [];
  for (let i = 0; i <= count; i++) {
    const x: number = SAMPLE_MIN_X + i * step;
    values.push(functionValue(evaluator, node, x));
    const slope: number = evaluator.evaluateAt(derivative, x);
    slopes.push(isFinite(slope) ? slope : NaN);
  }

  // 拐点：二阶导数变号（采样网格隔离 + 二分），替代数值 provider 的差分噪声
  let secondDerivative: ExprNode | null = null;
  try {
    secondDerivative = differentiate(derivative);
  } catch (error) {
    secondDerivative = null;
  }
  const inflectionValues: number[] = [];
  const inflections: AnalysisPoint[] = [];
  let inflectionsComputed: boolean = false;
  if (secondDerivative !== null) {
    inflectionsComputed = true;
    for (let i = 0; i <= count; i++) {
      const second: number = evaluator.evaluateAt(secondDerivative,
        SAMPLE_MIN_X + i * step);
      inflectionValues.push(isFinite(second) ? second : NaN);
    }
    const candidates: number[] = [];
    for (let i = 1; i <= count; i++) {
      const x0: number = SAMPLE_MIN_X + (i - 1) * step;
      const x1: number = SAMPLE_MIN_X + i * step;
      if (!isFinite(values[i - 1]) || !isFinite(values[i])) {
        continue;
      }
      const s0: number = signOf(inflectionValues[i - 1]);
      const s1: number = signOf(inflectionValues[i]);
      if (s0 !== 0 && s1 !== 0 && s0 !== s1) {
        pushUnique(candidates, bisectDerivative(evaluator, secondDerivative, x0, x1, s0));
        continue;
      }
      if (!isFinite(inflectionValues[i - 1]) || !isFinite(inflectionValues[i])) {
        const left: number = derivativeNear(evaluator, secondDerivative, x0, step * 0.25);
        const right: number = derivativeNear(evaluator, secondDerivative, x1, -step * 0.25);
        if (left !== 0 && right !== 0 && left !== right) {
          pushUnique(candidates, (x0 + x1) / 2);
        }
        continue;
      }
      if (s0 === 0 && s1 !== 0) {
        pushUnique(candidates, x0);
      } else if (s1 === 0 && s0 !== 0) {
        pushUnique(candidates, x1);
      }
    }
    candidates.sort((left: number, right: number) => left - right);
    for (let i = 0; i < candidates.length && inflections.length < MAX_ITEMS; i++) {
      const x: number = candidates[i];
      if (!isFinite(functionValue(evaluator, node, x))) {
        continue;
      }
      const leftSign: number = derivativeNear(evaluator, secondDerivative, x, -step * 0.01);
      const rightSign: number = derivativeNear(evaluator, secondDerivative, x, step * 0.01);
      if (leftSign !== 0 && rightSign !== 0 && leftSign !== rightSign) {
        const value: number = functionValue(evaluator, node, x);
        inflections.push(new AnalysisPoint(x, value));
      }
    }
  }

  const critical: number[] = [];
  for (let i = 1; i <= count; i++) {
    const x0: number = SAMPLE_MIN_X + (i - 1) * step;
    const x1: number = SAMPLE_MIN_X + i * step;
    const f0: number = values[i - 1];
    const f1: number = values[i];
    if (!isFinite(f0) || !isFinite(f1)) {
      continue;
    }
    const s0: number = signOf(slopes[i - 1]);
    const s1: number = signOf(slopes[i]);
    if (s0 !== 0 && s1 !== 0 && s0 !== s1) {
      pushUnique(critical, bisectDerivative(evaluator, derivative, x0, x1, s0));
      continue;
    }
    if (!isFinite(slopes[i - 1]) || !isFinite(slopes[i])) {
      const left: number = derivativeNear(evaluator, derivative, x0, step * 0.25);
      const right: number = derivativeNear(evaluator, derivative, x1, -step * 0.25);
      if (left !== 0 && right !== 0 && left !== right) {
        pushUnique(critical, (x0 + x1) / 2);
      }
    } else if (s0 === 0 && s1 !== 0) {
      pushUnique(critical, x0);
    } else if (s1 === 0 && s0 !== 0) {
      pushUnique(critical, x1);
    }
  }
  critical.sort((left: number, right: number) => left - right);

  const result: CompositeAnalysisResult = new CompositeAnalysisResult();
  result.inflections = inflections;
  result.inflectionsComputed = inflectionsComputed;
  for (let i = 0; i < critical.length; i++) {
    const x: number = critical[i];
    const value: number = functionValue(evaluator, node, x);
    if (!isFinite(value)) {
      continue;
    }
    let leftSign: number = derivativeNear(evaluator, derivative, x, -step * 0.01);
    let rightSign: number = derivativeNear(evaluator, derivative, x, step * 0.01);
    if (leftSign === 0 && rightSign === 0) {
      const before: number = functionValue(evaluator, node, x - step);
      const after: number = functionValue(evaluator, node, x + step);
      if (isFinite(before) && isFinite(after)) {
        if (value > before && value > after && result.maxima.length < MAX_ITEMS) {
          result.maxima.push(new AnalysisPoint(x, value));
        } else if (value < before && value < after && result.minima.length < MAX_ITEMS) {
          result.minima.push(new AnalysisPoint(x, value));
        }
      }
      continue;
    }
    if (leftSign > 0 && rightSign < 0) {
      if (result.maxima.length < MAX_ITEMS) {
        result.maxima.push(new AnalysisPoint(x, value));
      }
    } else if (leftSign < 0 && rightSign > 0) {
      if (result.minima.length < MAX_ITEMS) {
        result.minima.push(new AnalysisPoint(x, value));
      }
    }
  }

  // 单调区间：按有定义采样段切开，再以临界点为界取 f' 的符号
  let runStart: number = -1;
  for (let i = 0; i <= count; i++) {
    const defined: boolean = isFinite(values[i]);
    if (defined && runStart < 0) {
      runStart = i;
    } else if (!defined && runStart >= 0) {
      appendMonotone(result, slopes, critical, runStart, i - 1, step);
      runStart = -1;
    }
  }
  if (runStart >= 0) {
    appendMonotone(result, slopes, critical, runStart, count, step);
  }
  if (result.monotone.length > MAX_ITEMS) {
    result.monotone = result.monotone.slice(0, MAX_ITEMS);
  }
  if (result.monotone.length > 0) {
    result.monotoneStatus = MONOTONE_STATUS_OK;
  }
  if (result.minima.length === 0 && result.maxima.length === 0 && result.monotone.length === 0) {
    return null;
  }
  return result;
}

function appendMonotone(result: CompositeAnalysisResult, slopes: number[],
  critical: number[], startIdx: number, endIdx: number, step: number): void {
  const lowX: number = SAMPLE_MIN_X + startIdx * step;
  const highX: number = SAMPLE_MIN_X + endIdx * step;
  if (highX - lowX < step * 0.5) {
    return;
  }
  const bounds: number[] = [lowX];
  for (let i = 0; i < critical.length; i++) {
    if (critical[i] > lowX + step && critical[i] < highX - step) {
      bounds.push(critical[i]);
    }
  }
  bounds.push(highX);
  for (let i = 0; i + 1 < bounds.length; i++) {
    if (result.monotone.length >= MAX_ITEMS) {
      return;
    }
    const low: number = bounds[i];
    const high: number = bounds[i + 1];
    const direction: string = directionBetween(slopes, low, high, step);
    if (direction.length === 0) {
      continue;
    }
    if (result.monotone.length > 0) {
      const last: MonotoneIntervalData = result.monotone[result.monotone.length - 1];
      if (last.direction === direction && Math.abs(last.high - low) < step * 0.5) {
        last.high = high;
        continue;
      }
    }
    result.monotone.push(new MonotoneIntervalData(low, high, direction));
  }
}

function directionBetween(slopes: number[], low: number, high: number, step: number): string {
  const from: number = Math.max(0, Math.ceil((low - SAMPLE_MIN_X) / step));
  const to: number = Math.min(slopes.length - 1, Math.floor((high - SAMPLE_MIN_X) / step));
  let positive: number = 0;
  let negative: number = 0;
  for (let i = from; i <= to; i++) {
    if (slopes[i] > SIGN_EPSILON) {
      positive++;
    } else if (slopes[i] < -SIGN_EPSILON) {
      negative++;
    }
  }
  if (positive > negative) {
    return MONOTONE_INCREASING;
  }
  if (negative > positive) {
    return MONOTONE_DECREASING;
  }
  if (positive === 0 && negative === 0) {
    return MONOTONE_CONSTANT;
  }
  return '';
}
