import { describe, it, expect } from '@ohos/hypium';
import { Rational } from '../main/ets/model/cas/Rational';

export default function casRationalTest() {
  describe('CasRational', () => {
    it('normalizes sign and reduces to lowest terms', 0, () => {
      expect(new Rational(2n, 4n).toString()).assertEqual('1/2');
      expect(new Rational(-2n, -4n).toString()).assertEqual('1/2');
      expect(new Rational(2n, -4n).toString()).assertEqual('-1/2');
      expect(new Rational(-6n, 3n).toString()).assertEqual('-2');
    });

    it('normalizes zero to 0/1', 0, () => {
      const zero = new Rational(0n, 5n);
      expect(zero.toString()).assertEqual('0');
      expect(zero.denominator.toString()).assertEqual('1');
      expect(zero.isZero()).assertTrue();
    });

    it('rejects zero denominator', 0, () => {
      let thrown = false;
      try {
        new Rational(1n, 0n);
      } catch (error) {
        thrown = true;
      }
      expect(thrown).assertTrue();
    });

    it('adds and subtracts fractions', 0, () => {
      const third = new Rational(1n, 3n);
      const sixth = new Rational(1n, 6n);
      expect(third.add(sixth).toString()).assertEqual('1/2');
      expect(third.subtract(sixth).toString()).assertEqual('1/6');
      expect(new Rational(3n, 4n).subtract(new Rational(1n, 4n)).toString()).assertEqual('1/2');
    });

    it('multiplies and divides fractions', 0, () => {
      expect(new Rational(2n, 3n).multiply(new Rational(3n, 4n)).toString()).assertEqual('1/2');
      expect(new Rational(1n, 2n).divide(new Rational(3n, 4n)).toString()).assertEqual('2/3');
    });

    it('rejects division by zero', 0, () => {
      let thrown = false;
      try {
        new Rational(1n, 2n).divide(Rational.zero());
      } catch (error) {
        thrown = true;
      }
      expect(thrown).assertTrue();
    });

    it('raises to integer powers including negative exponents', 0, () => {
      const base = new Rational(2n, 3n);
      expect(base.pow(3).toString()).assertEqual('8/27');
      expect(base.pow(-2).toString()).assertEqual('9/4');
      expect(base.pow(0).toString()).assertEqual('1');
      expect(Rational.zero().pow(0).toString()).assertEqual('1');
    });

    it('compares values exactly', 0, () => {
      expect(new Rational(1n, 3n).compare(new Rational(1n, 2n))).assertEqual(-1);
      expect(new Rational(1n, 2n).compare(new Rational(2n, 4n))).assertEqual(0);
      expect(new Rational(3n, 2n).compare(new Rational(1n, 2n))).assertEqual(1);
      expect(new Rational(2n, 4n).equals(new Rational(1n, 2n))).assertTrue();
    });

    it('supports negate, abs and reciprocal', 0, () => {
      const value = new Rational(-3n, 4n);
      expect(value.negate().toString()).assertEqual('3/4');
      expect(value.abs().toString()).assertEqual('3/4');
      expect(value.reciprocal().toString()).assertEqual('-4/3');
      expect(value.isNegative()).assertTrue();
      expect(new Rational(4n, 2n).isInteger()).assertTrue();
      expect(new Rational(1n, 2n).isInteger()).assertFalse();
    });

    it('parses integers, decimals, scientific notation and fractions', 0, () => {
      expect(Rational.fromString('3')?.toString()).assertEqual('3');
      expect(Rational.fromString('-2.5')?.toString()).assertEqual('-5/2');
      expect(Rational.fromString('1e-3')?.toString()).assertEqual('1/1000');
      expect(Rational.fromString('3/6')?.toString()).assertEqual('1/2');
      expect(Rational.fromString('.25') === null).assertTrue();
      expect(Rational.fromString('abc') === null).assertTrue();
      expect(Rational.fromString('1/0') === null).assertTrue();
    });

    it('converts to approximate double', 0, () => {
      const value = new Rational(1n, 3n).toNumber();
      expect(Math.abs(value - 1 / 3) < 1e-12).assertTrue();
    });
  });
}
