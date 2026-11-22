import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import {
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
} from '../main/ets/model/cas/Types';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casDerivativeAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasDerivativeAnalysis', () => {
    it('finds the minimum, monotonicity and range of a parabola', 0, () => {
      const data = provider.analyze('x^2 - 2', new AnalysisOptions());
      expect(data.minima.length).assertEqual(1);
      expect(closeTo(data.minima[0].x, 0, 1e-9)).assertTrue();
      expect(closeTo(data.minima[0].y, -2, 1e-9)).assertTrue();
      expect(data.maxima.length).assertEqual(0);
      expect(data.inflections.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.range === null ? true : data.range.toString()).assertEqual('[-2, ∞)');
    });

    it('merges monotone intervals and detects the inflection of x^3', 0, () => {
      const data = provider.analyze('x^3', new AnalysisOptions());
      expect(data.minima.length).assertEqual(0);
      expect(data.maxima.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.inflections.length).assertEqual(1);
      expect(closeTo(data.inflections[0].x, 0, 1e-9)).assertTrue();
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
    });

    it('analyzes a quartic with two minima and two inflections', 0, () => {
      const data = provider.analyze('x^4 - 2x^2', new AnalysisOptions());
      expect(data.minima.length).assertEqual(2);
      expect(data.maxima.length).assertEqual(1);
      expect(closeTo(data.maxima[0].x, 0, 1e-6)).assertTrue();
      expect(closeTo(data.maxima[0].y, 0, 1e-6)).assertTrue();
      expect(data.inflections.length).assertEqual(2);
      expect(data.monotone.length).assertEqual(4);
      expect(data.range === null ? true : data.range.toString()).assertEqual('[-1, ∞)');
    });

    it('reports decreasing branches and no extrema for 1/x', 0, () => {
      const data = provider.analyze('1/x', new AnalysisOptions());
      expect(data.minima.length).assertEqual(0);
      expect(data.maxima.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.range === null).assertTrue();
    });

    it('excludes poles from extrema candidates', 0, () => {
      const data = provider.analyze('(x^2 - 1)/(x - 2)', new AnalysisOptions());
      for (let i = 0; i < data.minima.length; i++) {
        expect(closeTo(data.minima[i].x, 2, 1e-6)).assertFalse();
      }
      for (let i = 0; i < data.maxima.length; i++) {
        expect(closeTo(data.maxima[i].x, 2, 1e-6)).assertFalse();
      }
      expect(data.monotone.length > 0).assertTrue();
    });
  });
}
