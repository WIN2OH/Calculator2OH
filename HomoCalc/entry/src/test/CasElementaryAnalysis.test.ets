import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casElementaryAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasElementaryAnalysis', () => {
    it('analyzes sqrt(x)', 0, () => {
      const data = provider.analyze('sqrt(x)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(-1)).assertFalse();
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.parity).assertEqual('neither');
      expect(data.minima.length).assertEqual(1);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes ln(x)', 0, () => {
      const data = provider.analyze('ln(x)', new AnalysisOptions());
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.domain === null ? false : data.domain.contains(1)).assertTrue();
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.xIntercepts[0]).assertEqual(1);
      expect(data.yIntercept === null).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(1);
      expect(data.verticalAsymptotes[0]).assertEqual(0);
      expect(data.parity).assertEqual('neither');
      expect(data.monotone.length).assertEqual(1);
    });

    it('analyzes exp(x)', 0, () => {
      const data = provider.analyze('exp(x)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.yIntercept === null ? 0 : data.yIntercept).assertEqual(1);
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes.length).assertEqual(1);
      expect(data.horizontalAsymptotes === null ? 1 : data.horizontalAsymptotes[0]).assertEqual(0);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes abs(x)', 0, () => {
      const data = provider.analyze('abs(x)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes shifted arguments', 0, () => {
      const root = provider.analyze('sqrt(x + 1)', new AnalysisOptions());
      expect(root.domain === null ? true : root.domain.contains(-1)).assertTrue();
      expect(root.domain === null ? false : root.domain.contains(0)).assertTrue();
      expect(root.xIntercepts.length).assertEqual(1);
      expect(root.xIntercepts[0]).assertEqual(-1);
      expect(root.yIntercept === null ? 0 : root.yIntercept).assertEqual(1);
      expect(root.minima.length).assertEqual(1);
      expect(root.minima[0].x).assertEqual(-1);

      const logarithm = provider.analyze('ln(x - 1)', new AnalysisOptions());
      expect(logarithm.domain === null ? true : logarithm.domain.contains(1)).assertFalse();
      expect(logarithm.domain === null ? false : logarithm.domain.contains(2)).assertTrue();
      expect(logarithm.xIntercepts.length).assertEqual(1);
      expect(logarithm.xIntercepts[0]).assertEqual(2);
      expect(logarithm.verticalAsymptotes.length).assertEqual(1);
      expect(logarithm.verticalAsymptotes[0]).assertEqual(1);
      expect(logarithm.yIntercept === null).assertTrue();

      const absolute = provider.analyze('abs(x - 2)', new AnalysisOptions());
      expect(absolute.xIntercepts.length).assertEqual(1);
      expect(absolute.xIntercepts[0]).assertEqual(2);
      expect(absolute.yIntercept === null ? 0 : absolute.yIntercept).assertEqual(2);
      expect(absolute.parity).assertEqual('neither');
      expect(absolute.monotone.length).assertEqual(2);
      expect(absolute.monotone[0].high).assertEqual(2);

      const exponential = provider.analyze('exp(x + 1)', new AnalysisOptions());
      expect(exponential.yIntercept === null ? 0 : exponential.yIntercept > 2.7).assertTrue();
      expect(exponential.range === null ? true : exponential.range.contains(0)).assertFalse();
      expect(exponential.range === null ? false : exponential.range.contains(1)).assertTrue();
    });
  });
}
