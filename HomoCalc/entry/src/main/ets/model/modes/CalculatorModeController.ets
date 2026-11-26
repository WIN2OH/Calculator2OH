import { CalculatorEngine, CalculatorSnapshot } from '../CalculatorEngine';
import { HistoryMemoryCapable } from '../HistoryMemoryCapable';

/** 角度制循环顺序，对齐 Windows 计算器 DEG → RAD → GRAD */
const ANGLE_MODES: string[] = ['DEG', 'RAD', 'GRAD'];

/**
 * 标准/科学模式控制器：一个实例持有一个 CalculatorEngine。
 *
 * 页面按键、科学键位、角度制循环、科学计数法以及历史/记忆语义都在这里解释，
 * Index 只负责把 getSnapshot() 的结果投射到 @State。标准与科学各持一个实例，
 * 因此两者的历史与记忆天然隔离（与旧实现一致）；standard 决定连算时是否
 * 像原版标准模式那样中途写入历史。
 */
export class CalculatorModeController implements HistoryMemoryCapable {
  private engine: CalculatorEngine;
  private angleModeValue: string = 'DEG';

  constructor(standard: boolean = true) {
    this.engine = new CalculatorEngine(standard);
  }

  /** 引擎内历史文本的错误令牌本地化器（语言切换需重启，注入一次即可） */
  setLocalizer(localizer: (token: string) => string): void {
    this.engine.setLocalizer(localizer);
  }

  /**
   * 面板按键入口。kind 是视图层的稳定 token：
   * - 'scientific' 走科学键位（sin/π/exp…）；
   * - 括号以 'operator' 上报，但引擎需要走表达式入口，不能当普通运算符；
   * - 'number' / 'operator' / 空串都按普通计算器键位处理。
   */
  handleKey(label: string, kind: string): void {
    if (kind === 'scientific') {
      // '2ⁿᵈ' 由视图自行切换，不会上报按键；保留守卫以防视图改动
      if (label === '2nd') return;
      this.engine.pressScientific(label);
      return;
    }
    if (label === '(') {
      this.engine.pressParenthesis(true);
      return;
    }
    if (label === ')') {
      this.engine.pressParenthesis(false);
      return;
    }
    this.engine.press(label);
  }

  /** 循环切换角度制并应用到引擎，返回切换后的值供视图 @State 更新 */
  cycleAngleMode(): string {
    const nextIndex: number = (ANGLE_MODES.indexOf(this.angleModeValue) + 1) % ANGLE_MODES.length;
    this.angleModeValue = ANGLE_MODES[nextIndex];
    this.engine.setAngleMode(this.angleModeValue);
    return this.angleModeValue;
  }

  /** 当前角度制（面板重挂载时用它回填显示；切换由 cycleAngleMode 负责） */
  getAngleMode(): string {
    return this.angleModeValue;
  }

  toggleScientificNotation(): void {
    this.engine.toggleScientificNotation();
  }

  memoryStore(): void {
    this.engine.memoryStore();
  }

  memoryAdd(): void {
    this.engine.memoryAdd();
  }

  memorySubtract(): void {
    this.engine.memorySubtract();
  }

  memoryRecall(): void {
    this.engine.memoryRecall();
  }

  memoryClear(): void {
    this.engine.memoryClear();
  }

  clearHistory(): void {
    this.engine.clearHistory();
  }

  restoreHistoryItem(index: number): void {
    this.engine.restoreHistoryItem(index);
  }

  getSnapshot(): CalculatorSnapshot {
    return this.engine.getSnapshot();
  }
}
