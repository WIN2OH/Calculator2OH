import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casTrigAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasTrigAnalysis', () => {
    it('analyzes sin(x) with periodic zeros, extrema and period', 0, () => {
      const data = provider.analyze('sin(x)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.range === null ? true : data.range.contains(1)).assertTrue();
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2πn₁ + 3π/2, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁ + π/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? '' : overrides.inflections[0])
        .assertEqual('(πn₁, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(2);
      expect(overrides === null || overrides.monotoneRows === null ? '' : overrides.monotoneRows[0].direction)
        .assertEqual(MONOTONE_DECREASING);
      expect(overrides === null || overrides.monotoneRows === null ? '' : overrides.monotoneRows[1].direction)
        .assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes cos(x) as an even function', 0, () => {
      const data = provider.analyze('cos(x)', new AnalysisOptions());
      expect(data.parity).assertEqual('even');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π/2 + πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
    });

    it('analyzes tan(x) with periodic exclusions and vertical asymptotes', 0, () => {
      const data = provider.analyze('tan(x)', new AnalysisOptions());
      expect(data.domain === null).assertTrue();
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ π/2 + πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π/2 + πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(1);
    });

    it('analyzes sin(2x) with a scaled period', 0, () => {
      const data = provider.analyze('sin(2x)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/4, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4, 1), n₁ ∈ ℤ');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(2);
    });

    it('analyzes cos(2x) and tan(2x)', 0, () => {
      const cosine = provider.analyze('cos(2x)', new AnalysisOptions());
      const cosineOverrides = cosine.overrides;
      expect(cosineOverrides === null ? '' : cosineOverrides.periodicity).assertEqual('π');
      expect(cosineOverrides === null ? '' : cosineOverrides.maxima === null ? ''
        : cosineOverrides.maxima[0]).assertEqual('(πn₁, 1), n₁ ∈ ℤ');
      expect(cosineOverrides === null ? '' : cosineOverrides.xIntercepts === null ? ''
        : cosineOverrides.xIntercepts[0]).assertEqual('x = π(2n₁ + 1)/4, n₁ ∈ ℤ');

      const tangent = provider.analyze('tan(2x)', new AnalysisOptions());
      const tangentOverrides = tangent.overrides;
      expect(tangentOverrides === null ? '' : tangentOverrides.periodicity).assertEqual('π/2');
      expect(tangentOverrides === null ? '' : tangentOverrides.domain)
        .assertEqual('x ≠ π(2n₁ + 1)/4, n₁ ∈ ℤ');
      expect(tangentOverrides === null ? '' : tangentOverrides.verticalAsymptotes === null ? ''
        : tangentOverrides.verticalAsymptotes[0]).assertEqual('x = π(2n₁ + 1)/4, n₁ ∈ ℤ');
    });

    it('does not apply trig analysis in degree mode', 0, () => {
      const options = new AnalysisOptions();
      options.trigUnit = 'deg';
      const data = provider.analyze('sin(x)', options);
      expect(data.overrides === null).assertTrue();
      expect(data.xIntercepts.length > 0).assertTrue();
    });
  });
}
