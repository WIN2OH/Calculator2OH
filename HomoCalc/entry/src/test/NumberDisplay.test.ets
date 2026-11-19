import { describe, it, expect } from '@ohos/hypium';
import { groupDecimalDigits } from '../main/ets/model/NumberDisplay';
import { CalculatorEngine } from '../main/ets/model/CalculatorEngine';
import { UnitConverterEngine } from '../main/ets/model/UnitConverterEngine';

export default function numberDisplayTest() {
  describe('NumberDisplay', () => {
    it('groups integer digits without changing the original text', 0, () => {
      expect(groupDecimalDigits('123')).assertEqual('123');
      expect(groupDecimalDigits('1234')).assertEqual('1,234');
      expect(groupDecimalDigits('-1234567890')).assertEqual('-1,234,567,890');
      expect(groupDecimalDigits('18446744073709551615')).assertEqual('18,446,744,073,709,551,615');
      expect(groupDecimalDigits('0001234')).assertEqual('0,001,234');
    });

    it('preserves decimal digits, trailing point and exponent', 0, () => {
      expect(groupDecimalDigits('1234.')).assertEqual('1,234.');
      expect(groupDecimalDigits('-1234.0500')).assertEqual('-1,234.0500');
      expect(groupDecimalDigits('1234.500e+1234')).assertEqual('1,234.500e+1234');
      expect(groupDecimalDigits('1e-1000')).assertEqual('1e-1000');
    });

    it('leaves errors, expressions and formatted values unchanged', 0, () => {
      expect(groupDecimalDigits('ERR_INVALID_INPUT')).assertEqual('ERR_INVALID_INPUT');
      expect(groupDecimalDigits('1234 + 5678')).assertEqual('1234 + 5678');
      expect(groupDecimalDigits('1,234')).assertEqual('1,234');
      expect(groupDecimalDigits('')).assertEqual('');
      expect(groupDecimalDigits('-')).assertEqual('-');
    });

    it('keeps calculator editing and arithmetic independent of display grouping', 0, () => {
      const engine = new CalculatorEngine();
      '1234'.split('').forEach((digit: string) => engine.press(digit));
      expect(groupDecimalDigits(engine.getSnapshot().display)).assertEqual('1,234');
      engine.press('⌫');
      expect(engine.getSnapshot().display).assertEqual('123');
      engine.press('+');
      engine.press('1');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('124');
    });

    it('keeps converter editing independent of display grouping', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      '1234'.split('').forEach((digit: string) => engine.pressDigit(digit));
      expect(groupDecimalDigits(engine.getSnapshot().input)).assertEqual('1,234');
      engine.backspace();
      expect(engine.getSnapshot().input).assertEqual('123');
    });
  });
}
