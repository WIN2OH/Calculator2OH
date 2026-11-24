import { ProgrammerEngine, ProgrammerSnapshot } from '../ProgrammerEngine';
import { HistoryMemoryCapable } from '../HistoryMemoryCapable';

/**
 * 程序员模式控制器：持有 ProgrammerEngine，解释按键种类
 * （bitwise / operator / equals / number）与键盘输入门禁。
 *
 * Index 只投影 ProgrammerSnapshot；进制、位宽、位翻转的合法性由引擎负责，
 * 键盘快捷键是否可输入由 isInputEnabled() 给出（与面板按键的禁用规则一致）。
 */
export class ProgrammerModeController implements HistoryMemoryCapable {
  private engine: ProgrammerEngine = new ProgrammerEngine();

  handleKey(label: string, kind: string): void {
    if (kind === 'bitwise') {
      if (label === 'Not') {
        this.engine.pressNot();
      } else {
        this.engine.pressOperator(label);
      }
      return;
    }
    if (kind === 'operator') {
      if (label === 'C') {
        this.engine.clear();
      } else if (label === 'CE') {
        this.engine.clearEntry();
      } else if (label === '⌫') {
        this.engine.backspace();
      } else if (label === '±') {
        this.engine.negate();
      } else if (label === '(') {
        this.engine.pressParenthesis(true);
      } else if (label === ')') {
        this.engine.pressParenthesis(false);
      } else if (label === '.') {
        return;
      } else {
        this.engine.pressOperator(label);
      }
      return;
    }
    if (kind === 'equals') {
      this.engine.pressEquals();
      return;
    }
    if (kind === 'number') {
      if (label === '.') return;
      this.engine.inputDigit(label);
    }
  }

  /**
   * 键盘快捷键输入门禁：0-9 及 A-F，数值必须小于当前进制；
   * A-F 仅 HEX 模式可用（与 ProgrammerView 的 isKeyEnabled 规则一致）。
   */
  isInputEnabled(action: string): boolean {
    if (action.length !== 1) return false;
    const isDigit: boolean = action >= '0' && action <= '9';
    const isHexLetter: boolean = action >= 'A' && action <= 'F';
    if (!isDigit && !isHexLetter) return false;
    const radix: number = this.engine.getSnapshot().radix;
    if (isHexLetter && radix !== 16) return false;
    const value: number = parseInt(action, 16);
    return !isNaN(value) && value < radix;
  }

  setRadix(radix: number): void {
    this.engine.setRadix(radix);
  }

  setBitWidth(width: number): void {
    this.engine.setBitWidth(width);
  }

  toggleBit(bitIndex: number): void {
    this.engine.toggleBit(bitIndex);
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

  getSnapshot(): ProgrammerSnapshot {
    return this.engine.getSnapshot();
  }
}
