/**
 * 渲染器需要的最小方程视图。
 *
 * `EquationItem`（pages/graph）实现该接口，因此 model 层的 GraphRenderer 不需要
 * 依赖 ArkUI 的 @Observed 数据类；方程种类用显式常量而不是 NaN 哨兵推断。
 *
 * 种类用类静态成员而不是 enum：Node 单测的类型擦除（strip-only）不支持 enum，
 * 而这里需要引擎/渲染代码在 Node 下可直接运行。
 */

import { Token } from '../FunctionPlotterEngine';

export class EquationKind {
  /** y = f(x) 或裸表达式 */
  static readonly Curve: number = 0;
  /** x = 常数 */
  static readonly VerticalLine: number = 1;
  /** y = 常数 */
  static readonly HorizontalLine: number = 2;
  /** 含 x 与 y 的隐式等式 */
  static readonly Equality: number = 3;
  /** 不等式（区域 + 边界） */
  static readonly Inequality: number = 4;
}

export interface PlottableEquation {
  kind: number;
  visible: boolean;
  valid: boolean;
  lineStyle: string;
  tokens: Token[];
  isInequality: boolean;
  inequalityOp: string;
  leftTokens: Token[];
  rightTokens: Token[];
  isEquality: boolean;
  eqLeftTokens: Token[];
  eqRightTokens: Token[];
  verticalX: number;
  horizontalY: number;
  /** 曲线颜色（取调色板） */
  color(): string;
}
