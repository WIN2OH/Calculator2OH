import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casHighDegreeLogExpTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasHighDegreeLogExp', () => {
    it('analyzes ln of a cubic polynomial', 0, () => {
      const data = provider.analyze('ln(x^3 + 1)', new AnalysisOptions());
      expect(data.domain === null ? true : data.domain.contains(-1)).assertFalse();
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(closeTo(data.xIntercepts[0], 0, 1e-9)).assertTrue();
      expect(closeTo(data.verticalAsymptotes[0], -1, 1e-9)).assertTrue();
      expect(closeTo(data.yIntercept === null ? -1 : data.yIntercept, 0, 1e-9)).assertTrue();
    });

    it('analyzes ln of a quartic with bounded domain', 0, () => {
      const data = provider.analyze('ln(1 - x^4)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(1)).assertFalse();
      expect(data.verticalAsymptotes.length).assertEqual(2);
      expect(closeTo(data.verticalAsymptotes[0], -1, 1e-9)).assertTrue();
      expect(closeTo(data.verticalAsymptotes[1], 1, 1e-9)).assertTrue();
      expect(data.maxima.length).assertEqual(1);
      expect(closeTo(data.maxima[0].y, 0, 1e-9)).assertTrue();
    });

    it('analyzes exp of a cubic with local extrema', 0, () => {
      const data = provider.analyze('exp(x^3 - 3x)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes[0]).assertEqual(0);
      expect(data.minima.length).assertEqual(1);
      expect(data.maxima.length).assertEqual(1);
      expect(closeTo(data.minima[0].x, 1, 1e-6)).assertTrue();
      expect(closeTo(data.maxima[0].x, -1, 1e-6)).assertTrue();
      expect(closeTo(data.minima[0].y, Math.exp(-2), 1e-6)).assertTrue();
      expect(closeTo(data.maxima[0].y, Math.exp(2), 1e-6)).assertTrue();
    });

    it('analyzes exp of an even quartic', 0, () => {
      const positive = provider.analyze('exp(x^4 + 1)', new AnalysisOptions());
      expect(positive.minima.length).assertEqual(1);
      expect(closeTo(positive.minima[0].y, Math.E, 1e-9)).assertTrue();
      expect(positive.horizontalAsymptotes === null ? -1 : positive.horizontalAsymptotes.length)
        .assertEqual(0);

      const negative = provider.analyze('exp(-x^4 + 1)', new AnalysisOptions());
      expect(negative.maxima.length).assertEqual(1);
      expect(closeTo(negative.maxima[0].y, Math.E, 1e-9)).assertTrue();
      expect(negative.horizontalAsymptotes === null ? -1 : negative.horizontalAsymptotes[0])
        .assertEqual(0);
    });

    it('keeps monotone direction across high-degree arguments', 0, () => {
      const data = provider.analyze('ln(x^3)', new AnalysisOptions());
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.monotone.length > 0).assertTrue();
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });
  });
}
