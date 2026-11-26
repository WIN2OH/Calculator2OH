import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  PARITY_EVEN,
  PARITY_NEITHER,
  PARITY_ODD,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

/**
 * 三角外层线性变换与绝对值三角的回归测试（CAS 优化第二步）。
 *
 * 这两类表达式原先全部落在数值兜底：`2*sin(x)` 的值域是 [-1.9999929, 1.9999929]、
 * 极值/单调给 8 个采样点；`sin(x)+1` 的相切零点被漏掉；`abs(sin(x))` 的周期
 * 与值域也来自采样。现在这些字段都应是周期族文本。
 */

function contains(set: any, value: number): boolean {
  return set === null ? false : set.contains(value);
}

export default function casScaledTrigTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasScaledTrig', () => {
    it('scales amplitude and keeps the zero family', 0, () => {
      const data = provider.analyze('2*sin(x)', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.range === null ? false : contains(data.range, 2)).assertTrue();
      expect(data.range === null ? true : contains(data.range, 2.5)).assertFalse();
      expect(data.overrides === null ? '' : data.overrides.xIntercepts[0])
        .assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.minima[0])
        .assertEqual('(2πn₁ + 3π/2, −2), n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.maxima[0])
        .assertEqual('(2πn₁ + π/2, 2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(0);
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
      expect(data.overrides === null ? -1 : data.overrides.monotoneRows.length).assertEqual(2);
    });

    it('flips extrema and monotonicity when the sign is negative', 0, () => {
      const data = provider.analyze('-sin(x)', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.minima[0])
        .assertEqual('(2πn₁ + π/2, −1), n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.maxima[0])
        .assertEqual('(2πn₁ + 3π/2, 1), n₁ ∈ ℤ');
      expect(data.overrides === null ? '' : data.overrides.monotoneRows[0].direction)
        .assertEqual(MONOTONE_INCREASING);
      expect(data.parity).assertEqual(PARITY_ODD);
    });

    it('handles division by a constant and scaled argument', 0, () => {
      const halved = provider.analyze('sin(x)/2', new AnalysisOptions());
      expect(halved.range === null ? false : contains(halved.range, 0.5)).assertTrue();
      expect(halved.overrides === null ? '' : halved.overrides.maxima[0])
        .assertEqual('(2πn₁ + π/2, 0.5), n₁ ∈ ℤ');

      const scaledArgument = provider.analyze('3*cos(2*x)', new AnalysisOptions());
      expect(scaledArgument.range === null ? false : contains(scaledArgument.range, 3)).assertTrue();
      expect(scaledArgument.yIntercept === null ? -1 : scaledArgument.yIntercept).assertEqual(3);
      expect(scaledArgument.parity).assertEqual(PARITY_EVEN);
      expect(scaledArgument.overrides === null ? '' : scaledArgument.overrides.periodicity).assertEqual('π');
    });

    it('expresses tangent zeros of a shifted sinusoid', 0, () => {
      const lifted = provider.analyze('sin(x) + 1', new AnalysisOptions());
      expect(lifted.range === null ? false : contains(lifted.range, 0)).assertTrue();
      expect(lifted.range === null ? false : contains(lifted.range, 2)).assertTrue();
      // 相切零点在极小值处，采样变号检测发现不了
      expect(lifted.overrides === null ? '' : lifted.overrides.xIntercepts[0])
        .assertEqual('(2πn₁ + 3π/2, 0), n₁ ∈ ℤ');
      expect(lifted.overrides === null ? '' : lifted.overrides.minima[0])
        .assertEqual('(2πn₁ + 3π/2, 0), n₁ ∈ ℤ');
      expect(lifted.parity).assertEqual(PARITY_NEITHER);
      expect(lifted.yIntercept === null ? -1 : lifted.yIntercept).assertEqual(1);

      const dropped = provider.analyze('sin(x) - 1', new AnalysisOptions());
      expect(dropped.overrides === null ? '' : dropped.overrides.xIntercepts[0])
        .assertEqual('(2πn₁ + π/2, 0), n₁ ∈ ℤ');
    });

    it('reports no zeros when the shift exceeds the amplitude', 0, () => {
      const above = provider.analyze('2*sin(x) + 3', new AnalysisOptions());
      expect(above.range === null ? false : contains(above.range, 1)).assertTrue();
      expect(above.range === null ? false : contains(above.range, 5)).assertTrue();
      expect(above.overrides === null ? -1 : above.overrides.xIntercepts.length).assertEqual(0);
      expect(above.overrides === null ? '' : above.overrides.minima[0])
        .assertEqual('(2πn₁ + 3π/2, 1), n₁ ∈ ℤ');

      const below = provider.analyze('cos(x) - 2', new AnalysisOptions());
      expect(below.overrides === null ? -1 : below.overrides.xIntercepts.length).assertEqual(0);
      expect(below.overrides === null ? '' : below.overrides.maxima[0])
        .assertEqual('(2πn₁, −1), n₁ ∈ ℤ');
    });

    it('keeps sampled zeros for an unexpressible shift', 0, () => {
      // |c| < |A|：零点不在极值上，保留数值采样（相位不再是 π 的有理分数）
      const data = provider.analyze('-2*cos(x) + 1', new AnalysisOptions());
      expect(data.overrides === null ? true : data.overrides.xIntercepts).assertEqual(null);
      expect(data.xIntercepts.length > 0).assertTrue();
    });

    it('scales reciprocal ranges and asymptotes', 0, () => {
      const data = provider.analyze('sec(x) + 2', new AnalysisOptions());
      expect(data.range === null ? false : contains(data.range, 3)).assertTrue();
      expect(data.range === null ? true : contains(data.range, 2)).assertFalse();
      expect(data.overrides === null ? '' : data.overrides.verticalAsymptotes[0])
        .assertEqual('x = π/2 + πn₁, n₁ ∈ ℤ');
      expect(data.overrides === null ? -1 : data.overrides.monotoneRows.length).assertEqual(4);
      expect(data.parity).assertEqual(PARITY_NEITHER);
    });

    it('folds same-frequency sine and cosine products into the doubled-angle family', 0, () => {
      // sin(x)·cos(x) = sin(2x)/2：由 TrigCombinationAnalysis 接管（详见 CasTrigCombination）
      const data = provider.analyze('sin(x)*cos(x)', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.range).assertEqual('y ∈ [-0.5, 0.5]');
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('π');
      expect(data.parity).assertEqual(PARITY_ODD);
    });

    it('analyzes absolute sine and cosine exactly', 0, () => {
      const sine = provider.analyze('abs(sin(x))', new AnalysisOptions());
      expect(sine.range === null ? false : contains(sine.range, 0)).assertTrue();
      expect(sine.range === null ? false : contains(sine.range, 1)).assertTrue();
      expect(sine.range === null ? true : contains(sine.range, 1.5)).assertFalse();
      expect(sine.overrides === null ? '' : sine.overrides.xIntercepts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(sine.overrides === null ? '' : sine.overrides.minima[0]).assertEqual('(πn₁, 0), n₁ ∈ ℤ');
      expect(sine.overrides === null ? '' : sine.overrides.maxima[0])
        .assertEqual('(π/2 + πn₁, 1), n₁ ∈ ℤ');
      // 周期减半
      expect(sine.overrides === null ? '' : sine.overrides.periodicity).assertEqual('π');
      expect(sine.parity).assertEqual(PARITY_EVEN);
      expect(sine.overrides === null ? '' : sine.overrides.monotoneRows[0].direction)
        .assertEqual(MONOTONE_INCREASING);
      expect(sine.overrides === null ? '' : sine.overrides.monotoneRows[1].direction)
        .assertEqual(MONOTONE_DECREASING);

      const cosine = provider.analyze('abs(cos(x))', new AnalysisOptions());
      expect(cosine.overrides === null ? '' : cosine.overrides.xIntercepts[0])
        .assertEqual('x = π/2 + πn₁, n₁ ∈ ℤ');
      expect(cosine.yIntercept === null ? -1 : cosine.yIntercept).assertEqual(1);
    });

    it('analyzes absolute tan/sec variants with their own domains', 0, () => {
      const tangent = provider.analyze('abs(tan(x))', new AnalysisOptions());
      expect(tangent.overrides === null ? '' : tangent.overrides.domain)
        .assertEqual('x ≠ π/2 + πn₁, n₁ ∈ ℤ');
      expect(tangent.range === null ? false : contains(tangent.range, 0)).assertTrue();
      expect(tangent.overrides === null ? '' : tangent.overrides.periodicity).assertEqual('π');

      const secant = provider.analyze('abs(sec(x))', new AnalysisOptions());
      expect(secant.range === null ? true : contains(secant.range, 0.5)).assertFalse();
      expect(secant.range === null ? false : contains(secant.range, 1)).assertTrue();
      expect(secant.overrides === null ? -1 : secant.overrides.xIntercepts.length).assertEqual(0);
      expect(secant.overrides === null ? '' : secant.overrides.minima[0])
        .assertEqual('(πn₁, 1), n₁ ∈ ℤ');
    });
  });
}
