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

    it('analyzes sec(x), csc(x) and cot(x)', 0, () => {
      const secant = provider.analyze('sec(x)', new AnalysisOptions());
      const secantOverrides = secant.overrides;
      expect(secant.parity).assertEqual('even');
      expect(secantOverrides === null ? '' : secantOverrides.domain)
        .assertEqual('x ≠ π/2 + πn₁, n₁ ∈ ℤ');
      expect(secant.range === null ? -1 : secant.range.intervalCount()).assertEqual(2);
      expect(secant.range === null ? false : secant.range.contains(2)).assertTrue();
      expect(secant.range === null ? true : secant.range.contains(0)).assertFalse();
      expect(secantOverrides === null ? '' : secantOverrides.periodicity).assertEqual('2π');

      const cosecant = provider.analyze('csc(x)', new AnalysisOptions());
      const cosecantOverrides = cosecant.overrides;
      expect(cosecant.parity).assertEqual('odd');
      expect(cosecantOverrides === null ? '' : cosecantOverrides.domain)
        .assertEqual('x ≠ πn₁, n₁ ∈ ℤ');
      expect(cosecantOverrides === null ? null : cosecantOverrides.yIntercepts === null ? null
        : cosecantOverrides.yIntercepts.length).assertEqual(0);
      expect(cosecantOverrides === null ? '' : cosecantOverrides.maxima === null ? ''
        : cosecantOverrides.maxima[0]).assertEqual('(2πn₁ + π/2, 1), n₁ ∈ ℤ');

      const cotangent = provider.analyze('cot(x)', new AnalysisOptions());
      const cotangentOverrides = cotangent.overrides;
      expect(cotangentOverrides === null ? '' : cotangentOverrides.periodicity).assertEqual('π');
      expect(cotangent.range === null ? false : cotangent.range.isAll()).assertTrue();
      expect(cotangentOverrides === null ? '' : cotangentOverrides.xIntercepts === null ? ''
        : cotangentOverrides.xIntercepts[0]).assertEqual('x = π/2 + πn₁, n₁ ∈ ℤ');
      expect(cotangentOverrides === null ? '' : cotangentOverrides.verticalAsymptotes === null ? ''
        : cotangentOverrides.verticalAsymptotes[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
    });

    it('does not apply trig analysis in degree mode', 0, () => {
      const options = new AnalysisOptions();
      options.trigUnit = 'deg';
      const data = provider.analyze('sin(x)', options);
      expect(data.overrides === null).assertTrue();
      expect(data.xIntercepts.length > 0).assertTrue();
    });

    it('analyzes sin(x + π/6) with a phase shift', 0, () => {
      const data = provider.analyze('sin(x + π/6)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      expect(data.yIntercept === null ? 1 : Math.abs(data.yIntercept - 0.5) < 1e-9).assertTrue();
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(6n₁ − 1)/6, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(6n₁ + 1)/3, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(6n₁ + 4)/3, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 0.5');
    });

    it('analyzes cos(x + π/3) with a phase shift', 0, () => {
      const data = provider.analyze('cos(x + π/3)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(6n₁ + 1)/6, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(6n₁ − 1)/3, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 0.5');
    });

    it('analyzes tan(x + π/4) with a phase shift', 0, () => {
      const data = provider.analyze('tan(x + π/4)', new AnalysisOptions());
      expect(data.domain === null).assertTrue();
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ π(4n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π(4n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(4n₁ − 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 1');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(1);
    });

    it('detects parity after a π/2 phase shift', 0, () => {
      const sine = provider.analyze('sin(x + π/2)', new AnalysisOptions());
      expect(sine.parity).assertEqual('even');
      expect(sine.yIntercept === null ? 0 : sine.yIntercept).assertEqual(1);

      const tangent = provider.analyze('tan(x + π/2)', new AnalysisOptions());
      expect(tangent.parity).assertEqual('odd');
      const overrides = tangent.overrides;
      expect(overrides === null ? false : overrides.yIntercepts !== null
        && overrides.yIntercepts.length === 0).assertTrue();
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ πn₁, n₁ ∈ ℤ');
    });

    it('analyzes sec(x + π/6) with phase shift', 0, () => {
      const data = provider.analyze('sec(x + π/6)', new AnalysisOptions());
      expect(data.domain === null).assertTrue();
      expect(data.parity).assertEqual('neither');
      expect(data.range === null ? -1 : data.range.intervalCount()).assertEqual(2);
      expect(data.yIntercept === null ? 0 : Math.abs(data.yIntercept - 1.1547005) < 1e-6).assertTrue();
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ π(3n₁ + 1)/3, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = π(3n₁ + 1)/3, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(12n₁ − 1)/6, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 1.1547');
    });

    it('analyzes csc(2x) with a scaled period', 0, () => {
      const data = provider.analyze('csc(2x)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ πn₁/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(4);
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes cot(x + π/4) with phase shift', 0, () => {
      const data = provider.analyze('cot(x + π/4)', new AnalysisOptions());
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
      expect(data.parity).assertEqual('neither');
      expect(data.yIntercept === null ? 0 : Math.abs(data.yIntercept - 1) < 1e-9).assertTrue();
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ π(4n₁ − 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(4n₁ + 1)/4, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 1');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(1);
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('detects parity for sec/csc after a π/2 phase shift', 0, () => {
      const secant = provider.analyze('sec(x + π/2)', new AnalysisOptions());
      expect(secant.parity).assertEqual('odd');
      const secantOverrides = secant.overrides;
      expect(secantOverrides === null ? '' : secantOverrides.domain)
        .assertEqual('x ≠ πn₁, n₁ ∈ ℤ');
      expect(secantOverrides === null ? false : secantOverrides.yIntercepts !== null
        && secantOverrides.yIntercepts.length === 0).assertTrue();

      const cosecant = provider.analyze('csc(x + π/2)', new AnalysisOptions());
      expect(cosecant.parity).assertEqual('even');
      expect(cosecant.yIntercept === null ? 0 : Math.abs(cosecant.yIntercept - 1) < 1e-9)
        .assertTrue();
      const cosecantOverrides = cosecant.overrides;
      expect(cosecantOverrides === null ? '' : cosecantOverrides.domain)
        .assertEqual('x ≠ π(2n₁ − 1)/2, n₁ ∈ ℤ');
    });

    it('analyzes sin(x + 1) with a radian phase offset', 0, () => {
      const data = provider.analyze('sin(x + 1)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁ − 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2 − 1, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/2 − 1, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? '' : overrides.inflections[0])
        .assertEqual('(πn₁ − 1, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, Math.sin(1), 1e-9))
        .assertTrue();
    });

    it('analyzes sin(0.5x) with a fractional slope', 0, () => {
      const data = provider.analyze('sin(0.5*x)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = 2πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1), 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3), −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('4π');
      expect(data.yIntercept === null ? 1 : data.yIntercept).assertEqual(0);
    });

    it('analyzes sin(x/2) the same as sin(0.5x)', 0, () => {
      const data = provider.analyze('sin(x/2)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = 2πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1), 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('4π');
    });

    it('analyzes cos(x + 1) with a radian phase offset', 0, () => {
      const data = provider.analyze('cos(x + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(2n₁ + 1)/2 − 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁ − 1, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1) − 1, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, Math.cos(1), 1e-9))
        .assertTrue();
    });

    it('analyzes tan(x + 1) with a radian phase offset', 0, () => {
      const data = provider.analyze('tan(x + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ≠ π(2n₁ + 1)/2 − 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁ − 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, Math.tan(1), 1e-9))
        .assertTrue();
    });

    it('analyzes sin(2x + 3) with integer slope and radian phase', 0, () => {
      const data = provider.analyze('sin(2x + 3)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁/2 − 3/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/4 − 3/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
    });

    it('analyzes sin(1.5x) with a fractional slope', 0, () => {
      const data = provider.analyze('sin(1.5*x)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = 2πn₁/3, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/3, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('4π/3');
    });

    it('handles sin(x + π) extrema with sign-flipped phase', 0, () => {
      const data = provider.analyze('sin(x + π)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π(n₁ − 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ − 1)/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 1)/2, −1), n₁ ∈ ℤ');
    });

    it('analyzes sin(πx) with an absorbed π slope', 0, () => {
      const data = provider.analyze('sin(πx)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ + 1/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2n₁ + 3/2, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? '' : overrides.inflections[0])
        .assertEqual('(n₁, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
      expect(data.yIntercept === null ? 1 : data.yIntercept).assertEqual(0);
    });

    it('analyzes sin(πx/2) and sin(2πx) with absorbed π slopes', 0, () => {
      const half = provider.analyze('sin(πx/2)', new AnalysisOptions());
      const halfOverrides = half.overrides;
      expect(halfOverrides === null ? '' : halfOverrides.xIntercepts === null ? ''
        : halfOverrides.xIntercepts[0]).assertEqual('x = 2n₁, n₁ ∈ ℤ');
      expect(halfOverrides === null ? '' : halfOverrides.maxima === null ? ''
        : halfOverrides.maxima[0]).assertEqual('(4n₁ + 1, 1), n₁ ∈ ℤ');
      expect(halfOverrides === null ? '' : halfOverrides.periodicity).assertEqual('4');

      const double = provider.analyze('sin(2πx)', new AnalysisOptions());
      const doubleOverrides = double.overrides;
      expect(doubleOverrides === null ? '' : doubleOverrides.xIntercepts === null ? ''
        : doubleOverrides.xIntercepts[0]).assertEqual('x = n₁/2, n₁ ∈ ℤ');
      expect(doubleOverrides === null ? '' : doubleOverrides.maxima === null ? ''
        : doubleOverrides.maxima[0]).assertEqual('(n₁ + 1/4, 1), n₁ ∈ ℤ');
      expect(doubleOverrides === null ? '' : doubleOverrides.periodicity).assertEqual('1');
    });

    it('analyzes sin(πx + π/2) as an even shifted family', 0, () => {
      const data = provider.analyze('sin(πx + π/2)', new AnalysisOptions());
      expect(data.parity).assertEqual('even');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = n₁ − 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
    });

    it('analyzes cos(πx) and tan(πx) with absorbed π slopes', 0, () => {
      const cosine = provider.analyze('cos(πx)', new AnalysisOptions());
      expect(cosine.parity).assertEqual('even');
      const cosOverrides = cosine.overrides;
      expect(cosOverrides === null ? '' : cosOverrides.xIntercepts === null ? ''
        : cosOverrides.xIntercepts[0]).assertEqual('x = n₁ + 1/2, n₁ ∈ ℤ');
      expect(cosOverrides === null ? '' : cosOverrides.maxima === null ? ''
        : cosOverrides.maxima[0]).assertEqual('(2n₁, 1), n₁ ∈ ℤ');
      expect(cosOverrides === null ? '' : cosOverrides.periodicity).assertEqual('2');

      const tangent = provider.analyze('tan(πx)', new AnalysisOptions());
      expect(tangent.parity).assertEqual('odd');
      const tanOverrides = tangent.overrides;
      expect(tanOverrides === null ? '' : tanOverrides.domain)
        .assertEqual('x ≠ n₁ + 1/2, n₁ ∈ ℤ');
      expect(tanOverrides === null ? '' : tanOverrides.xIntercepts === null ? ''
        : tanOverrides.xIntercepts[0]).assertEqual('x = n₁, n₁ ∈ ℤ');
      expect(tanOverrides === null ? '' : tanOverrides.periodicity).assertEqual('1');
    });

    it('analyzes sec(πx) with absorbed π slope', 0, () => {
      const data = provider.analyze('sec(πx)', new AnalysisOptions());
      expect(data.parity).assertEqual('even');
      expect(data.domain === null).assertTrue();
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ≠ n₁ + 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2n₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ + 1, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
      expect(data.yIntercept === null ? 0 : data.yIntercept).assertEqual(1);
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(4);
    });

    it('analyzes csc(πx) and csc(x + 1)', 0, () => {
      const piSlope = provider.analyze('csc(πx)', new AnalysisOptions());
      expect(piSlope.parity).assertEqual('odd');
      expect(piSlope.yIntercept === null).assertTrue();
      const piOverrides = piSlope.overrides;
      expect(piOverrides === null ? '' : piOverrides.domain).assertEqual('x ≠ n₁, n₁ ∈ ℤ');
      expect(piOverrides === null ? '' : piOverrides.minima === null ? '' : piOverrides.minima[0])
        .assertEqual('(2n₁ + 1/2, 1), n₁ ∈ ℤ');
      expect(piOverrides === null ? '' : piOverrides.maxima === null ? '' : piOverrides.maxima[0])
        .assertEqual('(2n₁ + 3/2, −1), n₁ ∈ ℤ');
      expect(piOverrides === null ? '' : piOverrides.periodicity).assertEqual('2');

      const shifted = provider.analyze('csc(x + 1)', new AnalysisOptions());
      expect(shifted.parity).assertEqual('neither');
      const shiftedOverrides = shifted.overrides;
      expect(shiftedOverrides === null ? '' : shiftedOverrides.domain)
        .assertEqual('x ≠ πn₁ − 1, n₁ ∈ ℤ');
      expect(shiftedOverrides === null ? '' : shiftedOverrides.minima === null ? ''
        : shiftedOverrides.minima[0]).assertEqual('(π(4n₁ + 1)/2 − 1, 1), n₁ ∈ ℤ');
      expect(shiftedOverrides === null ? '' : shiftedOverrides.maxima === null ? ''
        : shiftedOverrides.maxima[0]).assertEqual('(π(4n₁ + 3)/2 − 1, −1), n₁ ∈ ℤ');
      expect(shiftedOverrides === null ? '' : shiftedOverrides.periodicity).assertEqual('2π');
      expect(shifted.yIntercept === null ? 0
        : closeTo(shifted.yIntercept, 1 / Math.sin(1), 1e-9)).assertTrue();
    });

    it('analyzes cot(πx) with absorbed π slope', 0, () => {
      const data = provider.analyze('cot(πx)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      expect(data.yIntercept === null).assertTrue();
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ≠ n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = n₁ + 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? '' : overrides.inflections[0])
        .assertEqual('(n₁ + 1/2, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('1');
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes sin(ex) with an e slope', 0, () => {
      const data = provider.analyze('sin(e*x)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁/e, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁/e + π/(2e), 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2πn₁/e + 3π/(2e), −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π/e');
      expect(data.yIntercept === null ? 1 : data.yIntercept).assertEqual(0);
    });

    it('analyzes sin(√5πx) with an absorbed irrational slope', 0, () => {
      const data = provider.analyze('sin(√5*π*x)', new AnalysisOptions());
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = √5n₁/5, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2√5n₁/5 + √5/10, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(2√5n₁/5 + 3√5/10, −1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2√5/5');
      expect(data.yIntercept === null ? 1 : data.yIntercept).assertEqual(0);
    });

    it('analyzes sin(√5x) with an irrational radian slope', 0, () => {
      const data = provider.analyze('sin(√5*x)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π√5n₁/5, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π√5/5');
      expect(data.parity).assertEqual('odd');
    });

    it('analyzes sin(ex + 1) with e slope and radian phase', 0, () => {
      const data = provider.analyze('sin(e*x + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁/e − 1/e, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁/e + π/(2e) − 1/e, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π/e');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, Math.sin(1), 1e-9))
        .assertTrue();
    });

    it('analyzes sin(√5x + 1) with sqrt slope and radian phase', 0, () => {
      const data = provider.analyze('sin(√5*x + 1)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π√5n₁/5 − √5/5, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2π√5/5');
      expect(data.parity).assertEqual('neither');
    });

    it('analyzes tan(ex + 1) with e slope and radian phase', 0, () => {
      const data = provider.analyze('tan(e*x + 1)', new AnalysisOptions());
      expect(data.parity).assertEqual('neither');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ≠ πn₁/e + π/(2e) − 1/e, n₁ ∈ ℤ');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, Math.tan(1), 1e-9))
        .assertTrue();
    });
    it('analyzes cos(π(x + 1)) through distributive linear parsing', 0, () => {
      const data = provider.analyze('cos(π(x + 1))', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('2');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = n₁ − 1/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2n₁ − 1, 1), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? 1 : closeTo(data.yIntercept, -1, 1e-9)).assertTrue();
    });

    it('analyzes sin(2x + 1 + 1) by accumulating phases', 0, () => {
      const data = provider.analyze('sin(2x + 1 + 1)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = πn₁/2 − 1, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π');
    });

    it('falls back when an absorbed π slope carries a radian phase', 0, () => {
      const data = provider.analyze('sin(πx + 1)', new AnalysisOptions());
      expect(data.overrides === null || data.overrides.xIntercepts === null
        || data.overrides.xIntercepts.length === 0).assertTrue();
    });

    it('analyzes e and √n phase constants', 0, () => {
      const ePhase = provider.analyze('sin(x + e)', new AnalysisOptions());
      const eo = ePhase.overrides;
      expect(eo === null ? '' : eo.periodicity).assertEqual('2π');
      expect(eo === null || eo.xIntercepts === null ? '' : eo.xIntercepts[0])
        .assertEqual('x = πn₁ − e, n₁ ∈ ℤ');
      expect(eo === null || eo.maxima === null ? '' : eo.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2 − e, 1), n₁ ∈ ℤ');
      expect(ePhase.yIntercept === null ? 1 : closeTo(ePhase.yIntercept, Math.sin(Math.E), 1e-9))
        .assertTrue();
      expect(ePhase.parity).assertEqual('neither');

      const sqrtPhase = provider.analyze('sin(x + sqrt(2))', new AnalysisOptions());
      expect(sqrtPhase.overrides === null || sqrtPhase.overrides.xIntercepts === null ? ''
        : sqrtPhase.overrides.xIntercepts[0]).assertEqual('x = πn₁ − √2, n₁ ∈ ℤ');

      const scaled = provider.analyze('sin(2x - e)', new AnalysisOptions());
      expect(scaled.overrides === null ? '' : scaled.overrides.periodicity).assertEqual('π');
      expect(scaled.overrides === null || scaled.overrides.xIntercepts === null ? ''
        : scaled.overrides.xIntercepts[0]).assertEqual('x = πn₁/2 + e/2, n₁ ∈ ℤ');
    });

    it('reduces irrational slope family factors', 0, () => {
      const data = provider.analyze('sin(sqrt(2)*x)', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.periodicity).assertEqual('π√2');
      expect(overrides === null || overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = π√2n₁/2, n₁ ∈ ℤ');
      expect(overrides === null || overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π√2n₁ + π√2/4, 1), n₁ ∈ ℤ');

      const piSqrt = provider.analyze('sin(π*sqrt(2)*x)', new AnalysisOptions());
      expect(piSqrt.overrides === null ? '' : piSqrt.overrides.periodicity).assertEqual('√2');
      expect(piSqrt.overrides === null || piSqrt.overrides.xIntercepts === null ? ''
        : piSqrt.overrides.xIntercepts[0]).assertEqual('x = √2n₁/2, n₁ ∈ ℤ');
    });
  });
}