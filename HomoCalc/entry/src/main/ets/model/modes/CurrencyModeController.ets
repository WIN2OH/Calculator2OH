import { CurrencyConverterEngine, CurrencySnapshotState } from '../CurrencyConverterEngine';

/**
 * 货币模式控制器：持有 CurrencyConverterEngine，
 * 负责按键语义、币种选择、在线汇率应用与「1 FROM = X TO」汇率行格式化。
 * 联网获取与 toast/缓存属于页面编排，留在 Index + CurrencyRateService。
 */
export class CurrencyModeController {
  private engine: CurrencyConverterEngine = new CurrencyConverterEngine();

  handleKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.engine.backspace();
      return;
    }
    if (label === 'C' || label === 'CE') {
      this.engine.clearInput();
      return;
    }
    if (label === '±') {
      if (this.engine.canNegate()) {
        this.engine.negate();
      }
      return;
    }
    if (kind === 'number') {
      this.engine.pressDigit(label);
    }
  }

  selectFromCurrency(code: string): void {
    this.engine.selectFromCurrency(code);
  }

  selectToCurrency(code: string): void {
    this.engine.selectToCurrency(code);
  }

  /** 切换活跃输入侧（点击顶部/底部数值）：方向随活跃侧翻转 */
  setActiveSide(side: string): void {
    this.engine.setActiveSide(side);
  }

  /** 应用在线/缓存汇率（code → 兑 USD），并重算当前输入 */
  applyRates(rates: Map<string, number>, updatedAt: string): void {
    this.engine.applyRates(rates, updatedAt);
  }

  /** 应用上次在线结果的 JSON 缓存；缓存不可用时返回 false */
  applyRatesFromJson(json: string, updatedAt: string): boolean {
    return this.engine.applyRatesFromJson(json, updatedAt);
  }

  exportRatesJson(): string {
    return this.engine.exportRatesJson();
  }

  /** 汇率行文本（'1 CNY = 0.14 USD'），供 CurrencyConverterView 直接渲染 */
  exchangeRateText(): string {
    const snapshot = this.engine.getSnapshot();
    return `1 ${snapshot.fromCurrency.code} = ${this.engine.formatExchangeRate(this.engine.getExchangeRate())} ${snapshot.toCurrency.code}`;
  }

  formattedTimestamp(): string {
    return this.engine.getFormattedTimestamp();
  }

  isRateOlderThanWeek(): boolean {
    return this.engine.isRateOlderThanWeek();
  }

  getSnapshot(): CurrencySnapshotState {
    return this.engine.getSnapshot();
  }
}
