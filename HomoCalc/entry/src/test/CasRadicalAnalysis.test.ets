import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casRadicalAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasRadicalAnalysis', () => {
    it('analyzes sqrt(x^2 + 1)', 0, () => {
      const data = provider.analyze('sqrt(x^2 + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.yIntercept === null ? 0 : data.yIntercept).assertEqual(1);
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(1);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(x^2 - 1)', 0, () => {
      const data = provider.analyze('sqrt(x^2 - 1)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.domain === null ? false : data.domain.contains(-2)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.domain === null ? false : data.domain.contains(2)).assertTrue();
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.overrides === null ? null : data.overrides.xIntercepts)
        .assertEqual(['x = −1', 'x = 1']);
      expect(data.yIntercept === null).assertTrue();
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(2);
      expect(data.monotone.length).assertEqual(2);
    });

    it('analyzes sqrt(1 - x^2)', 0, () => {
      const data = provider.analyze('sqrt(1 - x^2)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.yIntercept === null ? 0 : data.yIntercept).assertEqual(1);
      expect(data.maxima.length).assertEqual(1);
      expect(data.maxima[0].x).assertEqual(0);
      expect(data.maxima[0].y).assertEqual(1);
      expect(data.minima.length).assertEqual(2);
      expect(data.parity).assertEqual('even');
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('reports empty domain for sqrt(-x^2 - 1)', 0, () => {
      const data = provider.analyze('sqrt(-x^2 - 1)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(0);
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.parity).assertEqual('neither');
      expect(data.overrides === null ? false : data.overrides.xIntercepts !== null).assertTrue();
    });

    it('analyzes sqrt(x^2 + 2x + 2)', 0, () => {
      const data = provider.analyze('sqrt(x^2 + 2x + 2)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(-1);
      expect(data.minima[0].y).assertEqual(1);
      expect(data.parity).assertEqual('neither');
      expect(data.yIntercept === null ? 0 : Math.abs(data.yIntercept - Math.sqrt(2)) < 1e-9)
        .assertTrue();
    });
  });
}
