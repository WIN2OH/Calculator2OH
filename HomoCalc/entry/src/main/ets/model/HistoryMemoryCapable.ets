/**
 * 历史与记忆能力的公共引擎接口。
 *
 * CalculatorEngine 与 ProgrammerEngine 的历史/记忆方法天然同形，
 * UI 层（Index.ets）通过该接口做多态分发，消除按模式特判的 if 链：
 * 历史面板的清除/恢复/记忆操作不再区分当前是计算器还是程序员模式。
 */
export interface HistoryMemoryCapable {
  memoryStore(): void;
  memoryAdd(): void;
  memorySubtract(): void;
  memoryRecall(): void;
  /** 移除栈顶一条记忆（对齐 Windows 计算器 MC 逐条删除语义，两引擎各自实现） */
  memoryClear(): void;
  clearHistory(): void;
  restoreHistoryItem(index: number): void;
}
