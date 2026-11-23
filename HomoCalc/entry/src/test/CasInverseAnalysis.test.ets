import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casInverseAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasInverseAnalysis', () => {
    it('analyzes asin(x)', 0, () => {
      const data = provider.analyze('asin(x)', new AnalysisOptions());
      expect(data.domain === null ? false : data.domain.contains(0)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.range === null ? false : data.range.contains(Math.PI / 2)).assertTrue();
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.range).assertEqual('y ∈ [-π/2, π/2]');
      expect(overrides === null ? '' : overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = 0');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(1, π/2)');
      expect(overrides === null || overrides.monotoneRows === null ? ''
        : overrides.monotoneRows[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes acos(x) and atan(x)', 0, () => {
      const cosine = provider.analyze('acos(x)', new AnalysisOptions());
      expect(cosine.parity).assertEqual('neither');
      expect(cosine.yIntercept === null ? 0 : Math.abs(cosine.yIntercept - Math.PI / 2) < 1e-9)
        .assertTrue();
      const cosineOverrides = cosine.overrides;
      expect(cosineOverrides === null ? '' : cosineOverrides.xIntercepts === null ? ''
        : cosineOverrides.xIntercepts[0]).assertEqual('x = 1');
      expect(cosineOverrides === null || cosineOverrides.monotoneRows === null ? ''
        : cosineOverrides.monotoneRows[0].direction).assertEqual(MONOTONE_DECREASING);

      const tangent = provider.analyze('atan(x)', new AnalysisOptions());
      expect(tangent.range === null ? true : tangent.range.contains(Math.PI / 2)).assertFalse();
      expect(tangent.parity).assertEqual('odd');
      const tangentOverrides = tangent.overrides;
      expect(tangentOverrides === null ? -1 : tangentOverrides.horizontalAsymptotes === null ? -1
        : tangentOverrides.horizontalAsymptotes.length).assertEqual(2);
      expect(tangentOverrides === null ? '' : tangentOverrides.range)
        .assertEqual('y ∈ (-π/2, π/2)');
    });

    it('analyzes acsc(x)', 0, () => {
      const data = provider.analyze('acsc(x)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.domain)
        .assertEqual('x ∈ (-∞, -1] ∪ [1, ∞)');
      expect(overrides === null ? false : overrides.xIntercepts !== null
        && overrides.xIntercepts.length === 0).assertTrue();
      expect(overrides === null ? '' : overrides.horizontalAsymptotes === null ? ''
        : overrides.horizontalAsymptotes[0]).assertEqual('y = 0');
    });

    it('analyzes hyperbolic functions', 0, () => {
      const cosine = provider.analyze('cosh(x)', new AnalysisOptions());
      expect(cosine.parity).assertEqual('even');
      expect(cosine.minima.length).assertEqual(0);
      expect(cosine.range === null ? false : cosine.range.contains(1)).assertTrue();
      const cosineOverrides = cosine.overrides;
      expect(cosineOverrides === null ? '' : cosineOverrides.minima === null ? ''
        : cosineOverrides.minima[0]).assertEqual('(0, 1)');

      const sech = provider.analyze('sech(x)', new AnalysisOptions());
      expect(sech.parity).assertEqual('even');
      expect(sech.range === null ? false : sech.range.contains(0.5)).assertTrue();
      expect(sech.range === null ? true : sech.range.contains(0)).assertFalse();
      const sechOverrides = sech.overrides;
      expect(sechOverrides === null ? '' : sechOverrides.maxima === null ? ''
        : sechOverrides.maxima[0]).assertEqual('(0, 1)');
    });

    it('analyzes coth(x)', 0, () => {
      const data = provider.analyze('coth(x)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.contains(0)).assertFalse();
      expect(data.parity).assertEqual('odd');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.verticalAsymptotes === null ? ''
        : overrides.verticalAsymptotes[0]).assertEqual('x = 0');
      expect(overrides === null ? '' : overrides.range)
        .assertEqual('y ∈ (-∞, -1) ∪ (1, ∞)');
      expect(overrides === null || overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length)
        .assertEqual(2);
    });

    it('analyzes inverse hyperbolic functions', 0, () => {
      const acosh = provider.analyze('acosh(x)', new AnalysisOptions());
      expect(acosh.domain === null ? false : acosh.domain.contains(1)).assertTrue();
      expect(acosh.domain === null ? true : acosh.domain.contains(0)).assertFalse();
      const acoshOverrides = acosh.overrides;
      expect(acoshOverrides === null ? '' : acoshOverrides.xIntercepts === null ? ''
        : acoshOverrides.xIntercepts[0]).assertEqual('x = 1');

      const atanh = provider.analyze('atanh(x)', new AnalysisOptions());
      expect(atanh.parity).assertEqual('odd');
      const atanhOverrides = atanh.overrides;
      expect(atanhOverrides === null ? '' : atanhOverrides.verticalAsymptotes === null ? ''
        : atanhOverrides.verticalAsymptotes.length).assertEqual(2);
      expect(atanh.range === null ? false : atanh.range.isAll()).assertTrue();

      const asech = provider.analyze('asech(x)', new AnalysisOptions());
      expect(asech.domain === null ? true : asech.domain.contains(0)).assertFalse();
      expect(asech.domain === null ? false : asech.domain.contains(1)).assertTrue();
      const asechOverrides = asech.overrides;
      expect(asechOverrides === null ? '' : asechOverrides.verticalAsymptotes === null ? ''
        : asechOverrides.verticalAsymptotes[0]).assertEqual('x = 0');
    });

    it('analyzes asin(x + 1) with a shifted domain', 0, () => {
      const data = provider.analyze('asin(x + 1)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(1);
      expect(data.domain === null ? false : data.domain.contains(-1)).assertTrue();
      expect(data.domain === null ? true : data.domain.contains(1)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(data.xIntercepts[0]).assertEqual(-1);
      expect(data.yIntercept === null ? 0 : Math.abs(data.yIntercept - Math.PI / 2) < 1e-9)
        .assertTrue();
      expect(data.parity).assertEqual('neither');
      expect(data.minima.length).assertEqual(1);
      expect(data.minima[0].x).assertEqual(-2);
      expect(data.maxima.length).assertEqual(1);
      expect(data.maxima[0].x).assertEqual(0);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].low).assertEqual(-2);
      expect(data.monotone[0].high).assertEqual(0);
    });

    it('analyzes atan(x - 1) and acosh(x - 1)', 0, () => {
      const tangent = provider.analyze('atan(x - 1)', new AnalysisOptions());
      expect(tangent.domain === null ? false : tangent.domain.isAll()).assertTrue();
      expect(tangent.parity).assertEqual('neither');
      expect(tangent.yIntercept === null ? 0 : Math.abs(tangent.yIntercept + Math.PI / 4) < 1e-9)
        .assertTrue();
      expect(tangent.horizontalAsymptotes === null ? -1 : tangent.horizontalAsymptotes.length)
        .assertEqual(2);

      const hyperbolic = provider.analyze('acosh(x - 1)', new AnalysisOptions());
      expect(hyperbolic.domain === null ? false : hyperbolic.domain.contains(2)).assertTrue();
      expect(hyperbolic.domain === null ? true : hyperbolic.domain.contains(0)).assertFalse();
      expect(hyperbolic.xIntercepts.length).assertEqual(1);
      expect(hyperbolic.xIntercepts[0]).assertEqual(2);
      expect(hyperbolic.yIntercept === null).assertTrue();
      expect(hyperbolic.minima.length).assertEqual(1);
      expect(hyperbolic.minima[0].x).assertEqual(2);
    });

    it('analyzes asec(x + 2) and atanh(x - 1)', 0, () => {
      const secant = provider.analyze('asec(x + 2)', new AnalysisOptions());
      expect(secant.domain === null ? -1 : secant.domain.intervalCount()).assertEqual(2);
      expect(secant.domain === null ? false : secant.domain.contains(-4)).assertTrue();
      expect(secant.domain === null ? true : secant.domain.contains(-2)).assertFalse();
      expect(secant.xIntercepts.length).assertEqual(1);
      expect(secant.xIntercepts[0]).assertEqual(-1);
      expect(secant.yIntercept === null ? 0 : Math.abs(secant.yIntercept - Math.PI / 3) < 1e-9)
        .assertTrue();

      const atanh = provider.analyze('atanh(x - 1)', new AnalysisOptions());
      expect(atanh.domain === null ? -1 : atanh.domain.intervalCount()).assertEqual(1);
      expect(atanh.domain === null ? false : atanh.domain.contains(1)).assertTrue();
      expect(atanh.domain === null ? true : atanh.domain.contains(0)).assertFalse();
      expect(atanh.xIntercepts.length).assertEqual(1);
      expect(atanh.xIntercepts[0]).assertEqual(1);
      expect(atanh.verticalAsymptotes.length).assertEqual(2);
      expect(atanh.yIntercept === null).assertTrue();
    });
  });
}
