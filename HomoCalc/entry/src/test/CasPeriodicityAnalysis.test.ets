import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { detectTrigPeriodicity } from '../main/ets/model/cas/PeriodicityAnalysis';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { AnalysisOptions } from '../main/ets/model/cas/Types';

function parse(expression: string): ExprNode {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return node;
}

function period(expression: string): string {
  const value: string | null = detectTrigPeriodicity(parse(expression));
  return value === null ? '' : value;
}

export default function casPeriodicityAnalysisTest() {
  describe('CasPeriodicityAnalysis', () => {
    it('combines sin/cos frequencies by gcd', 0, () => {
      expect(period('sin(x) + cos(x)')).assertEqual('2π');
      expect(period('sin(2x) + cos(4x)')).assertEqual('π');
      expect(period('sin(4x) + cos(8x)')).assertEqual('π/2');
      expect(period('sin(x) + sin(3x)')).assertEqual('2π');
      expect(period('sin(2x) + sin(4x)')).assertEqual('π');
    });

    it('uses product-to-sum frequencies for sin/cos products', 0, () => {
      expect(period('sin(x)*cos(x)')).assertEqual('π');
      expect(period('sin(x)*sin(2x)')).assertEqual('2π');
      expect(period('cos(2x)*cos(4x)')).assertEqual('π');
      expect(period('sin(x)^2')).assertEqual('π');
    });

    it('handles tan/cot and mixed combinations', 0, () => {
      expect(period('tan(x) + cot(x)')).assertEqual('π');
      expect(period('tan(2x) + tan(4x)')).assertEqual('π/2');
      expect(period('sin(2x) + tan(x)')).assertEqual('π');
      expect(period('sin(x) + tan(x)')).assertEqual('2π');
    });

    it('returns null for non-periodic or unsupported expressions', 0, () => {
      expect(period('sin(x) + x')).assertEqual('');
      expect(period('sin(x^2)')).assertEqual('');
      expect(period('x^2')).assertEqual('');
      expect(period('sin(x/2)')).assertEqual('');
    });

    it('inherits the inner period through composite outers', 0, () => {
      // 外层不折叠周期时，f(g(x)) 的周期等于 g 的周期
      expect(period('sin(tan(x))')).assertEqual('π');
      expect(period('cos(tan(x))')).assertEqual('π');
      expect(period('sin(tan(2x))')).assertEqual('π/2');
      expect(period('sin(sin(x))')).assertEqual('2π');
      expect(period('exp(sin(x))')).assertEqual('2π');
      expect(period('sqrt(sin(x))')).assertEqual('2π');
      expect(period('ln(cos(x))')).assertEqual('2π');
      expect(period('sin(cos(tan(x)))')).assertEqual('π');
    });

    it('publishes the combined period through the provider', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const sum = provider.analyze('sin(x) + cos(x)', new AnalysisOptions());
      expect(sum.overrides === null ? '' : sum.overrides.periodicity).assertEqual('2π');

      const product = provider.analyze('sin(x)*cos(x)', new AnalysisOptions());
      expect(product.overrides === null ? '' : product.overrides.periodicity).assertEqual('π');
    });
  });
}
