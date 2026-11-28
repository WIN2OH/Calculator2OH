import { CurrencyInfo, CURRENCIES, CURRENCY_SNAPSHOT, findCurrencyByCode, CurrencySnapshot } from './CurrencyData';
import { InputBuffer, NegateGate } from './InputBuffer';

export interface CurrencySnapshotState {
  fromCurrency: CurrencyInfo;
  toCurrency: CurrencyInfo;
  input: string;
  output: string;
  updatedAt: string;
  isOffline: boolean;
  /** 当前正在编辑的一侧：'from'（上方）或 'to'（下方） */
  activeSide: string;
}

export class CurrencyConverterEngine implements NegateGate {
  private fromCurrencyValue: CurrencyInfo;
  private toCurrencyValue: CurrencyInfo;
  private inputBuffer: InputBuffer;
  private outputValue: string = '0';
  private activeSideValue: string = 'from';
  // 原版 SwitchActive 后首个数字/退格键先清空两侧再输入
  private freshInputValue: boolean = false;
  // 汇率快照状态：初始为打包快照，在线更新后切换为 online
  private snapshotUpdatedAtValue: string = CURRENCY_SNAPSHOT.updatedAt;
  private snapshotSourceValue: 'bundled' | 'online' = 'bundled';

  constructor() {
    // 默认币种：CNY → USD（可按系统 locale 调整）
    this.fromCurrencyValue = findCurrencyByCode('CNY') || CURRENCIES[1];
    this.toCurrencyValue = findCurrencyByCode('USD') || CURRENCIES[0];
    this.inputBuffer = new InputBuffer(this);
  }

  canNegate(): boolean {
    // 货币金额恒可取反（与旧实现一致：negate 仅检查 '0'）
    return true;
  }

  get fromCurrency(): CurrencyInfo {
    return this.fromCurrencyValue;
  }

  get toCurrency(): CurrencyInfo {
    return this.toCurrencyValue;
  }

  get input(): string {
    return this.inputBuffer.value;
  }

  get output(): string {
    return this.outputValue;
  }

  get activeSide(): string {
    return this.activeSideValue;
  }

  /**
   * 切换活跃输入侧（对齐原版 UnitConverter::SwitchActive）：
   * 数值留在原位、换算方向随活跃侧翻转；被切走的底部收尾成货币格式，
   * 下一次数字/退格键按原版先清空两侧再输入，避免接着旧结果追加。
   */
  setActiveSide(side: string): void {
    if (side !== 'from' && side !== 'to') return;
    if (side === this.activeSideValue) return;
    if (side === 'from') {
      this.outputValue = this.formatCurrencyText(this.outputValue);
    }
    this.activeSideValue = side;
    this.freshInputValue = true;
  }

  getSnapshot(): CurrencySnapshotState {
    return {
      fromCurrency: this.fromCurrencyValue,
      toCurrency: this.toCurrencyValue,
      input: this.inputBuffer.value,
      output: this.outputValue,
      updatedAt: this.snapshotUpdatedAtValue,
      isOffline: this.snapshotSourceValue === 'bundled',
      activeSide: this.activeSideValue
    };
  }

  /**
   * 应用在线获取的汇率（code → 兑 USD 汇率）：
   * 就地更新共享 CURRENCIES 数据（视图层本地引擎实例同步生效），
   * 未覆盖到的币种保留旧值；随后刷新快照时间戳并重算。
   */
  applyRates(rates: Map<string, number>, updatedAt: string): void {
    CURRENCIES.forEach((c: CurrencyInfo) => {
      const rate = rates.get(c.code);
      if (rate !== undefined && isFinite(rate) && rate > 0) {
        c.rateToUsd = rate;
      }
    });
    this.snapshotUpdatedAtValue = updatedAt;
    this.snapshotSourceValue = 'online';
    this.recalculateFromActiveSide();
  }

  /** 从缓存 JSON（code→汇率映射）恢复上次在线结果 */
  applyRatesFromJson(json: string, updatedAt: string): boolean {
    try {
      const obj = JSON.parse(json) as Record<string, number>;
      const rates = new Map<string, number>();
      CURRENCIES.forEach((c: CurrencyInfo) => {
        const v = Number(obj[c.code]);
        if (isFinite(v) && v > 0) {
          rates.set(c.code, v);
        }
      });
      if (rates.size === 0) return false;
      this.applyRates(rates, updatedAt);
      return true;
    } catch (err) {
      return false;
    }
  }

  /** 导出当前汇率缓存为 JSON（持久化用） */
  exportRatesJson(): string {
    const obj: Record<string, number> = {};
    CURRENCIES.forEach((c: CurrencyInfo) => {
      obj[c.code] = c.rateToUsd;
    });
    return JSON.stringify(obj);
  }

  selectFromCurrency(code: string): void {
    const found = findCurrencyByCode(code);
    if (!found) return;
    this.fromCurrencyValue = found;
    // 与 Windows 一致：换币种不改变活跃输入侧的数值，只按该侧重算另一侧
    this.recalculateFromActiveSide();
  }

  selectToCurrency(code: string): void {
    const found = findCurrencyByCode(code);
    if (!found) return;
    this.toCurrencyValue = found;
    this.recalculateFromActiveSide();
  }

  swapCurrencies(): void {
    const temp = this.fromCurrencyValue;
    this.fromCurrencyValue = this.toCurrencyValue;
    this.toCurrencyValue = temp;
    this.recalculateFromActiveSide();
  }

  pressDigit(digit: string): void {
    this.consumeFreshInput();
    if (this.activeSideValue === 'to') {
      // 编辑底部数值，反向换算顶部
      this.applyToSideEdit(digit);
    } else {
      this.inputBuffer.pressDigit(digit);
      this.convert();
    }
  }

