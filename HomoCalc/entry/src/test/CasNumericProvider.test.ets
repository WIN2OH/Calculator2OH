import { describe, it, expect } from '@ohos/hypium';
import { NumericAnalysisProvider } from '../main/ets/model/cas/NumericAnalysisProvider';
import {
  GraphAnalysisData,
  AnalysisOptions,
  ANALYSIS_ERROR_COULD_NOT_PERFORM,
  PARITY_EVEN,
  PARITY_ODD,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
  MONOTONE_STATUS_ERROR,
} from '../main/ets/model/cas/Types';

function analyze(expression: string): GraphAnalysisData {
  return new NumericAnalysisProvider().analyze(expression, new AnalysisOptions());
}

export default function casNumericProviderTest() {
  describe('NumericAnalysisProvider', () => {
    it('analyzes a parabola', 0, () => {
      const data = analyze('x^2');
      expect(data.error).assertEqual('');
      expect(data.domain !== null).assertTrue();
      if (data.domain !== null) {
        expect(data.domain.isAll()).assertTrue();
      }
      expect(data.range !== null).assertTrue();
      if (data.range !== null) {
        expect(data.range.intervalCount()).assertEqual(1);
        const range = data.range.getIntervals()[0];
        expect(range.low).assertEqual(0);
        expect(range.high).assertEqual(Number.POSITIVE_INFINITY);
      }
      expect(data.xIntercepts.length).assertEqual(1);
      expect(Math.abs(data.xIntercepts[0]) < 1e-6).assertTrue();
      expect(data.yIntercept).assertEqual(0);
      expect(data.minima.length).assertEqual(1);
      expect(Math.abs(data.minima[0].x) < 1e-6).assertTrue();
      expect(data.maxima.length).assertEqual(0);
      expect(data.inflections.length).assertEqual(0);
      expect(data.verticalAsymptotes.length).assertEqual(0);
      expect(data.horizontalAsymptotes === null).assertTrue();
      expect(data.obliqueAsymptotes === null).assertTrue();
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[0].low).assertEqual(Number.NEGATIVE_INFINITY);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[1].high).assertEqual(Number.POSITIVE_INFINITY);
      expect(data.monotoneStatus).assertEqual(MONOTONE_STATUS_OK);
    });

    it('analyzes a hyperbola with a pole', 0, () => {
      const data = analyze('1/x');
      expect(data.error).assertEqual('');
      expect(data.domain === null).assertTrue();
      expect(data.range === null).assertTrue();
      expect(data.yIntercept === null).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(1);
      expect(Math.abs(data.verticalAsymptotes[0]) < 1e-6).assertTrue();
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.monotone.length).assertEqual(2);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(data.monotone[1].direction).assertEqual(MONOTONE_DECREASING);
    });

    it('extends the sampled range into the outer window segments', 0, () => {
      // x·sin(x) 在 ±100 主窗口内 |y| ≤ 100；远端分段（至 ±10000）负责发现尾部极值，
      // 值域端点应明显越过主窗口，而不是被窗口边界截断
      const data = analyze('x*sin(x)');
      expect(data.range !== null).assertTrue();
      if (data.range !== null) {
        const intervals = data.range.getIntervals();
        expect(intervals.length).assertEqual(1);
        expect(intervals[0].low).assertLess(-1000);
      }
    });

    it('analyzes a cubic including range and inflection', 0, () => {
      const data = analyze('x^3');
      expect(data.range !== null).assertTrue();
      if (data.range !== null) {
        expect(data.range.isAll()).assertTrue();
      }
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.inflections.length).assertEqual(1);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
      expect(data.monotone[0].low).assertEqual(Number.NEGATIVE_INFINITY);
      expect(data.monotone[0].high).assertEqual(Number.POSITIVE_INFINITY);
    });

    it('reports parse failures without throwing', 0, () => {
      const data = analyze('sin(');
      expect(data.error).assertEqual(ANALYSIS_ERROR_COULD_NOT_PERFORM);
      expect(data.domain === null).assertTrue();
      expect(data.monotone.length).assertEqual(0);
    });

    it('reports monotonicity error when no sample is defined', 0, () => {
      const data = analyze('sqrt(-1-x^2)');
      expect(data.monotone.length).assertEqual(0);
      expect(data.monotoneStatus).assertEqual(MONOTONE_STATUS_ERROR);
    });
  });
}
