import { describe, it, expect } from '@ohos/hypium';
import { CurrencyConverterEngine } from '../main/ets/model/CurrencyConverterEngine';
import { CURRENCIES, CurrencyInfo } from '../main/ets/model/CurrencyData';

export default function currencyConverterEngineTest() {
  describe('CurrencyConverterEngine', () => {
    it('converts from the top currency by default', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.pressDigit('1');
      const snapshot = engine.getSnapshot();
      expect(snapshot.activeSide).assertEqual('from');
      expect(snapshot.input).assertEqual('1');
      expect(snapshot.output).assertEqual('0.14');
    });

    it('switches the source to the bottom side on click', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      expect(engine.getSnapshot().activeSide).assertEqual('to');
      engine.pressDigit('1');
      const snapshot = engine.getSnapshot();
      expect(snapshot.output).assertEqual('1');
      expect(snapshot.input).assertEqual('7.24');
    });

    it('starts a fresh amount after switching the active side', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.pressDigit('5');
      engine.setActiveSide('to');
      // 切换活跃侧后的首个数字键先清空两侧（对齐原版 SendCommand）
      engine.pressDigit('2');
      const snapshot = engine.getSnapshot();
      expect(snapshot.output).assertEqual('2');
      expect(snapshot.input).assertEqual('14.48');
    });

    it('keeps editing the active bottom amount', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      engine.pressDigit('0');
      engine.pressDigit('0');
      expect(engine.getSnapshot().output).assertEqual('100');
      expect(engine.getSnapshot().input).assertEqual('724.00');
      engine.backspace();
      expect(engine.getSnapshot().output).assertEqual('10');
      expect(engine.getSnapshot().input).assertEqual('72.40');
    });

    it('reformats the bottom result when the top becomes active again', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      engine.pressDigit('5');
      engine.setActiveSide('from');
      const snapshot = engine.getSnapshot();
      expect(snapshot.activeSide).assertEqual('from');
      expect(snapshot.output).assertEqual('5.00');
      expect(snapshot.input).assertEqual('36.20');
    });

    it('recalculates the non-active side when the currency changes', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      engine.pressDigit('0');
      engine.pressDigit('0');
      // 底部为源：把下方币种换成 EUR，底部 100 不变，上方按新汇率重算
      engine.selectToCurrency('EUR');
      expect(engine.getSnapshot().output).assertEqual('100');
      expect(engine.getSnapshot().input).assertEqual('786.96');
      // 换成上方币种同样保留底部值
      engine.selectFromCurrency('USD');
      expect(engine.getSnapshot().output).assertEqual('100');
      expect(engine.getSnapshot().input).assertEqual('108.70');
    });

    it('keeps the active top value when the currency changes', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.pressDigit('1');
      engine.selectToCurrency('EUR');
      const snapshot = engine.getSnapshot();
      expect(snapshot.input).assertEqual('1');
      expect(snapshot.output).assertEqual('0.13');
    });

    it('negates and clears the active bottom amount', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      engine.pressDigit('7');
      engine.negate();
      expect(engine.getSnapshot().output).assertEqual('-7');
      engine.clearInput();
      expect(engine.getSnapshot().output).assertEqual('0');
      expect(engine.getSnapshot().input).assertEqual('0.00');
    });

    it('does not negate a formatted zero result', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.pressDigit('0');
      expect(engine.getSnapshot().output).assertEqual('0.00');
      engine.setActiveSide('to');
      engine.negate();
      expect(engine.getSnapshot().output).assertEqual('0.00');
    });

    it('recomputes from the active bottom side when rates update', 0, () => {
      const engine = new CurrencyConverterEngine();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      engine.pressDigit('0');
      // applyRates 就地更新模块级汇率表，测试结束恢复以免污染后续用例
      const original = new Map<string, number>();
      CURRENCIES.forEach((currency: CurrencyInfo) => original.set(currency.code, currency.rateToUsd));
      try {
        const rates = new Map<string, number>();
        rates.set('CNY', 10);
        rates.set('USD', 1);
        engine.applyRates(rates, '2026-11-28T00:00:00Z');
        expect(engine.getSnapshot().output).assertEqual('10');
        expect(engine.getSnapshot().input).assertEqual('100.00');
      } finally {
        CURRENCIES.forEach((currency: CurrencyInfo) => {
          const rate = original.get(currency.code);
          if (rate !== undefined) {
            currency.rateToUsd = rate;
          }
        });
      }
    });
  });
}