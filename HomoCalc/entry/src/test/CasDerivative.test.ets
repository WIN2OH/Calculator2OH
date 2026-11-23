import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { CasEvaluator } from '../main/ets/model/cas/Evaluator';
import { differentiate } from '../main/ets/model/cas/Derivative';

function parse(expression: string): ExprNode {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return node;
}

function derivativeAt(expression: string, x: number): number {
  const derivative: ExprNode | null = differentiate(parse(expression));
  if (derivative === null) {
    return NaN;
  }
  return new CasEvaluator().evaluateAt(derivative, x);
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casDerivativeTest() {
  describe('CasDerivative', () => {
    it('differentiates polynomials and quotients', 0, () => {
      expect(closeTo(derivativeAt('x^3', 2), 12, 1e-12)).assertTrue();
      expect(closeTo(derivativeAt('(x^2 + 1)/(x - 1)', 2), -1, 1e-9)).assertTrue();
    });

    it('differentiates chain-rule composites', 0, () => {
      expect(closeTo(derivativeAt('sin(x^2)', 1), 2 * Math.cos(1), 1e-9)).assertTrue();
      expect(closeTo(derivativeAt('ln(cos(x))', 0.3), -Math.tan(0.3), 1e-9)).assertTrue();
      expect(closeTo(derivativeAt('sqrt(1 + sin(x))', 0), 0.5, 1e-9)).assertTrue();
      expect(closeTo(derivativeAt('exp(-x^2)', 1), -2 / Math.E, 1e-9)).assertTrue();
    });

    it('differentiates products and inverse functions', 0, () => {
      expect(closeTo(derivativeAt('x*sin(x)', 1), Math.sin(1) + Math.cos(1), 1e-9)).assertTrue();
      expect(closeTo(derivativeAt('atan(x)', 1), 0.5, 1e-12)).assertTrue();
      expect(closeTo(derivativeAt('asin(x)', 0.5), 1 / Math.sqrt(0.75), 1e-9)).assertTrue();
    });

    it('returns null for piecewise functions without a uniform derivative', 0, () => {
      expect(differentiate(parse('floor(x)')) === null).assertTrue();
      expect(differentiate(parse('sign(x)')) === null).assertTrue();
    });
  });
}
