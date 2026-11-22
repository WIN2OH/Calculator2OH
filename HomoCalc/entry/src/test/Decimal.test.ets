import { describe, it, expect } from '@ohos/hypium';
import { Decimal } from '../main/ets/model/Decimal';

function literal(text: string): Decimal {
  const value: Decimal | null = Decimal.fromString(text);
  if (value === null) {
    throw new Error('invalid decimal literal: ' + text);
  }
  return value;
}

function display(text: string): string {
  return literal(text).toDisplayString(15);
}

export default function decimalTest() {
  describe('Decimal', () => {
    it('parses and formats decimal literals', 0, () => {
      expect(display('0.1')).assertEqual('0.1');
      expect(display('-12.34')).assertEqual('-12.34');
      expect(display('1.5e3')).assertEqual('1500');
      expect(display('1.5e-3')).assertEqual('0.0015');
      expect(display('007')).assertEqual('7');
      expect(display('0.2500')).assertEqual('0.25');
      expect(Decimal.fromString('abc')).assertNull();
      expect(Decimal.fromString('')).assertNull();
    });

    it('adds without IEEE754 tails', 0, () => {
      expect(Decimal.add(literal('0.1'), literal('0.2')).toDisplayString(15)).assertEqual('0.3');
      expect(Decimal.subtract(literal('0.3'), literal('0.1')).toDisplayString(15)).assertEqual('0.2');
      expect(Decimal.add(literal('2.675'), literal('0.005')).toDisplayString(15)).assertEqual('2.68');
    });

    it('multiplies exactly', 0, () => {
      expect(Decimal.multiply(literal('1.1'), literal('1.1')).toDisplayString(15)).assertEqual('1.21');
      expect(Decimal.multiply(literal('1.005'), literal('100')).toDisplayString(15)).assertEqual('100.5');
      expect(Decimal.multiply(literal('4.35'), literal('100')).toDisplayString(15)).assertEqual('435');
    });

    it('divides with 34 significant digits', 0, () => {
      const third: Decimal | null = Decimal.divide(literal('1'), literal('3'));
      expect(third === null ? '' : third.toDisplayString(15)).assertEqual('0.333333333333333');
      expect(third === null ? 0 : third.toInternalString().length).assertEqual(36);
      const quarter: Decimal | null = Decimal.divide(literal('1'), literal('4'));
      expect(quarter === null ? '' : quarter.toDisplayString(15)).assertEqual('0.25');
      const seventh: Decimal | null = Decimal.divide(literal('22'), literal('7'));
      expect(seventh === null ? '' : seventh.toDisplayString(15)).assertEqual('3.14285714285714');
      expect(Decimal.divide(literal('1'), literal('0'))).assertNull();
    });

    it('keeps chained results exact', 0, () => {
      const third: Decimal | null = Decimal.divide(literal('1'), literal('3'));
      const back: Decimal | null = third === null ? null : Decimal.multiply(third, literal('3'));
      expect(back === null ? '' : back.toDisplayString(15)).assertEqual('1');
      let sum: Decimal = Decimal.zero();
      for (let i = 0; i < 10; i++) sum = Decimal.add(sum, literal('0.1'));
      expect(sum.toDisplayString(15)).assertEqual('1');
    });

    it('keeps big integers exact', 0, () => {
      const sum: Decimal = Decimal.add(literal('999999999999999999'), literal('1'));
      expect(sum.toInternalString()).assertEqual('1000000000000000000');
      expect(sum.toDisplayString(15)).assertEqual('1e+18');
      expect(Decimal.multiply(literal('123456789012345'), literal('1000')).toInternalString())
        .assertEqual('123456789012345000');
    });

    it('handles negative values', 0, () => {
      expect(Decimal.add(literal('-1.5'), literal('1.5')).toDisplayString(15)).assertEqual('0');
      expect(Decimal.subtract(literal('-1.5'), literal('-2.5')).toDisplayString(15)).assertEqual('1');
      expect(Decimal.multiply(literal('-2.5'), literal('4')).toDisplayString(15)).assertEqual('-10');
      const quotient: Decimal | null = Decimal.divide(literal('-10'), literal('4'));
      expect(quotient === null ? '' : quotient.toDisplayString(15)).assertEqual('-2.5');
    });

    it('switches to scientific notation outside the readable range', 0, () => {
      expect(display('0.00000000001')).assertEqual('1e-11');
      expect(display('0.0000001')).assertEqual('1e-7');
      expect(display('0.000001')).assertEqual('0.000001');
      expect(display('10000000000000000')).assertEqual('1e+16');
      expect(display('999999999999999')).assertEqual('999999999999999');
    });

    it('rounds to 15 significant digits on display', 0, () => {
      expect(display('1.23456789012345678')).assertEqual('1.23456789012346');
      expect(Decimal.zero().toDisplayString(15)).assertEqual('0');
      expect(Decimal.add(literal('0.1'), literal('-0.1')).toDisplayString(15)).assertEqual('0');
    });

    it('compares numeric values', 0, () => {
      expect(literal('1').compareTo(literal('2'))).assertEqual(-1);
      expect(literal('1.50').compareTo(literal('1.5'))).assertEqual(0);
      expect(literal('-3').compareTo(literal('-2'))).assertEqual(-1);
      expect(literal('0').compareTo(literal('-0.0'))).assertEqual(0);
    });
  });
}
