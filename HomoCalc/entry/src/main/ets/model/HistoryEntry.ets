/**
 * 历史记录条目，对齐 Windows Calculator 的 HISTORYITEM：
 * 表达式与结果分开保存，历史面板按原版分两行显示（表达式在上、结果在下）。
 *
 * - 按下等号结算：expression 以 "=" 结尾，例如 "1 + 2 ="；
 * - 隐式结算（一元运算后直接输入新数字 / 按 CE）：不带 "="，例如 "√(9)"。
 */
export class HistoryEntry {
  expression: string;
  result: string;

  constructor(expression: string, result: string) {
    this.expression = expression;
    this.result = result;
  }
}
