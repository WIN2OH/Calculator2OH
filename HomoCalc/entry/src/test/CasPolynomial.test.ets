import { describe, it, expect } from '@ohos/hypium';
import { Rational } from '../main/ets/model/cas/Rational';
import { Polynomial } from '../main/ets/model/cas/Polynomial';

function ints(values: number[]): Polynomial {
  const coefficients: Rational[] = [];
  for (let i = 0; i < values.length; i++) {
    coefficients.push(new Rational(BigInt(values[i])));
  }
  return new Polynomial(coefficients);
}

export default function casPolynomialTest() {
  describe('CasPolynomial', () => {
    it('trims leading zeros and reports degree', 0, () => {
      const polynomial = ints([1, 2, 0, 0]);
      expect(polynomial.degree()).assertEqual(1);
      expect(polynomial.coefficient(1).toString()).assertEqual('2');
      expect(Polynomial.zero().degree()).assertEqual(-1);
    });

    it('adds and subtracts term by term', 0, () => {
      const sum = ints([1, 2, 1]).add(ints([-1, 0, 1]));
      expect(sum.toString()).assertEqual('2x^2 + 2x');
      const difference = ints([1, 2, 1]).subtract(ints([1, 0, 1]));
      expect(difference.coefficient(1).toString()).assertEqual('2');
      expect(difference.degree()).assertEqual(1);
    });

    it('multiplies and powers polynomials', 0, () => {
      const product = ints([1, 1]).multiply(ints([-1, 1]));
      expect(product.toString()).assertEqual('x^2 - 1');
      const cube = ints([1, 1]).pow(3);
      expect(cube.coefficient(0).toString()).assertEqual('1');
      expect(cube.coefficient(1).toString()).assertEqual('3');
      expect(cube.coefficient(2).toString()).assertEqual('3');
      expect(cube.coefficient(3).toString()).assertEqual('1');
    });

    it('computes derivatives exactly', 0, () => {
      const derivative = ints([2, -3, 0, 1]).derivative();
      expect(derivative.toString()).assertEqual('3x^2 - 3');
    });

    it('evaluates at rational points', 0, () => {
      const polynomial = ints([-2, 0, 1]);
      expect(polynomial.evaluate(new Rational(3n)).toString()).assertEqual('7');
      expect(polynomial.evaluate(new Rational(1n, 2n)).toString()).assertEqual('-7/4');
    });

    it('divides with remainder and finds the gcd', 0, () => {
      const division = ints([-1, 0, 1]).divideWithRemainder(ints([-1, 1]));
      expect(division.quotient.toString()).assertEqual('x + 1');
      expect(division.remainder.isZero()).assertTrue();
      expect(Polynomial.gcd(ints([-1, 0, 1]), ints([-1, 1])).toString()).assertEqual('x - 1');
    });

    it('keeps monic normalization stable', 0, () => {
      expect(ints([4, 2]).monic().toString()).assertEqual('x + 2');
      expect(Polynomial.gcd(Polynomial.zero(), ints([-1, 1])).toString()).assertEqual('x - 1');
    });
  });
}
