import { describe, it, expect } from '@ohos/hypium';
import { Decimal } from '../main/ets/model/Decimal';
import {
  EXACT_SIGNIFICANT_DIGITS,
  APPROXIMATE_SIGNIFICANT_DIGITS,
  formatExact,
  formatNumber,
  formatApproximate,
} from '../main/ets/model/cas/Format';

function dec(text: string): Decimal {
  const value: Decimal | null = Decimal.fromString(text);
  if (value === null) throw new Error('invalid decimal: ' + text);
  return value;
}

function oneThird(): Decimal {
  const value: Decimal | null = Decimal.divide(Decimal.one(), dec('3'));
  if (value === null) throw new Error('division failed');
  return value;
}

export default function casFormatTest() {
  describe('CasFormat', () => {
    it('exposes the calculator display precisions', 0, () => {
      expect(EXACT_SIGNIFICANT_DIGITS).assertEqual(15);
      expect(APPROXIMATE_SIGNIFICANT_DIGITS).assertEqual(6);
    });

    it('formats exact decimals with 15 significant digits', 0, () => {
      expect(formatExact(dec('1.2300'))).assertEqual('1.23');
      expect(formatExact(Decimal.zero())).assertEqual('0');
      expect(formatExact(dec('-0.000'))).assertEqual('0');
      expect(formatExact(oneThird())).assertEqual('0.333333333333333');
    });

    it('forces scientific notation for the F-E mode', 0, () => {
      expect(formatExact(dec('1234'), true)).assertEqual('1.234e+3');
      expect(formatExact(dec('-0.5'), true)).assertEqual('-5e-1');
    });

    it('uses the Decimal fixed/exponential thresholds', 0, () => {
      expect(formatExact(dec('0.000001'))).assertEqual('0.000001');
      expect(formatExact(dec('0.0000001'))).assertEqual('1e-7');
      expect(formatExact(dec('999999999999999'))).assertEqual('999999999999999');
      expect(formatExact(dec('1000000000000000'))).assertEqual('1e+15');
    });

    it('formats approximate values with 6 significant digits', 0, () => {
      expect(formatApproximate(Math.PI)).assertEqual('3.14159');
      expect(formatApproximate(1 / 3)).assertEqual('0.333333');
      expect(formatApproximate(2 / 3)).assertEqual('0.666667');
      expect(formatApproximate(-2.5)).assertEqual('-2.5');
      expect(formatApproximate(1234567.89)).assertEqual('1234570');
      expect(formatApproximate(0.0001234567)).assertEqual('0.000123457');
    });

    it('honours an explicit significant-digit count', 0, () => {
      expect(formatNumber(1 / 3, 3)).assertEqual('0.333');
      expect(formatNumber(1 / 3, 15)).assertEqual('0.333333333333333');
    });

    it('returns an empty string for non-finite values and zero for negative zero', 0, () => {
      expect(formatApproximate(Number.NaN)).assertEqual('');
      expect(formatApproximate(Number.POSITIVE_INFINITY)).assertEqual('');
      expect(formatApproximate(Number.NEGATIVE_INFINITY)).assertEqual('');
      expect(formatApproximate(-0)).assertEqual('0');
    });
  });
}
