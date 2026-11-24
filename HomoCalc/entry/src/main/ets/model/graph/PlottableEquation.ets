/**
 * 渲染器需要的最小方程视图。
 *
 * `EquationItem`（pages/graph）实现该接口，因此 model 层的 GraphRenderer 不需要
 * 依赖 ArkUI 的 @Observed 数据类；新增方程种类时在这里加枚举值，渲染派发用 switch。
 */

import { Token } from '../FunctionPlotterEngine';

export enum EquationKind {
  /** y = f(x) 或裸表达式 */
  Curve = 0,
  /** x = 常数 */
  VerticalLine = 1,
  /** y = 常数 */
  HorizontalLine = 2,
  /** 含 x 与 y 的隐式等式 */
  Equality = 3,
  /** 不等式（区域 + 边界） */
  Inequality = 4
}

export interface PlottableEquation {
  kind: EquationKind;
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
