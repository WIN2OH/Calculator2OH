import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_DECREASING, MONOTONE_INCREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casAffineParameterTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasAffineParameter', () => {
    it('analyzes sqrt(kx+c) with both slopes', 0, () => {
      const increasing = provider.analyze('sqrt(2x + 1)', new AnalysisOptions());
      expect(increasing.domain === null ? false : increasing.domain.contains(-0.5)).assertTrue();
      expect(increasing.domain === null ? true : increasing.domain.contains(-0.6)).assertFalse();
      expect(closeTo(increasing.xIntercepts[0], -0.5, 1e-12)).assertTrue();
      expect(closeTo(increasing.yIntercept === null ? -1 : increasing.yIntercept, 1, 1e-12)).assertTrue();
      expect(increasing.monotone[0].direction).assertEqual(MONOTONE_INCREASING);

      const decreasing = provider.analyze('sqrt(1 - 2x)', new AnalysisOptions());
      expect(decreasing.domain === null ? false : decreasing.domain.contains(0.5)).assertTrue();
      expect(decreasing.domain === null ? true : decreasing.domain.contains(0.6)).assertFalse();
      expect(closeTo(decreasing.xIntercepts[0], 0.5, 1e-12)).assertTrue();
      expect(decreasing.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(closeTo(decreasing.minima[0].x, 0.5, 1e-12)).assertTrue();
    });

    it('analyzes ln/log with scaling and reflection', 0, () => {
      const logarithmic = provider.analyze('ln(2x - 1)', new AnalysisOptions());
      expect(logarithmic.domain === null ? true : logarithmic.domain.contains(0.5)).assertFalse();
      expect(logarithmic.domain === null ? false : logarithmic.domain.contains(0.6)).assertTrue();
      expect(closeTo(logarithmic.xIntercepts[0], 1, 1e-12)).assertTrue();
      expect(closeTo(logarithmic.verticalAsymptotes[0], 0.5, 1e-12)).assertTrue();
      expect(logarithmic.yIntercept === null).assertTrue();

      const reflected = provider.analyze('ln(1 - x)', new AnalysisOptions());
      expect(reflected.domain === null ? true : reflected.domain.contains(1)).assertFalse();
      expect(reflected.domain === null ? false : reflected.domain.contains(0.9)).assertTrue();
      expect(closeTo(reflected.xIntercepts[0], 0, 1e-12)).assertTrue();
      expect(closeTo(reflected.verticalAsymptotes[0], 1, 1e-12)).assertTrue();
      expect(reflected.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes exp and abs with scaling', 0, () => {
      const exponential = provider.analyze('exp(-2x + 1)', new AnalysisOptions());
      expect(closeTo(exponential.yIntercept === null ? -1 : exponential.yIntercept, Math.E, 1e-9)).assertTrue();
      expect(exponential.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(exponential.horizontalAsymptotes === null ? -1 : exponential.horizontalAsymptotes[0])
        .assertEqual(0);

      const absolute = provider.analyze('abs(2x - 4)', new AnalysisOptions());
      expect(closeTo(absolute.xIntercepts[0], 2, 1e-12)).assertTrue();
      expect(closeTo(absolute.minima[0].x, 2, 1e-12)).assertTrue();
      expect(closeTo(absolute.yIntercept === null ? -1 : absolute.yIntercept, 4, 1e-12)).assertTrue();
    });

    it('maps inverse-function domains and extrema under kx+c', 0, () => {
      const arcsine = provider.analyze('asin(2x)', new AnalysisOptions());
      expect(arcsine.domain === null ? false : arcsine.domain.contains(0.5)).assertTrue();
      expect(arcsine.domain === null ? true : arcsine.domain.contains(0.6)).assertFalse();
      expect(closeTo(arcsine.maxima[0].x, 0.5, 1e-12)).assertTrue();
      expect(closeTo(arcsine.maxima[0].y, Math.PI / 2, 1e-9)).assertTrue();
      expect(arcsine.monotone[0].direction).assertEqual(MONOTONE_INCREASING);

      const reflected = provider.analyze('asin(-x)', new AnalysisOptions());
      expect(reflected.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(closeTo(reflected.maxima[0].x, -1, 1e-9)).assertTrue();

      const hyperbolic = provider.analyze('acosh(2x)', new AnalysisOptions());
      expect(hyperbolic.domain === null ? false : hyperbolic.domain.contains(0.5)).assertTrue();
      expect(hyperbolic.domain === null ? true : hyperbolic.domain.contains(0.4)).assertFalse();
      expect(closeTo(hyperbolic.xIntercepts[0], 0.5, 1e-12)).assertTrue();
    });
  });
}
