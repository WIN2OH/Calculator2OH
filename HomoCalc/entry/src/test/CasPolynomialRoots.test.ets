import { describe, it, expect } from '@ohos/hypium';
import { Rational } from '../main/ets/model/cas/Rational';
import { Polynomial } from '../main/ets/model/cas/Polynomial';
import { findRealRoots } from '../main/ets/model/cas/PolynomialRoots';

function ints(values: number[]): Polynomial {
  const coefficients: Rational[] = [];
  for (let i = 0; i < values.length; i++) {
    coefficients.push(new Rational(BigInt(values[i])));
  }
  return new Polynomial(coefficients);
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casPolynomialRootsTest() {
  describe('CasPolynomialRoots', () => {
    it('solves linear and quadratic equations', 0, () => {
      const linear = findRealRoots(ints([-4, 2]));
      expect(linear.complete).assertTrue();
      expect(linear.roots.length).assertEqual(1);
      expect(closeTo(linear.roots[0], 2, 1e-12)).assertTrue();

      const quadratic = findRealRoots(ints([-2, 0, 1]));
      expect(quadratic.complete).assertTrue();
      expect(quadratic.roots.length).assertEqual(2);
      expect(closeTo(quadratic.roots[0], -Math.sqrt(2), 1e-9)).assertTrue();
      expect(closeTo(quadratic.roots[1], Math.sqrt(2), 1e-9)).assertTrue();
    });

    it('reports no real roots for x^2 + 1', 0, () => {
      const result = findRealRoots(ints([1, 0, 1]));
      expect(result.complete).assertTrue();
      expect(result.roots.length).assertEqual(0);
    });

    it('finds a repeated root at the critical point', 0, () => {
      const result = findRealRoots(ints([1, -2, 1]));
      expect(result.complete).assertTrue();
      expect(result.roots.length).assertEqual(1);
      expect(closeTo(result.roots[0], 1, 1e-9)).assertTrue();
    });

    it('finds cubic roots including a double root', 0, () => {
      const result = findRealRoots(ints([2, -3, 0, 1]));
      expect(result.complete).assertTrue();
      expect(result.roots.length).assertEqual(2);
      expect(closeTo(result.roots[0], -2, 1e-9)).assertTrue();
      expect(closeTo(result.roots[1], 1, 1e-9)).assertTrue();
    });

    it('handles polynomials without critical points', 0, () => {
      const result = findRealRoots(ints([0, 1, 0, 1]));
      expect(result.complete).assertTrue();
      expect(result.roots.length).assertEqual(1);
      expect(closeTo(result.roots[0], 0, 1e-9)).assertTrue();
    });

    it('handles quartics with no real roots', 0, () => {
      const result = findRealRoots(ints([1, 0, 0, 0, 1]));
      expect(result.complete).assertTrue();
      expect(result.roots.length).assertEqual(0);
    });

    it('marks the zero polynomial as incomplete', 0, () => {
      const result = findRealRoots(Polynomial.zero());
      expect(result.complete).assertFalse();
    });
  });
}
