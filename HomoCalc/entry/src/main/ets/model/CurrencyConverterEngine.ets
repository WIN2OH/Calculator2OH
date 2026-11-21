import { CurrencyInfo, CURRENCIES, CURRENCY_SNAPSHOT, findCurrencyByCode, CurrencySnapshot } from './CurrencyData';

export interface CurrencySnapshotState {
  fromCurrency: CurrencyInfo;
  toCurrency: CurrencyInfo;
  input: string;
  output: string;
  updatedAt: string;
  isOffline: boolean;
}

export class CurrencyConverterEngine {
  private fromCurrencyValue: CurrencyInfo;
  private toCurrencyValue: CurrencyInfo;
  private inputValue: string = '0';
  private outputValue: string = '0';
  // 汇率快照状态：初始为打包快照，在线更新后切换为 online
  private snapshotUpdatedAtValue: string = CURRENCY_SNAPSHOT.updatedAt;
  private snapshotSourceValue: 'bundled' | 'online' = 'bundled';

  constructor() {
    // 默认币种：CNY → USD（可按系统 locale 调整）
    this.fromCurrencyValue = findCurrencyByCode('CNY') || CURRENCIES[1];
    this.toCurrencyValue = findCurrencyByCode('USD') || CURRENCIES[0];
  }

  get fromCurrency(): CurrencyInfo {
    return this.fromCurrencyValue;
  }

  get toCurrency(): CurrencyInfo {
    return this.toCurrencyValue;
  }

  get input(): string {
    return this.inputValue;
  }

  get output(): string {
    return this.outputValue;
  }

  getSnapshot(): CurrencySnapshotState {
    return {
      fromCurrency: this.fromCurrencyValue,
      toCurrency: this.toCurrencyValue,
      input: this.inputValue,
      output: this.outputValue,
      updatedAt: this.snapshotUpdatedAtValue,
      isOffline: this.snapshotSourceValue === 'bundled'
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
    this.convert();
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
    this.convert();
  }

  selectToCurrency(code: string): void {
    const found = findCurrencyByCode(code);
    if (!found) return;
    this.toCurrencyValue = found;
    this.convert();
  }

  swapCurrencies(): void {
    const temp = this.fromCurrencyValue;
    this.fromCurrencyValue = this.toCurrencyValue;
    this.toCurrencyValue = temp;
    this.convert();
  }

  pressDigit(digit: string): void {
    if (this.inputValue === '0') {
      this.inputValue = digit === '.' ? '0.' : digit;
    } else {
      if (digit === '.' && this.inputValue.includes('.')) return;
      this.inputValue += digit;
    }
    this.convert();
  }

  backspace(): void {
    if (this.inputValue.length <= 1) {
      this.inputValue = '0';
    } else {
      this.inputValue = this.inputValue.slice(0, -1);
      if (this.inputValue === '-') this.inputValue = '0';
    }
    this.convert();
  }

  clearInput(): void {
    this.inputValue = '0';
    this.convert();
  }

  negate(): void {
    if (this.inputValue === '0') return;
    if (this.inputValue.startsWith('-')) {
      this.inputValue = this.inputValue.slice(1);
    } else {
      this.inputValue = '-' + this.inputValue;
    }
    this.convert();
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
    const value = Number(this.inputValue);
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

  /**
   * 格式化货币金额（保留 2 位小数 + 千分位）
   */
  private formatCurrency(value: number): string {
    const rounded = Math.round(value * 100) / 100;
    const parts = rounded.toString().split('.');
    const integerPart = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    const decimalPart = parts.length > 1 ? '.' + parts[1].padEnd(2, '0') : '.00';
    return integerPart + decimalPart;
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
    const date = new Date(this.snapshotUpdatedAtValue);
    const y = date.getFullYear();
    const m = (date.getMonth() + 1).toString().padStart(2, '0');
    const d = date.getDate().toString().padStart(2, '0');
    const h = date.getHours().toString().padStart(2, '0');
    const min = date.getMinutes().toString().padStart(2, '0');
    return `${y}-${m}-${d} ${h}:${min}`;
  }
}