  backspace(): void {
    this.consumeFreshInput();
    if (this.activeSideValue === 'to') {
      this.applyToSideEdit('backspace');
    } else {
      this.inputBuffer.backspace();
      this.convert();
    }
  }

  clearInput(): void {
    this.inputBuffer.clear();
    this.outputValue = '0';
    this.freshInputValue = false;
    this.recalculateFromActiveSide();
  }

  negate(): void {
    if (this.activeSideValue === 'to') {
      this.applyToSideEdit('negate');
    } else {
      this.inputBuffer.negate();
      this.convert();
    }
  }

  /** 切换活跃侧后的首个数字/退格键：先清空两侧，避免接着旧结果追加（原版 SendCommand） */
  private consumeFreshInput(): void {
    if (!this.freshInputValue) return;
    this.freshInputValue = false;
    this.inputBuffer.clear();
    this.outputValue = '0';
  }

  /** 底部编辑：以 output 为被编辑串按同一套输入规则变更，再反向换算写回顶部 */
  private applyToSideEdit(action: string): void {
    let next = this.outputValue;
    if (!isFinite(Number(next))) next = '0';
    if (action === 'backspace') {
      if (next.length <= 1) {
        next = '0';
      } else {
        next = next.slice(0, -1);
        if (next === '-') next = '0';
      }
    } else if (action === 'negate') {
      // 零的任意写法（'0' / '0.00'）取反仍为 0，避免出现 '-0.00'
      if (Number(next) === 0) return;
      next = next.startsWith('-') ? next.slice(1) : '-' + next;
    } else {
      // 数字/小数点输入
      if (next === '0') {
        next = action === '.' ? '0.' : action;
      } else {
        if (action === '.' && next.includes('.')) return;
        next += action;
      }
    }
    this.outputValue = next;
    this.convertBack();
  }

  /** 按活跃输入侧重算：active='to' 时以底部值为源反算，否则以顶部值为源正算 */
  private recalculateFromActiveSide(): void {
    if (this.activeSideValue === 'to') {
      this.convertBack();
    } else {
      this.convert();
    }
  }

  /**
   * 获取两个货币之间的汇率（1 from = X to）
   */
  getExchangeRate(): number {
    const fromRate = this.fromCurrencyValue.rateToUsd;
    const toRate = this.toCurrencyValue.rateToUsd;
    return toRate / fromRate;
  }

  /**
   * 格式化汇率显示（参考原版 RoundCurrencyRatio）
   */
  formatExchangeRate(rate: number): string {
    if (rate >= 1) {
      return rate.toFixed(4);
    } else {
      // <1 时按有效位补齐小数
      const decimals = Math.ceil(-Math.log10(rate)) + 3;
      return rate.toFixed(Math.min(decimals, 8));
    }
  }

  private convert(): void {
    const value = Number(this.inputBuffer.value);
    if (isNaN(value)) {
      this.outputValue = 'ERR_INVALID_INPUT';
      return;
    }
    const fromRate = this.fromCurrencyValue.rateToUsd;
    const toRate = this.toCurrencyValue.rateToUsd;
    const result = value * (toRate / fromRate);
    if (!isFinite(result)) {
      this.outputValue = 'ERR_INVALID_INPUT';
      return;
    }
    this.outputValue = this.formatCurrency(result);
  }

  /** 底部为源时反算顶部（与 convert 相反方向），结果保留两位小数 */
  private convertBack(): void {
    const value = Number(this.outputValue);
    if (isNaN(value)) {
      this.inputBuffer.set('ERR_INVALID_INPUT');
      return;
    }
    const fromRate = this.fromCurrencyValue.rateToUsd;
    const toRate = this.toCurrencyValue.rateToUsd;
    const result = value * (fromRate / toRate);
    if (!isFinite(result)) {
      this.inputBuffer.set('ERR_INVALID_INPUT');
      return;
    }
    this.inputBuffer.set(this.formatCurrency(result));
  }

  /** 结果文本 → 货币格式（错误令牌原样保留） */
  private formatCurrencyText(text: string): string {
    const value = Number(text);
    if (!isFinite(value)) return text;
    return this.formatCurrency(value);
  }

  /**
   * 格式化货币金额（对齐原版 ConvertToLocalizedString：整数金额不补小数位，
   * 含小数的金额保留 2 位；千分位由视图层统一分组，引擎文本保持无分隔符以便继续编辑）
   */
  private formatCurrency(value: number): string {
    if (!isFinite(value)) return 'ERR_INVALID_INPUT';
    const rounded = Math.round(value * 100) / 100;
    if (Number.isInteger(rounded)) return rounded.toFixed(0);
    return rounded.toFixed(2);
  }

  /**
   * 检查汇率是否超过 7 天（用于时间戳标红）
   */
  isRateOlderThanWeek(): boolean {
    const snapshotDate = new Date(this.snapshotUpdatedAtValue);
    const now = new Date();
    const diffMs = now.getTime() - snapshotDate.getTime();
    const diffDays = diffMs / (1000 * 60 * 60 * 24);
    return diffDays > 7;
  }

  /**
   * 获取格式化的更新时间戳
   */
  getFormattedTimestamp(): string {
    // 原版格式：2023/8/29 9:21（月/日/时不补零）
    const date = new Date(this.snapshotUpdatedAtValue);
    const y = date.getFullYear();
    const m = (date.getMonth() + 1).toString();
    const d = date.getDate().toString();
    const h = date.getHours().toString();
    const min = date.getMinutes().toString().padStart(2, '0');
    return `${y}/${m}/${d} ${h}:${min}`;
  }
}
