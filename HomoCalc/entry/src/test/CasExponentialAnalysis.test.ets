import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { CasParser } from '../main/ets/model/cas/Parser';
import { CasEvaluator } from '../main/ets/model/cas/Evaluator';
import { NumericAnalysisProvider } from '../main/ets/model/cas/NumericAnalysisProvider';

/**
 * 指数族回归测试（CAS bug 修复批次）。
 *
 * 覆盖三类旧缺陷：
 *   1. `e^x` 只有 `exp(x)` 走精确分支：e^x 落到数值采样后值域下界为
 *      3.7e-44、并在 e^(−x) 的极小值区段报出假零点；
 *   2. `2^x`、`-e^x`、`2·e^x` 完全走采样；
 *   3. `ln(cos(x) − 1)` 的定义域显示「无法确定」而不是 ∅。
 */

function contains(set: any, value: number): boolean {
  return set === null ? false : set.contains(value);
}

function intervalCount(set: any): number {
  return set === null ? -1 : set.intervalCount();
}

export default function casExponentialAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasExponentialAnalysis', () => {
    it('analyzes e^x exactly like exp(x)', 0, () => {
      const options = new AnalysisOptions();
      const data = provider.analyze('e^x', options);
      expect(data.error).assertEqual('');
      expect(intervalCount(data.domain)).assertEqual(1);
      expect(data.domain === null ? true : data.domain.isAll()).assertTrue();
      // 值域 (0, ∞)：0 取不到
      expect(intervalCount(data.range)).assertEqual(1);
      expect(contains(data.range, 0)).assertFalse();
      expect(contains(data.range, 1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(1);
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes.length).assertEqual(1);
      expect(data.monotone.length).assertEqual(1);
      expect(data.monotone[0].direction).assertEqual(MONOTONE_INCREASING);

      const spelled = provider.analyze('exp(x)', options);
      expect(spelled.range === null ? -1 : spelled.range.intervalCount())
        .assertEqual(data.range === null ? -2 : data.range.intervalCount());
      expect(spelled.yIntercept).assertEqual(data.yIntercept);
      expect(spelled.monotone.length).assertEqual(data.monotone.length);
    });

    it('analyzes constant-base powers 2^x and 3^(2x+1)', 0, () => {
      const options = new AnalysisOptions();
      const binary = provider.analyze('2^x', options);
      expect(contains(binary.range, 0)).assertFalse();
      expect(contains(binary.range, 8)).assertTrue();
      expect(binary.yIntercept === null ? -1 : binary.yIntercept).assertEqual(1);
      expect(binary.monotone[0].direction).assertEqual(MONOTONE_INCREASING);

      const shifted = provider.analyze('3^(2*x + 1)', options);
      expect(shifted.yIntercept === null ? -1 : shifted.yIntercept).assertEqual(3);
      expect(shifted.monotone[0].direction).assertEqual(MONOTONE_INCREASING);

      const decaying = provider.analyze('2^(-x)', options);
      expect(decaying.monotone[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(contains(decaying.range, 1)).assertTrue();
    });

    it('analyzes negated and scaled exponentials', 0, () => {
      const options = new AnalysisOptions();
      const negated = provider.analyze('-e^x', options);
      expect(contains(negated.range, 0)).assertFalse();
      expect(contains(negated.range, -1)).assertTrue();
      expect(negated.yIntercept === null ? 1 : negated.yIntercept).assertEqual(-1);
      expect(negated.monotone[0].direction).assertEqual(MONOTONE_DECREASING);

      const scaled = provider.analyze('2*e^x', options);
      expect(contains(scaled.range, 0)).assertFalse();
      expect(scaled.yIntercept === null ? -1 : scaled.yIntercept).assertEqual(2);
      expect(scaled.xIntercepts.length).assertEqual(0);
      expect(scaled.monotone[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('reuses the log-exp families for non-affine exponents', 0, () => {
      const options = new AnalysisOptions();
      const quadratic = provider.analyze('e^(x^2)', options);
      expect(data_hasAllRealDomain(quadratic)).assertTrue();
      // exp(x^2) ∈ [1, ∞)
      expect(contains(quadratic.range, 1)).assertTrue();
      expect(contains(quadratic.range, 0.5)).assertFalse();
      expect(quadratic.xIntercepts.length).assertEqual(0);
      expect(quadratic.minima.length).assertEqual(1);

      const gaussian = provider.analyze('e^(-x^2)', options);
      // 值域 (0, 1]：1 取得到、0 取不到
      expect(contains(gaussian.range, 1)).assertTrue();
      expect(contains(gaussian.range, 0)).assertFalse();
      expect(gaussian.maxima.length).assertEqual(1);
      expect(gaussian.xIntercepts.length).assertEqual(0);

      // e^(sin(x)) 的值域由内层精确值域组合得到 [1/e, e]
      const oscillating = provider.analyze('e^(sin(x))', options);
      expect(contains(oscillating.range, Math.E)).assertTrue();
      expect(contains(oscillating.range, 1 / Math.E)).assertTrue();
      expect(oscillating.overrides === null ? '' : oscillating.overrides.range).assertEqual('[1/e, e]');
    });

    it('reports an empty domain when the outer function has no defined points', 0, () => {
      const options = new AnalysisOptions();
      const data = provider.analyze('ln(cos(x) - 1)', options);
      expect(data.domain === null ? -1 : data.domain.isEmpty()).assertTrue();
      expect(data.range === null ? -1 : data.range.isEmpty()).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.monotone.length).assertEqual(0);
    });

    it('accepts ASCII pi in the parser and the numeric fallback', 0, () => {
      const parser = new CasParser();
      const node = parser.parse('2*pi');
      expect(node === null).assertFalse();
      if (node !== null) {
        const value = new CasEvaluator().evaluateAt(node, 0);
        expect(Math.abs(value - 2 * Math.PI) < 1e-12).assertTrue();
      }
      const providerData = provider.analyze('sin(x + pi/4)', new AnalysisOptions());
      expect(providerData.overrides === null ? '' : providerData.overrides.periodicity).assertEqual('2π');
      expect(providerData.overrides === null ? true : providerData.overrides.range).assertEqual('y ∈ [-1, 1]');
    });

    it('does not report underflow plateaus as zeros in the numeric fallback', 0, () => {
      const numeric = new NumericAnalysisProvider();
      const data = numeric.analyze('exp(-x)', new AnalysisOptions());
      // exp(−x) 在 x > 20 后全部小于 1e-9，旧实现每个采样点都算零点
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.range === null ? true : data.range.contains(0.5)).assertTrue();
    });

    it('caps tail samples so they cannot become range endpoints', 0, () => {
      const numeric = new NumericAnalysisProvider();
      const data = numeric.analyze('exp(x)*sin(x)', new AnalysisOptions());
      for (let i = 0; i < data.minima.length; i++) {
        expect(Math.abs(data.minima[i].y) <= 1e6).assertTrue();
      }
      for (let i = 0; i < data.maxima.length; i++) {
        expect(Math.abs(data.maxima[i].y) <= 1e6).assertTrue();
      }
    });
  });
}

function data_hasAllRealDomain(data: any): boolean {
  return data.domain !== null && data.domain.isAll();
}
