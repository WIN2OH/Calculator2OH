import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { AnalysisOptions } from '../main/ets/model/cas/Types';
import { analyzeComposite, CompositeAnalysisResult } from '../main/ets/model/cas/CompositeAnalysis';

function parse(expression: string): ExprNode {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return node;
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casCompositeAnalysisTest() {
  describe('CasCompositeAnalysis', () => {
    it('finds extrema and monotone intervals for sin(x^2)', 0, () => {
      const result: CompositeAnalysisResult | null = analyzeComposite(parse('sin(x^2)'), new AnalysisOptions());
      expect(result === null).assertFalse();
      if (result === null) {
        return;
      }
      expect(result.maxima.length > 0).assertTrue();
      expect(result.minima.length > 0).assertTrue();
      expect(result.monotone.length > 0).assertTrue();
      expect(closeTo(result.maxima[0].y, 1, 1e-4)).assertTrue();
      expect(closeTo(result.minima[0].y, -1, 1e-4)).assertTrue();
    });

    it('uses the symbolic derivative for ln(cos(x))', 0, () => {
      const result: CompositeAnalysisResult | null = analyzeComposite(parse('ln(cos(x))'), new AnalysisOptions());
      expect(result === null).assertFalse();
      if (result === null) {
        return;
      }
      expect(result.monotone.length > 0).assertTrue();
      expect(result.maxima.length > 0).assertTrue();
      expect(closeTo(result.maxima[0].y, 0, 1e-4)).assertTrue();
    });

    it('handles sqrt(1 + sin(x)) and x*sin(x)', 0, () => {
      const radical: CompositeAnalysisResult | null = analyzeComposite(parse('sqrt(1 + sin(x))'), new AnalysisOptions());
      expect(radical === null).assertFalse();
      if (radical !== null) {
        expect(radical.monotone.length > 0).assertTrue();
      }

      const product: CompositeAnalysisResult | null = analyzeComposite(parse('x*sin(x)'), new AnalysisOptions());
      expect(product === null).assertFalse();
      if (product !== null) {
        expect(product.monotone.length > 0).assertTrue();
      }
    });

    it('returns null when no uniform derivative exists', 0, () => {
      expect(analyzeComposite(parse('floor(x)'), new AnalysisOptions()) === null).assertTrue();
    });
  });
}
