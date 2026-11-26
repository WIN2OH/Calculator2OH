import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { composeCompositeRange, composeInverseTrigRange, innerRangeOf, InverseTrigRange } from '../main/ets/model/cas/CompositeRangeAnalysis';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { AnalysisOptions } from '../main/ets/model/cas/Types';
import { IntervalSet } from '../main/ets/model/cas/IntervalSet';

/**
 * 复合函数值域组合测试：锁定「外层精确值域作用在内层值域上」的采样前符号结果。
 */

function parse(expression: string): ExprNode {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return node;
}

function rangeOf(expression: string): IntervalSet | null {
  return composeCompositeRange(parse(expression));
}

function innerOf(expression: string): IntervalSet | null {
  return innerRangeOf(parse(expression));
}

function contains(set: IntervalSet | null, value: number): boolean {
  return set !== null && set.contains(value);
}

export default function casCompositeRangeTest() {
  describe('CasCompositeRange', () => {
    it('composes sin/cos over the full real range', 0, () => {
      const sine = rangeOf('sin(tan(x))');
      expect(sine === null ? -1 : sine.intervalCount()).assertEqual(1);
      expect(contains(sine, 1)).assertTrue();
      expect(contains(sine, -1)).assertTrue();
      expect(contains(sine, 0)).assertTrue();
      expect(contains(sine, 1.5)).assertFalse();

      const cosine = rangeOf('cos(cot(x))');
      expect(contains(cosine, 1)).assertTrue();
      expect(contains(cosine, -1)).assertTrue();
      expect(contains(cosine, 2)).assertFalse();

      // 缩放参数后仍取遍 ℝ
      expect(contains(rangeOf('sin(2*tan(x))'), 1)).assertTrue();
      expect(contains(rangeOf('cos(tan(x)/2)'), -1)).assertTrue();
    });

    it('composes over bounded inner ranges', 0, () => {
      // sin(cos(x))：cos ∈ [-1, 1] → sin([-1,1]) = [-sin1, sin1]
      const nested = rangeOf('sin(cos(x))');
      expect(contains(nested, 0.8)).assertTrue();
      expect(contains(nested, 0.9)).assertFalse();
      // tan(sin(x))：sin ∈ [-1,1] → [-tan1, tan1]
      const tangent = rangeOf('tan(sin(x))');
      expect(contains(tangent, 1.5)).assertTrue();
      expect(contains(tangent, 2)).assertFalse();
    });

    it('composes abs and exp outers', 0, () => {
      const absolute = rangeOf('abs(tan(x))');
      expect(contains(absolute, 0)).assertTrue();
      expect(contains(absolute, 1e6)).assertTrue();
      expect(contains(absolute, -1)).assertFalse();

      const exponential = rangeOf('exp(tan(x))');
      expect(contains(exponential, 1)).assertTrue();
      expect(contains(exponential, 1e6)).assertTrue();
      expect(contains(exponential, 0)).assertFalse();
      expect(contains(exponential, -1)).assertFalse();
    });

    it('handles powers in the inner expression', 0, () => {
      // x^2 ∈ [0, ∞) → sin 取遍 [-1, 1]
      const squared = rangeOf('sin(x^2)');
      expect(contains(squared, 1)).assertTrue();
      expect(contains(squared, -1)).assertTrue();
      // x^3 ∈ ℝ → tan 取遍 ℝ
      const cubed = rangeOf('tan(x^3)');
      expect(cubed === null ? false : cubed.isAll()).assertTrue();
    });

    it('derives inner ranges for nested helpers', 0, () => {
      const sine = innerOf('sin(x)');
      expect(contains(sine, 1)).assertTrue();
      expect(contains(sine, 0.5)).assertTrue();
      expect(contains(sine, 1.1)).assertFalse();
      const scaled = innerOf('2*sin(x)');
      expect(contains(scaled, 1.9)).assertTrue();
      expect(contains(scaled, 2.1)).assertFalse();
      const secant = innerOf('sec(x)');
      expect(contains(secant, 2)).assertTrue();
      expect(contains(secant, 0)).assertFalse();
      expect(contains(secant, 0.5)).assertFalse();
    });

    it('declines unsupported compositions', 0, () => {
      expect(rangeOf('sqrt(tan(x))') === null).assertTrue();
      expect(rangeOf('sin(x) + tan(x)') === null).assertTrue();
      expect(rangeOf('x^2') === null).assertTrue();
      // ln(sin(x)) 现在可组合为 (-∞, 0]，由下一个用例覆盖
      expect(rangeOf('ln(sin(x))') === null).assertFalse();
    });

    it('maps ln and log over exact inner ranges', 0, () => {
      // sin(x)+√2 ∈ [√2−1, √2+1]（常数 √2 是 sqrt 节点，需常数折叠）
      const logSine = rangeOf('ln(sin(x)+sqrt(2))');
      expect(logSine === null ? -1 : logSine.intervalCount()).assertEqual(1);
      const sineInterval = logSine === null ? null : logSine.getIntervals()[0];
      expect(sineInterval === null ? false
        : Math.abs(sineInterval.low - Math.log(Math.SQRT2 - 1)) < 1e-12).assertTrue();
      expect(sineInterval === null ? false
        : Math.abs(sineInterval.high - Math.log(Math.SQRT2 + 1)) < 1e-12).assertTrue();
      expect(sineInterval === null ? false : sineInterval.lowClosed).assertTrue();
      expect(sineInterval === null ? false : sineInterval.highClosed).assertTrue();

      // 十进 log：端点除以 ln 10
      const decimal = rangeOf('log(sin(x)+sqrt(2))');
      const decimalInterval = decimal === null ? null : decimal.getIntervals()[0];
      expect(decimalInterval === null ? false
        : Math.abs(decimalInterval.high - Math.log10(Math.SQRT2 + 1)) < 1e-12).assertTrue();

      // 内层跨 0：ln(cos(x)+0.5) 的负段不贡献，端点 0 取不到
      const crossing = rangeOf('ln(cos(x)+0.5)');
      const crossingInterval = crossing === null ? null : crossing.getIntervals()[0];
      expect(crossingInterval === null ? false
        : crossingInterval.low === Number.NEGATIVE_INFINITY).assertTrue();
      expect(crossingInterval === null ? false
        : Math.abs(crossingInterval.high - Math.log(1.5)) < 1e-12).assertTrue();
      expect(crossingInterval === null ? false : crossingInterval.highClosed).assertTrue();

      // ln(x^2+1) → [0, ∞)：内层 [1, ∞) 单调映射，0 端闭合
      const polynomial = rangeOf('ln(x^2+1)');
      const polynomialInterval = polynomial === null ? null : polynomial.getIntervals()[0];
      expect(polynomialInterval === null ? false
        : polynomialInterval.low === 0 && polynomialInterval.lowClosed).assertTrue();
      expect(polynomialInterval === null ? false
        : polynomialInterval.high === Number.POSITIVE_INFINITY).assertTrue();

      // 外层仿射包装：2·ln(sin(x)+√2)+1
      const wrapped = rangeOf('2*ln(sin(x)+sqrt(2))+1');
      const wrappedInterval = wrapped === null ? null : wrapped.getIntervals()[0];
      expect(wrappedInterval === null ? false
        : Math.abs(wrappedInterval.low - (1 + 2 * Math.log(Math.SQRT2 - 1))) < 1e-12).assertTrue();
      expect(wrappedInterval === null ? false
        : Math.abs(wrappedInterval.high - (1 + 2 * Math.log(Math.SQRT2 + 1))) < 1e-12).assertTrue();

      // ln 叠在 abs 上：abs(sin(x)) ∈ [0, 1] → (-∞, 0]，0 端闭合
      const absolute = rangeOf('ln(abs(sin(x)))');
      const absoluteInterval = absolute === null ? null : absolute.getIntervals()[0];
      expect(absoluteInterval === null ? false
        : absoluteInterval.low === Number.NEGATIVE_INFINITY).assertTrue();
      expect(absoluteInterval === null ? false
        : absoluteInterval.high === 0 && absoluteInterval.highClosed).assertTrue();

      // sqrt 外层仍不合成
      expect(rangeOf('sqrt(sin(x)+2)') === null).assertTrue();
    });

    it('publishes the composed range through the numeric fallback', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const data = provider.analyze('sin(tan(x))', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(contains(data.range, 1)).assertTrue();
      expect(contains(data.range, -1)).assertTrue();
      expect(contains(data.range, 1.5)).assertFalse();
      // 周期与奇偶性同样由符号路径给出
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('π');
      expect(data.parity).assertEqual('odd');
    });
    it('composes inverse-trig outer ranges with exact π text', 0, () => {
      const atan = composeInverseTrigRange(parse('atan(x^2)'));
      expect(atan === null ? '' : atan.text).assertEqual('y ∈ [0, π/2)');
      const shifted = composeInverseTrigRange(parse('atan(x^2+1)'));
      expect(shifted === null ? '' : shifted.text).assertEqual('y ∈ [π/4, π/2)');
      const bounded = composeInverseTrigRange(parse('atan(sin(x))'));
      expect(bounded === null ? '' : bounded.text).assertEqual('y ∈ [-π/4, π/4]');
      const arcsine = composeInverseTrigRange(parse('asin(x^2)'));
      expect(arcsine === null ? '' : arcsine.text).assertEqual('y ∈ [0, π/2]');
      const arccosine = composeInverseTrigRange(parse('acos(x^2)'));
      expect(arccosine === null ? '' : arccosine.text).assertEqual('y ∈ [0, π/2]');
      // 值域端点不是 π 分数时只给数值区间，不强行排版
      const nonSpecial = composeInverseTrigRange(parse('atan(x^2+2)'));
      expect(nonSpecial === null ? 'null' : nonSpecial.text).assertEqual('');

      // provider 层：atan(x^2) 的面板文本与 asin(x^2+2) 的空定义域
      const provider = new SymbolicAnalysisProvider();
      const composite = provider.analyze('atan(x^2)', new AnalysisOptions());
      expect(composite.overrides === null ? '' : composite.overrides.range).assertEqual('y ∈ [0, π/2)');
      expect(composite.range === null ? false : composite.range.contains(1.5)).assertTrue();
      expect(composite.range === null ? true : composite.range.contains(Math.PI / 2)).assertFalse();
      const empty = provider.analyze('asin(x^2+2)', new AnalysisOptions());
      expect(empty.domain === null ? true : empty.domain.isEmpty()).assertTrue();
      expect(empty.range === null ? true : empty.range.isEmpty()).assertTrue();
    });
  });
}
