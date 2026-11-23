import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
  PARITY_EVEN,
  PARITY_NEITHER,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function overrideDomain(data: ReturnType<SymbolicAnalysisProvider['analyze']>): string {
  return data.overrides === null ? '' : data.overrides.domain;
}

function overrideRange(data: ReturnType<SymbolicAnalysisProvider['analyze']>): string {
  return data.overrides === null ? '' : data.overrides.range;
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casCompositeLogExpTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasCompositeLogExp', () => {
    it('analyzes ln(abs(x))', 0, () => {
      const data = provider.analyze('ln(abs(x))', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.domain).assertEqual('x ≠ 0');
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('ℝ');
      expect(data.xIntercepts.length).assertEqual(2);
      expect(data.verticalAsymptotes[0]).assertEqual(0);
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes exp(abs(x))', 0, () => {
      const data = provider.analyze('exp(abs(x))', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('[1, ∞)');
      expect(data.range === null ? false : data.range.contains(1)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(0);
      expect(data.minima[0].y).assertEqual(1);
      expect(data.parity).assertEqual(PARITY_EVEN);
    });

    it('analyzes ln(sin(x))', 0, () => {
      const data = provider.analyze('ln(sin(x))', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.domain)
        .assertEqual('2πn₁ < x < 2πn₁ + π, n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('(-∞, 0]');
      expect(data.overrides === null ? -1 : data.overrides.maxima?.length).assertEqual(1);
      expect(data.overrides === null ? -1 : data.overrides.verticalAsymptotes?.length).assertEqual(1);
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
    });

    it('analyzes ln(cos(x))', 0, () => {
      const data = provider.analyze('ln(cos(x))', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.domain)
        .assertEqual('2πn₁ − π/2 < x < 2πn₁ + π/2, n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('(-∞, 0]');
      expect(data.overrides === null ? -1 : data.overrides.yIntercepts?.length).assertEqual(1);
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(data.overrides === null ? -1 : data.overrides.monotoneRows?.length).assertEqual(2);
    });

    it('analyzes log(sin(x))', 0, () => {
      const data = provider.analyze('log(sin(x))', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.domain)
        .assertEqual('2πn₁ < x < 2πn₁ + π, n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('(-∞, 0]');
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
    });

    it('leaves exp(sin(x)) and general compositions to fallback', 0, () => {
      const expSin = provider.analyze('exp(sin(x))', new AnalysisOptions());
      expect(expSin.overrides === null || expSin.overrides.domain.length === 0).assertTrue();
      const general = provider.analyze('ln(sin(x) + 1)', new AnalysisOptions());
      expect(general.overrides === null || general.overrides.domain.length === 0).assertTrue();
    });

    it('analyzes ln(abs(2x - 1)) with affine argument', 0, () => {
      const data = provider.analyze('ln(abs(2x - 1))', new AnalysisOptions());
      expect(overrideDomain(data)).assertEqual('x ≠ 1/2');
      expect(overrideRange(data)).assertEqual('ℝ');
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(data.xIntercepts.length).assertEqual(2);
      expect(closeTo(data.xIntercepts[0], 0, 1e-9)).assertTrue();
      expect(closeTo(data.xIntercepts[1], 1, 1e-9)).assertTrue();
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
      expect(closeTo(data.monotone[0].high, 0.5, 1e-9)).assertTrue();
    });

    it('analyzes exp(abs(x + 2)) with shifted kink', 0, () => {
      const data = provider.analyze('exp(abs(x + 2))', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('[1, ∞)');
      expect(data.minima.length).assertEqual(1);
      expect(closeTo(data.minima[0].x, -2, 1e-9)).assertTrue();
      expect(data.minima[0].y).assertEqual(1);
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('flips monotone direction for exp(abs(-x))', 0, () => {
      const data = provider.analyze('exp(abs(-x))', new AnalysisOptions());
      expect(data.minima.length).assertEqual(1);
      expect(closeTo(data.minima[0].x, 0, 1e-9)).assertTrue();
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes exp(sin(x)) periodic family', 0, () => {
      const data = provider.analyze('exp(sin(x))', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('[1/e, e]');
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(1);
    });

    it('analyzes exp(cos(x)) periodic family', 0, () => {
      const data = provider.analyze('exp(cos(x))', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('[1/e, e]');
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(Math.E);
    });
  });
}
