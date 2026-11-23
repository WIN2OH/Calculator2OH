import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casLogExpAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasLogExpAnalysis', () => {
    it('analyzes ln(x^2 + 1)', 0, () => {
      const data = provider.analyze('ln(x^2 + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
      expect(data.range === null ? true : data.range.contains(-1)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.xIntercepts[0]).assertEqual(0);
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(0);
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(0);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes ln(x^2 - 1)', 0, () => {
      const data = provider.analyze('ln(x^2 - 1)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.yIntercept === null).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(2);
      expect(data.parity).assertEqual('even');
      expect(data.monotone.length).assertEqual(2);
    });

    it('analyzes ln(1 - x^2)', 0, () => {
      const data = provider.analyze('ln(1 - x^2)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.xIntercepts[0]).assertEqual(0);
      expect(data.maxima.length).assertEqual(1);
      expect(data.maxima[0].x).assertEqual(0);
      expect(data.parity).assertEqual('even');
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes exp(x^2) and exp(-x^2)', 0, () => {
      const positive = provider.analyze('exp(x^2)', new AnalysisOptions());
      expect(positive.domain === null ? false : positive.domain.isAll()).assertTrue();
      expect(positive.range === null ? false : positive.range.contains(1)).assertTrue();
      expect(positive.range === null ? true : positive.range.contains(0)).assertFalse();
      expect(positive.minima.length).assertEqual(1);
      expect(positive.minima[0].x).assertEqual(0);
      expect(positive.minima[0].y).assertEqual(1);
      expect(positive.parity).assertEqual('even');

      const negative = provider.analyze('exp(-x^2)', new AnalysisOptions());
      expect(negative.range === null ? false : negative.range.contains(1)).assertTrue();
      expect(negative.range === null ? true : negative.range.contains(0)).assertFalse();
      expect(negative.maxima.length).assertEqual(1);
      expect(negative.maxima[0].x).assertEqual(0);
      expect(negative.horizontalAsymptotes === null ? 0 : negative.horizontalAsymptotes.length)
        .assertEqual(1);
      expect(negative.horizontalAsymptotes === null ? 1 : negative.horizontalAsymptotes[0])
        .assertEqual(0);
      expect(negative.parity).assertEqual('even');
    });

    it('analyzes log(x^2 + 1)', 0, () => {
      const data = provider.analyze('log(x^2 + 1)', new AnalysisOptions());
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(0);
      expect(data.range === null ? false : data.range.contains(0)).assertTrue();
    });
  });
}
