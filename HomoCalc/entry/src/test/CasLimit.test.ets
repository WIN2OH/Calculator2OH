import { describe, it, expect } from '@ohos/hypium';
import {
  limitAtInfinity, limitAtPoint, LimitValue,
  LIMIT_FINITE, LIMIT_POSITIVE_INFINITY, LIMIT_NEGATIVE_INFINITY, LIMIT_UNKNOWN,
} from '../main/ets/model/cas/Limit';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { AnalysisOptions } from '../main/ets/model/cas/Types';

function parse(expression: string): ExprNode {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return node;
}

function at(expression: string, positive: boolean): LimitValue {
  return limitAtInfinity(parse(expression), positive);
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casLimitTest() {
  describe('CasLimit', () => {
    it('evaluates polynomial limits at both infinities', 0, () => {
      expect(at('x^2', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('x^2', false).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('-x', true).kind).assertEqual(LIMIT_NEGATIVE_INFINITY);
      expect(at('-x', false).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('x^3 - 2x', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('x^3 - 2x', false).kind).assertEqual(LIMIT_NEGATIVE_INFINITY);
    });

    it('evaluates rational limits from degrees and leading coefficients', 0, () => {
      const ratio = at('(x^2 + 1)/(2x^2 - 3)', true);
      expect(ratio.kind).assertEqual(LIMIT_FINITE);
      expect(closeTo(ratio.value, 0.5, 1e-12)).assertTrue();

      const zero = at('1/x', true);
      expect(zero.kind).assertEqual(LIMIT_FINITE);
      expect(zero.value).assertEqual(0);
      expect(zero.positiveApproach).assertTrue();

      const negativeZero = at('1/x', false);
      expect(negativeZero.kind).assertEqual(LIMIT_FINITE);
      expect(negativeZero.value).assertEqual(0);
      expect(negativeZero.positiveApproach).assertFalse();

      expect(at('(x^2 - 1)/(x - 2)', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('(x^2 - 1)/(x - 2)', false).kind).assertEqual(LIMIT_NEGATIVE_INFINITY);
    });

    it('evaluates elementary function limits', 0, () => {
      expect(at('exp(x)', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('exp(x)', false).kind).assertEqual(LIMIT_FINITE);

      const decay = at('exp(-x)', true);
      expect(decay.kind).assertEqual(LIMIT_FINITE);
      expect(decay.value).assertEqual(0);
      expect(decay.positiveApproach).assertTrue();

      expect(at('ln(x)', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('sqrt(x)', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('abs(x)', false).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('sin(x)', true).kind).assertEqual(LIMIT_UNKNOWN);
      expect(at('atan(x)', true).kind).assertEqual(LIMIT_FINITE);
      expect(closeTo(at('atan(x)', true).value, Math.PI / 2, 1e-12)).assertTrue();
    });

    it('evaluates common composite limits', 0, () => {
      const logisticRight = at('1/(1 + exp(-x))', true);
      expect(logisticRight.kind).assertEqual(LIMIT_FINITE);
      expect(closeTo(logisticRight.value, 1, 1e-12)).assertTrue();

      const logisticLeft = at('1/(1 + exp(-x))', false);
      expect(logisticLeft.kind).assertEqual(LIMIT_FINITE);
      expect(logisticLeft.value).assertEqual(0);

      const product = at('x*exp(-x)', true);
      expect(product.kind).assertEqual(LIMIT_FINITE);
      expect(product.value).assertEqual(0);

      expect(at('x*exp(-x)', false).kind).assertEqual(LIMIT_NEGATIVE_INFINITY);
      expect(at('ln(x)/x', true).kind).assertEqual(LIMIT_FINITE);
      expect(at('ln(x)/x', true).value).assertEqual(0);
      expect(at('x/exp(x)', true).value).assertEqual(0);
      expect(at('exp(x)/x', true).kind).assertEqual(LIMIT_POSITIVE_INFINITY);
      expect(at('sin(x)/x', true).value).assertEqual(0);
      expect(at('sin(x)/x', false).value).assertEqual(0);
      expect(at('exp(-x)*sin(x)', true).value).assertEqual(0);
    });

    it('returns unknown instead of sampling unsupported forms', 0, () => {
      expect(at('sqrt(x^2 + 1) - x', true).kind).assertEqual(LIMIT_UNKNOWN);
      expect(at('x^x', true).kind).assertEqual(LIMIT_UNKNOWN);
    });

    it('evaluates continuous finite point limits', 0, () => {
      const parabola = limitAtPoint(parse('x^2'), 2);
      expect(parabola.kind).assertEqual(LIMIT_FINITE);
      expect(parabola.value).assertEqual(4);

      const reciprocal = limitAtPoint(parse('1/x'), 0);
      expect(reciprocal.kind).assertEqual(LIMIT_UNKNOWN);

      const tangent = limitAtPoint(parse('tan(x)'), Math.PI / 2);
      expect(tangent.kind).assertEqual(LIMIT_UNKNOWN);

      const hole = limitAtPoint(parse('x/x'), 0);
      expect(hole.kind).assertEqual(LIMIT_FINITE);
      expect(hole.value).assertEqual(1);
    });

    it('publishes limit-backed horizontal asymptotes', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const logistic = provider.analyze('1/(1 + exp(-x))', new AnalysisOptions());
      expect(logistic.horizontalAsymptotes === null ? -1 : logistic.horizontalAsymptotes.length)
        .assertEqual(2);
      expect(closeTo(logistic.horizontalAsymptotes === null ? -1 : logistic.horizontalAsymptotes[0], 0, 1e-12))
        .assertTrue();
      expect(closeTo(logistic.horizontalAsymptotes === null ? -1 : logistic.horizontalAsymptotes[1], 1, 1e-12))
        .assertTrue();

      const sincLike = provider.analyze('sin(x)/x', new AnalysisOptions());
      expect(sincLike.horizontalAsymptotes === null ? -1 : sincLike.horizontalAsymptotes.length)
        .assertEqual(1);
      expect(closeTo(sincLike.horizontalAsymptotes === null ? -1 : sincLike.horizontalAsymptotes[0], 0, 1e-12))
        .assertTrue();

      const decaying = provider.analyze('x*exp(-x)', new AnalysisOptions());
      expect(decaying.horizontalAsymptotes === null ? -1 : decaying.horizontalAsymptotes.length)
        .assertEqual(1);

      const noLimit = provider.analyze('sin(x)', new AnalysisOptions());
      expect(noLimit.horizontalAsymptotes === null).assertTrue();
    });
  });
}
