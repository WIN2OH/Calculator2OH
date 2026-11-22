import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_CONSTANT, MONOTONE_INCREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casSimplifierTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasSimplifier', () => {
    it('folds constant arithmetic and functions exactly', 0, () => {
      const arithmetic = provider.analyze('2 + 3*4', new AnalysisOptions());
      expect(arithmetic.range === null ? false : arithmetic.range.contains(14)).assertTrue();
      expect(closeTo(arithmetic.yIntercept === null ? 0 : arithmetic.yIntercept, 14, 1e-12)).assertTrue();
      const squareRoot = provider.analyze('sqrt(4)', new AnalysisOptions());
      expect(squareRoot.range === null ? false : squareRoot.range.contains(2)).assertTrue();
      const absolute = provider.analyze('abs(-3)', new AnalysisOptions());
      expect(absolute.range === null ? false : absolute.range.contains(3)).assertTrue();
    });

    it('recognizes sin^2 + cos^2 as the constant one', 0, () => {
      const data = provider.analyze('sin(x)^2 + cos(x)^2', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.range === null ? -1 : data.range.intervalCount()).assertEqual(1);
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_CONSTANT);
    });

    it('combines like polynomial terms to a constant', 0, () => {
      const data = provider.analyze('(x + 1)^2 - x^2 - 2x', new AnalysisOptions());
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.parity).assertEqual('even');
    });

    it('combines like terms with non-constant coefficients', 0, () => {
      const data = provider.analyze('2x + 3x', new AnalysisOptions());
      expect(data.xIntercepts.length).assertEqual(1);
      expect(Math.abs(data.xIntercepts[0]) <= 1e-9).assertTrue();
      expect(data.parity).assertEqual('odd');
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
    });

    it('applies safe function identities only', 0, () => {
      const logarithm = provider.analyze('ln(exp(x))', new AnalysisOptions());
      expect(logarithm.domain === null ? false : logarithm.domain.isAll()).assertTrue();
      expect(logarithm.xIntercepts.length).assertEqual(1);
      expect(Math.abs(logarithm.xIntercepts[0]) <= 1e-9).assertTrue();
      expect(logarithm.parity).assertEqual('odd');
      expect(logarithm.monotone.length).assertEqual(1);
      expect(logarithm.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      const absolute = provider.analyze('sqrt(x^2)', new AnalysisOptions());
      expect(absolute.domain === null ? false : absolute.domain.isAll()).assertTrue();
      expect(absolute.xIntercepts.length).assertEqual(1);
    });

    it('never cancels fractions that would shrink the domain', 0, () => {
      const data = provider.analyze('x/x', new AnalysisOptions());
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].low > data.monotone[1].low).assertTrue();
    });

    it('keeps neutral elements without changing the function', 0, () => {
      const data = provider.analyze('x*1 + 0', new AnalysisOptions());
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.parity).assertEqual('odd');
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
    });
  });
}
