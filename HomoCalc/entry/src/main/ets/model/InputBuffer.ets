/**
 * 转换器/货币共用的输入缓冲：维护一个可编辑的十进制字符串（'0' 起）。
 * 两个引擎的 pressDigit/backspace/negate/clearInput 字符串规则完全一致，
 * 原先各写一份已产生漂移，收敛到此处。
 *
 * 缓冲只负责字符串编辑，不触发换算：引擎在调用编辑方法后自行
 * convert()/convertBack()。这一点对单位模式的双向编辑是关键——
 * convertBack 的反向写回若再触发正向换算，会覆盖刚编辑的 to 侧值。
 */
export interface NegateGate {
  /** ± 键是否可用（货币恒可用；单位模式按类别 allowNegative 判断） */
  canNegate(): boolean;
}

export class InputBuffer {
  private valueField: string = '0';
  private gate: NegateGate;

  constructor(gate: NegateGate) {
    this.gate = gate;
  }

  get value(): string {
    return this.valueField;
  }

  /** 直接赋值（引擎反向换算写回时使用，不经过编辑规则） */
  set(newValue: string): void {
    this.valueField = newValue;
  }

  /** 数字/小数点输入：'0' 起始替换，小数点唯一 */
  pressDigit(digit: string): void {
    if (this.valueField === '0') {
      this.valueField = digit === '.' ? '0.' : digit;
    } else {
      if (digit === '.' && this.valueField.includes('.')) return;
      this.valueField += digit;
    }
  }

  /** 退格：删到空为 '0'，单独负号也归 '0' */
  backspace(): void {
    if (this.valueField.length <= 1) {
      this.valueField = '0';
    } else {
      this.valueField = this.valueField.slice(0, -1);
      if (this.valueField === '-') this.valueField = '0';
    }
  }

  /** 清空为 '0' */
  clear(): void {
    this.valueField = '0';
  }

  /** 取反：'0' 不动；gate.canNegate() 为 false 时忽略 */
  negate(): void {
    if (this.valueField === '0') return;
    if (!this.gate.canNegate()) return;
    if (this.valueField.startsWith('-')) {
      this.valueField = this.valueField.slice(1);
    } else {
      this.valueField = '-' + this.valueField;
    }
  }
}
