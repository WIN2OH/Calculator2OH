/**
 * 不等式边界曲线识别（纯函数，渲染器与自动视图共用）。
 *
 * 支持原版常见的两种写法：
 * - y 型边界：`y > f(x)` / `f(x) < y` —— 左侧或右侧恰为单个 y，另一侧不含 y；
 * - 竖直边界：`x > c` / `c < x` —— 一侧恰为单个 x，另一侧只含常数（不含 x/y）。
 *
 * 两侧都含 y 的隐式不等式无法写成 y=f(x)，返回空数组（保持原状不画边界）。
 */

import { Token } from '../FunctionPlotterEngine';

function isBareVariable(tokens: Token[], name: string): boolean {
  return tokens.length === 1 && tokens[0].type === 'variable' && tokens[0].value === name;
}

function containsVariable(tokens: Token[], name: string): boolean {
  for (let i = 0; i < tokens.length; i++) {
    const token: Token = tokens[i];
    if (token.type === 'variable' && token.value === name) {
      return true;
    }
  }
  return false;
}

function hasAnyVariable(tokens: Token[]): boolean {
  for (let i = 0; i < tokens.length; i++) {
    if (tokens[i].type === 'variable') {
      return true;
    }
  }
  return false;
}

/** y 型不等式的边界表达式（作为 y=f(x) 曲线绘制）；无法表示时返回空数组 */
export function inequalityBoundaryTokens(leftTokens: Token[], rightTokens: Token[]): Token[] {
  if (rightTokens.length === 0) {
    return [];
  }
  if (isBareVariable(leftTokens, 'y') && !containsVariable(rightTokens, 'y')) {
    return rightTokens;
  }
  if (isBareVariable(rightTokens, 'y') && leftTokens.length > 0 && !containsVariable(leftTokens, 'y')) {
    return leftTokens;
  }
  return [];
}

/** 只含 x 的不等式的常数端（用于 x = c 竖直边界）；无法表示时返回空数组 */
export function inequalityVerticalBoundaryTokens(leftTokens: Token[], rightTokens: Token[]): Token[] {
  if (rightTokens.length === 0) {
    return [];
  }
  if (isBareVariable(leftTokens, 'x') && !hasAnyVariable(rightTokens)) {
    return rightTokens;
  }
  if (isBareVariable(rightTokens, 'x') && leftTokens.length > 0 && !hasAnyVariable(leftTokens)) {
    return leftTokens;
  }
  return [];
}

/** 边界类型：y=f(x) 曲线、x=常数 竖线、f(x,y)=0 隐式曲线（marching squares）、不绘制 */
export const BOUNDARY_FUNCTION: string = 'function';
export const BOUNDARY_VERTICAL: string = 'vertical';
export const BOUNDARY_IMPLICIT: string = 'implicit';
export const BOUNDARY_NONE: string = 'none';

/** 不等式边界绘制方案（mode 决定用哪种画法，tokens 仅 function/vertical 使用） */
export class InequalityBoundaryPlan {
  mode: string;
  tokens: Token[];

  constructor(mode: string, tokens: Token[]) {
    this.mode = mode;
    this.tokens = tokens;
  }
}

/**
 * 选择不等式边界的绘制方式：
 * - 能写成 y=f(x)（含常数边界）时优先按函数曲线绘制，采样更平滑；
 * - 只含 x（如 x < c）时按竖直边界绘制；
 * - 其余两侧都含 y 的隐式不等式（如 x² + y² ≤ 1）按 f(x,y)=left-right 的零等值线绘制。
 */
export function planInequalityBoundary(leftTokens: Token[], rightTokens: Token[]): InequalityBoundaryPlan {
  const functionTokens: Token[] = inequalityBoundaryTokens(leftTokens, rightTokens);
  if (functionTokens.length > 0) {
    return new InequalityBoundaryPlan(BOUNDARY_FUNCTION, functionTokens);
  }
  const verticalTokens: Token[] = inequalityVerticalBoundaryTokens(leftTokens, rightTokens);
  if (verticalTokens.length > 0) {
    return new InequalityBoundaryPlan(BOUNDARY_VERTICAL, verticalTokens);
  }
  if (leftTokens.length > 0 && rightTokens.length > 0) {
    return new InequalityBoundaryPlan(BOUNDARY_IMPLICIT, []);
  }
  return new InequalityBoundaryPlan(BOUNDARY_NONE, []);
}
