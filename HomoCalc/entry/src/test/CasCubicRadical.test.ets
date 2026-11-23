import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casCubicRadicalTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasCubicRadical', () => {
    it('analyzes sqrt(x^3)', 0, () => {
      const data = provider.analyze('sqrt(x^3)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(-1)).assertFalse();
      expect(data.range === null ? false : data.range.contains(2)).assertTrue();
      expect(data.range === null ? true : data.range.contains(-1)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.xIntercepts[0]).assertEqual(0);
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(0);
      expect(data.parity).assertEqual('neither');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(0);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(x^3 - x)', 0, () => {
      const data = provider.analyze('sqrt(x^3 - x)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.domain === null ? false : data.domain.contains(-0.5)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(0.5)).assertFalse();
      expect(data.domain === null ? false : data.domain.contains(2)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(3);
      expect(data.maxima.length).assertEqual(1);
      expect(data.maxima[0].x < 0).assertTrue();
      expect(data.monotone.length).assertEqual(3);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[2].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(x^3 - 3x + 2) with a double root', 0, () => {
      const data = provider.analyze('sqrt(x^3 - 3x + 2)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(2)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(-3)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.maxima.length).assertEqual(1);
      expect(Math.abs(data.maxima[0].x + 1) < 1e-9).assertTrue();
      expect(Math.abs(data.maxima[0].y - 2) < 1e-9).assertTrue();
      expect(data.monotone.length).assertEqual(3);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[2].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(-x^3 + 1)', 0, () => {
      const data = provider.analyze('sqrt(-x^3 + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.contains(-2)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes sqrt(x^4 + 1)', 0, () => {
      const data = provider.analyze('sqrt(x^4 + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(1);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(1 - x^4)', 0, () => {
      const data = provider.analyze('sqrt(1 - x^4)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(-1)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.parity).assertEqual('even');
      expect(data.maxima.length).assertEqual(1);
      expect(data.maxima[0].x).assertEqual(0);
      expect(data.maxima[0].y).assertEqual(1);
      expect(data.monotone.length).assertEqual(2);
    });

    it('analyzes sqrt(x^9)', 0, () => {
      const data = provider.analyze('sqrt(x^9)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(-1)).assertFalse();
      expect(data.range === null ? false : data.range.contains(2)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.parity).assertEqual('neither');
      expect(data.minima.length).assertEqual(1);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sqrt(x^10 + 1)', 0, () => {
      const data = provider.analyze('sqrt(x^10 + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.parity).assertEqual('even');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(1);
      expect(data.monotone.length).assertEqual(2);
    });
  });
}
