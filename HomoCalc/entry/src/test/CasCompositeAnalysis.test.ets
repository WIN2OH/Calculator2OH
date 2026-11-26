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

    it('locates composite inflections from the second derivative', 0, () => {
      // sin(sin(x)) 的拐点满足 f''=0，可证明只有 x = kπ：二阶导二分应给出这些根，
      // 而不是数值采样在窗口里的任意代表点
      const result: CompositeAnalysisResult | null = analyzeComposite(parse('sin(sin(x))'),
        new AnalysisOptions());
      expect(result === null).assertFalse();
      if (result === null) {
        return;
      }
      expect(result.inflectionsComputed).assertTrue();
      expect(result.inflections.length > 0).assertTrue();
      for (let i = 0; i < result.inflections.length; i++) {
        expect(closeTo(Math.sin(result.inflections[i].x), 0, 1e-5)).assertTrue();
        expect(closeTo(result.inflections[i].y, 0, 1e-5)).assertTrue();
      }

      // sin(tan(x)) 的拐点不是 π 分数（tan(u)=2u 型），但二阶导仍能给出精确数值根
      const nested: CompositeAnalysisResult | null = analyzeComposite(parse('sin(tan(x))'),
        new AnalysisOptions());
      expect(nested === null).assertFalse();
      if (nested !== null) {
        expect(nested.inflectionsComputed).assertTrue();
        expect(nested.inflections.length > 0).assertTrue();
      }
    });

    it('returns null when no uniform derivative exists', 0, () => {
      expect(analyzeComposite(parse('floor(x)'), new AnalysisOptions()) === null).assertTrue();
    });
  });
}
