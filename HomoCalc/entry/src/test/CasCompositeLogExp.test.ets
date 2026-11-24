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

    it('leaves non-exact shift constants to fallback', 0, () => {
      const expSin = provider.analyze('exp(sin(x))', new AnalysisOptions());
      expect(expSin.overrides === null || expSin.overrides.domain.length === 0).assertTrue();
      const minusOne = provider.analyze('ln(sin(x) - 1)', new AnalysisOptions());
      expect(minusOne.overrides === null || minusOne.overrides.domain.length === 0).assertTrue();
      const third = provider.analyze('ln(sin(x) + 1/3)', new AnalysisOptions());
      expect(third.overrides === null || third.overrides.domain.length === 0).assertTrue();
      const huge = provider.analyze('exp(sin(x) + 200)', new AnalysisOptions());
      expect(huge.overrides === null || huge.overrides.domain.length === 0).assertTrue();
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

    it('analyzes ln(sin(2x)) with a scaled inner argument', 0, () => {
      const data = provider.analyze('ln(sin(2x))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('πn₁ < x < π(2n₁ + 1)/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(4n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? -1 : (overrides.yIntercepts === null ? -1
        : overrides.yIntercepts.length)).assertEqual(0);
    });

    it('analyzes ln(cos(2x)) with a scaled inner argument', 0, () => {
      const data = provider.analyze('ln(cos(2x))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('π(4n₁ − 1)/4 < x < π(4n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π(2n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(0);
    });

    it('analyzes exp(sin(2x)) with a scaled inner argument', 0, () => {
      const data = provider.analyze('exp(sin(2x))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4, e), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/4, 1/e), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(1);
    });

    it('analyzes ln(sin(x/2)) with a fractional inner slope', 0, () => {
      const data = provider.analyze('ln(sin(x/2))', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(4n₁ + 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = 2πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('4π');
    });

    it('analyzes ln(sin(2x + 1)) with an inner radian phase', 0, () => {
      const data = provider.analyze('ln(sin(2x + 1))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('πn₁ − 1/2 < x < π(2n₁ + 1)/2 − 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(4n₁ + 1)/4 − 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4 − 1/2, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = πn₁/2 − 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(data.yIntercept === null ? -1
        : closeTo(data.yIntercept, Math.log(Math.sin(1)), 1e-9)).assertTrue();
    });

    it('analyzes exp(sin(2x + 1)) with an inner radian phase', 0, () => {
      const data = provider.analyze('exp(sin(2x + 1))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4 − 1/2, e), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/4 − 1/2, 1/e), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1
        : closeTo(data.yIntercept, Math.exp(Math.sin(1)), 1e-9)).assertTrue();
    });

    it('analyzes ln(cos(2x - 1)) with an inner radian phase', 0, () => {
      const data = provider.analyze('ln(cos(2x - 1))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(data.yIntercept === null ? -1
        : closeTo(data.yIntercept, Math.log(Math.cos(1)), 1e-9)).assertTrue();
    });

    it('analyzes ln(sin(x) + 1) with an exact shift constant', 0, () => {
      const data = provider.analyze('ln(sin(x) + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ≠ π(4n₁ − 1)/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π(4n₁ − 1)/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, ln 2), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(0);
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].interval)
        .assertEqual('(π(4n₁ − 1)/2, π(4n₁ + 1)/2), n₁ ∈ ℤ');
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[1].interval)
        .assertEqual('(π(4n₁ + 1)/2, π(4n₁ + 3)/2), n₁ ∈ ℤ');
    });

    it('analyzes ln(cos(x) + 2) with minimum and exact inflections', 0, () => {
      const data = provider.analyze('ln(cos(x) + 2)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      const overrides = data.overrides;
      expect(overrideRange(data)).assertEqual('[0, ln 3]');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = π(2n₁ + 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1), 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁, ln 3), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[0]).assertEqual('(π(6n₁ + 2)/3, 0), n₁ ∈ ℤ');
      expect(overrides === null || overrides.verticalAsymptotes === null ? 0
        : overrides.verticalAsymptotes.length).assertEqual(0);
      expect(data.yIntercept === null ? -1
        : closeTo(data.yIntercept, Math.log(3), 1e-9)).assertTrue();
    });

    it('analyzes ln(sin(2x) + 1/2) with a scaled shift', 0, () => {
      const data = provider.analyze('ln(sin(2x) + 1/2)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('π(12n₁ − 1)/12 < x < π(12n₁ + 7)/12, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = π(12n₁ + 1)/12, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π(12n₁ − 1)/12, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4, ln(3/2)), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
    });

    it('analyzes ln(sin(x) - 1/2) without zeros', 0, () => {
      const data = provider.analyze('ln(sin(x) - 1/2)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrideRange(data)).assertEqual('(-∞, ln(1/2)]');
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('π(12n₁ + 1)/6 < x < π(12n₁ + 5)/6, n₁ ∈ ℤ');
      expect(overrides === null ? -1 : (overrides.xIntercepts === null ? -1
        : overrides.xIntercepts.length)).assertEqual(0);
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, ln(1/2)), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? true : false).assertTrue();
    });

    it('analyzes exp(sin(x) + 1) with a shifted range', 0, () => {
      const data = provider.analyze('exp(sin(x) + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_NEITHER);
      const overrides = data.overrides;
      expect(overrideRange(data)).assertEqual('[1, e^2]');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, e^2), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/2, 1), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1
        : closeTo(data.yIntercept, Math.E, 1e-9)).assertTrue();
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
    });

    it('analyzes exp(cos(2x) - 1) with negative shift', 0, () => {
      const data = provider.analyze('exp(cos(2x) - 1)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      const overrides = data.overrides;
      expect(overrideRange(data)).assertEqual('[1/e^2, 1]');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(πn₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1)/2, 1/e^2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(1);
    });

    it('analyzes exp(sin(x) + 3/2) with a fractional shift', 0, () => {
      const data = provider.analyze('exp(sin(x) + 3/2)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrideRange(data)).assertEqual('[e^(1/2), e^(5/2)]');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, e^(5/2)), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/2, e^(1/2)), n₁ ∈ ℤ');
    });

    it('analyzes ln(sin(x + π/6) + 1) with an inner phase', 0, () => {
      const data = provider.analyze('ln(sin(x + π/6) + 1)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ≠ π(6n₁ − 2)/3, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(6n₁ + 1)/3, ln 2), n₁ ∈ ℤ');
    });

    it('reports corrected periodic families for bare exp(sin(x))', 0, () => {
      const data = provider.analyze('exp(sin(x))', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, e), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/2, 1/e), n₁ ∈ ℤ');
    });

    it('reports corrected periodic families for bare exp(cos(x))', 0, () => {
      const data = provider.analyze('exp(cos(x))', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁, e), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1), 1/e), n₁ ∈ ℤ');
    });

    it('analyzes log(cos(πx) + 1) with an absorbed π slope', 0, () => {
      const data = provider.analyze('log(cos(πx) + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      const overrides = data.overrides;
      expect(overrideDomain(data)).assertEqual('x ≠ 2n₁ + 1, n₁ ∈ ℤ');
      expect(overrideRange(data)).assertEqual('(-∞, log 2]');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = n₁ + 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? ''
        : overrides.yIntercepts[0]).assertEqual('y = log 2');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁, log 2), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = 2n₁ + 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].interval).assertEqual('(2n₁, 2n₁ + 1), n₁ ∈ ℤ');
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[1].interval).assertEqual('(2n₁ + 1, 2n₁ + 2), n₁ ∈ ℤ');
    });

    it('analyzes ln(sin(πx) + 1) with an absorbed π slope', 0, () => {
      const data = provider.analyze('ln(sin(πx) + 1)', new AnalysisOptions());
      expect(overrideDomain(data)).assertEqual('x ≠ 2n₁ − 1/2, n₁ ∈ ℤ');
      expect(overrideRange(data)).assertEqual('(-∞, ln 2]');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ + 1/2, ln 2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(0);
    });

    it('analyzes exp(sin(πx) + 1) with an absorbed π slope', 0, () => {
      const data = provider.analyze('exp(sin(πx) + 1)', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('[1, e^2]');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ + 1/2, e^2), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2n₁ + 3/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? ''
        : overrides.yIntercepts[0]).assertEqual('y = e');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
    });

    it('analyzes ln(sin(πx)) without a shift constant', 0, () => {
      const data = provider.analyze('ln(sin(πx))', new AnalysisOptions());
      expect(overrideDomain(data)).assertEqual('2n₁ < x < 2n₁ + 1, n₁ ∈ ℤ');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = 2n₁ + 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ + 1/2, 0), n₁ ∈ ℤ');
      expect(overrides === null || overrides.yIntercepts === null ? 0
        : overrides.yIntercepts.length).assertEqual(0);
    });

    it('analyzes ln(cos(2πx) + 2) with scaled π slope and inflections', 0, () => {
      const data = provider.analyze('ln(cos(2πx) + 2)', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('[0, ln 3]');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('1');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = n₁ + 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(n₁ + 1/2, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[0]).assertEqual('(n₁ + 1/3, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[1]).assertEqual('(n₁ + 2/3, 0), n₁ ∈ ℤ');
    });

    it('analyzes exp(cos(πx)) with an absorbed π slope', 0, () => {
      const data = provider.analyze('exp(cos(πx))', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(overrideRange(data)).assertEqual('[1/e, e]');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁, e), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2n₁ + 1, 1/e), n₁ ∈ ℤ');
    });

    it('analyzes ln(sin(πx/2) + 1) with a fractional π slope', 0, () => {
      const data = provider.analyze('ln(sin(πx/2) + 1)', new AnalysisOptions());
      expect(overrideDomain(data)).assertEqual('x ≠ 4n₁ − 1, n₁ ∈ ℤ');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('4');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = 2n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(4n₁ + 1, ln 2), n₁ ∈ ℤ');
    });

    it('analyzes log(cos(π(x + 1)) + 1) through distributive parsing', 0, () => {
      const data = provider.analyze('log(cos(π(x + 1)) + 1)', new AnalysisOptions());
      expect(overrideDomain(data)).assertEqual('x ≠ 2n₁, n₁ ∈ ℤ');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ − 1, log 2), n₁ ∈ ℤ');
      expect(overrides === null || overrides.yIntercepts === null ? 0
        : overrides.yIntercepts.length).assertEqual(0);
    });

    it('analyzes ln(sin(e*x) + 1) with an irrational slope', 0, () => {
      const data = provider.analyze('ln(sin(e*x) + 1)', new AnalysisOptions());
      expect(overrideRange(data)).assertEqual('(-∞, ln 2]');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π/e');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = πn₁/e, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁/e + π/(2e), ln 2), n₁ ∈ ℤ');
    });
  });
}
