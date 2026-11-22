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
  });
}
