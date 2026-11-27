/**
 * 绘图自定义参数的纯模型（对齐 Windows 计算器 custom parameters）。
 *
 * 方程里除 x / y 之外的单个字母视为参数（如 `y = ax + b` 中的 a、b），页面按
 * 首次出现顺序为它们生成滑块。本文件只负责收集、默认值与范围约束，不依赖
 * ArkUI，可在 Node 下直接测试；滑块 UI 在 pages/graph/ParameterPanel.ets。
 */

import { Token } from '../FunctionPlotterEngine';

/** 新参数默认值：与 Windows 一致，首次出现即为 1 */
export const DEFAULT_PARAMETER_VALUE: number = 1;
/** 滑块默认范围与步长（对齐原版参数面板的 −5 / 0.1 / 5） */
export const DEFAULT_PARAMETER_MIN: number = -5;
export const DEFAULT_PARAMETER_MAX: number = 5;
export const DEFAULT_PARAMETER_STEP: number = 0.1;

/** 单个参数的当前状态（值 + 可编辑的滑块范围） */
export class ParameterState {
  name: string;
  value: number;
  min: number;
  max: number;
  step: number;

  constructor(name: string, value: number = DEFAULT_PARAMETER_VALUE,
    min: number = DEFAULT_PARAMETER_MIN, max: number = DEFAULT_PARAMETER_MAX,
    step: number = DEFAULT_PARAMETER_STEP) {
    this.name = name;
    this.value = value;
    this.min = min;
    this.max = max;
    this.step = step;
  }
}

/** 按首次出现顺序收集若干 token 列表里的参数名（去重；x/y/常量/函数不在其中） */
export function collectParameterNames(tokenLists: Token[][]): string[] {
  const names: string[] = [];
  for (let i = 0; i < tokenLists.length; i++) {
    const tokens: Token[] = tokenLists[i];
    for (let j = 0; j < tokens.length; j++) {
      const token: Token = tokens[j];
      if (token.type !== 'parameter') {
        continue;
      }
      if (names.indexOf(token.value) < 0) {
        names.push(token.value);
      }
    }
  }
  return names;
}

/**
 * 按最新参数名列表同步状态：
 * - 仍在使用且顺序未变的参数沿用原对象（保留用户调过的值与范围）；
 * - 新增参数用默认状态；
 * - 不再被任何方程使用的参数被移除。
 * 名称与顺序完全相同且数量一致时直接返回原数组，避免每次重绘都重建滑块。
 */
export function syncParameterStates(previous: ParameterState[], names: string[]): ParameterState[] {
  let same: boolean = previous.length === names.length;
  if (same) {
    for (let i = 0; i < names.length; i++) {
      if (previous[i].name !== names[i]) {
        same = false;
        break;
      }
    }
  }
  if (same) {
    return previous;
  }
  const next: ParameterState[] = [];
  for (let i = 0; i < names.length; i++) {
    const name: string = names[i];
    let existing: ParameterState | undefined = undefined;
    for (let j = 0; j < previous.length; j++) {
      if (previous[j].name === name) {
        existing = previous[j];
        break;
      }
    }
    next.push(existing !== undefined ? existing : new ParameterState(name));
  }
  return next;
}

/** 把参数值限制在 [min, max]；非法输入保持 min，保证滑块始终有合法值 */
export function clampParameterValue(value: number, min: number, max: number): number {
  if (isNaN(value) || !isFinite(value)) {
    return min;
  }
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}

/** 参数状态 → 引擎求值用的 name → value 映射 */
export function parameterValueMap(states: ParameterState[]): Map<string, number> {
  const map: Map<string, number> = new Map<string, number>();
  for (let i = 0; i < states.length; i++) {
    map.set(states[i].name, states[i].value);
  }
  return map;
}
