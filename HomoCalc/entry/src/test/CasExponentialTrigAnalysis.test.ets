import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
} from '../main/ets/model/cas/Types';
import { CasParser } from '../main/ets/model/cas/Parser';
import { simplify } from '../main/ets/model/cas/Simplifier';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { analyzeExponentialTrig } from '../main/ets/model/cas/ExponentialTrigAnalysis';

/**
 * 指数×三角乘积族（A·e^(k·x+c)·sin/cos(m·x+φ)）的锁定测试。
 *
 * 面板文本以原版 Windows 计算器的 e^x·sin(x) 结果为准：
 *   零点 x = πn₁；极大值 (2πn₁ + 3π/4, √2e^(2πn₁ + 3π/4)/2)；
 *   极小值 (2πn₁ + 7π/4, −√2e^(2πn₁ + 7π/4)/2)。
 * 值域原版给不出结论，这里由指数因子与振荡的符号结构证明为 ℝ。
 */

/** 取零点 / 极小值 / 极大值首行文本，缺失时给空串便于断言 */
function firstTexts(data: GraphAnalysisData): string[] {
  const overrides: AnalysisTextOverrides | null = data.overrides;
  if (overrides === null) {
    return ['', '', ''];
  }
  const zeros: string[] = overrides.xIntercepts === null ? [] : overrides.xIntercepts;
  const minima: string[] = overrides.minima === null ? [] : overrides.minima;
  const maxima: string[] = overrides.maxima === null ? [] : overrides.maxima;
  return [
    zeros.length > 0 ? zeros[0] : '',
    minima.length > 0 ? minima[0] : '',
    maxima.length > 0 ? maxima[0] : '',
  ];
}

function parsedSimplified(expression: string): ExprNode | null {
  const parser = new CasParser();
  let node: ExprNode | null = parser.parse(expression);
  if (node === null) {
    return null;
  }
  try {
    return simplify(node);
  } catch (error) {
    return node;
  }
}

export default function casExponentialTrigAnalysisTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasExponentialTrigAnalysis', () => {
    it('matches the original e^x·sin(x) families exactly', 0, () => {
      const data: GraphAnalysisData = provider.analyze('e^x*sin(x)', new AnalysisOptions());
      expect(data.error).assertEqual('');
      const overrides: AnalysisTextOverrides | null = data.overrides;
      expect(overrides === null ? '' : overrides.domain).assertEqual('x ∈ ℝ');
      expect(overrides === null ? '' : overrides.range).assertEqual('y ∈ ℝ');
      const texts: string[] = firstTexts(data);
      expect(texts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(texts[1]).assertEqual('(2πn₁ + 7π/4, −√2e^(2πn₁ + 7π/4)/2), n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(2πn₁ + 3π/4, √2e^(2πn₁ + 3π/4)/2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(0);
      expect(overrides === null || overrides.yIntercepts === null ? '' : overrides.yIntercepts[0])
        .assertEqual('y = 0');
      expect(data.parity).assertEqual('neither');
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes.length).assertEqual(1);
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes[0]).assertEqual(0);
      expect(data.verticalAsymptotes.length).assertEqual(0);
      expect(data.range === null ? false : data.range.isAll()).assertTrue();
    });

    it('gives the inflection families and monotone rows for e^x·sin(x)', 0, () => {
      const data: GraphAnalysisData = provider.analyze('e^x*sin(x)', new AnalysisOptions());
      const overrides: AnalysisTextOverrides | null = data.overrides;
      const inflections: string[] = overrides === null || overrides.inflections === null
        ? [] : overrides.inflections;
      expect(inflections.length).assertEqual(2);
      expect(inflections[0]).assertEqual('(2πn₁ + π/2, e^(2πn₁ + π/2)), n₁ ∈ ℤ');
      expect(inflections[1]).assertEqual('(2πn₁ + 3π/2, −e^(2πn₁ + 3π/2)), n₁ ∈ ℤ');
      const rows = overrides === null || overrides.monotoneRows === null ? [] : overrides.monotoneRows;
      expect(rows.length).assertEqual(2);
      expect(rows[0].interval).assertEqual('(2πn₁ + 3π/4, 2πn₁ + 7π/4), n₁ ∈ ℤ');
      expect(rows[0].direction).assertEqual(MONOTONE_DECREASING);
      expect(rows[1].interval).assertEqual('(2πn₁ + 7π/4, 2πn₁ + 11π/4), n₁ ∈ ℤ');
      expect(rows[1].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes e^x·cos(x) with cos zeros and π/4 extrema', 0, () => {
      const data: GraphAnalysisData = provider.analyze('e^x*cos(x)', new AnalysisOptions());
      const texts: string[] = firstTexts(data);
      expect(texts[0]).assertEqual('x = πn₁ + π/2, n₁ ∈ ℤ');
      expect(texts[1]).assertEqual('(2πn₁ + 5π/4, −√2e^(2πn₁ + 5π/4)/2), n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(2πn₁ + π/4, √2e^(2πn₁ + π/4)/2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -1 : data.yIntercept).assertEqual(1);
    });

    it('swaps extrema when the product is negated', 0, () => {
      const data: GraphAnalysisData = provider.analyze('-e^x*sin(x)', new AnalysisOptions());
      const texts: string[] = firstTexts(data);
      expect(texts[1]).assertEqual('(2πn₁ + 3π/4, −√2e^(2πn₁ + 3π/4)/2), n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(2πn₁ + 7π/4, √2e^(2πn₁ + 7π/4)/2), n₁ ∈ ℤ');
      const rows = data.overrides === null || data.overrides.monotoneRows === null
        ? [] : data.overrides.monotoneRows;
      expect(rows[0].direction).assertEqual(MONOTONE_INCREASING);
    });

    it('scales the families with e^(2x)·sin(2x)', 0, () => {
      const data: GraphAnalysisData = provider.analyze('e^(2*x)*sin(2*x)', new AnalysisOptions());
      const texts: string[] = firstTexts(data);
      expect(texts[0]).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(texts[1]).assertEqual('(πn₁ + 7π/8, −√2e^(2πn₁ + 7π/4)/2), n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(πn₁ + 3π/8, √2e^(2πn₁ + 3π/4)/2), n₁ ∈ ℤ');
    });

    it('handles a radian phase constant (sin(x+1))', 0, () => {
      const data: GraphAnalysisData = provider.analyze('e^x*sin(x+1)', new AnalysisOptions());
      const texts: string[] = firstTexts(data);
      expect(texts[0]).assertEqual('x = πn₁ − 1, n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(2πn₁ + 3π/4 − 1, √2e^(2πn₁ + 3π/4 − 1)/2), n₁ ∈ ℤ');
      const yValue: number = data.yIntercept === null ? 0 : data.yIntercept;
      expect(Math.abs(yValue - Math.sin(1)) < 1e-12).assertTrue();
    });

    it('normalizes division by the exponential to a decaying product', 0, () => {
      const data: GraphAnalysisData = provider.analyze('sin(x)/e^x', new AnalysisOptions());
      const texts: string[] = firstTexts(data);
      expect(texts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(texts[1]).assertEqual('(2πn₁ + 5π/4, −√2e^(−2πn₁ − 5π/4)/2), n₁ ∈ ℤ');
      expect(texts[2]).assertEqual('(2πn₁ + π/4, √2e^(−2πn₁ − π/4)/2), n₁ ∈ ℤ');
    });

    it('leaves products with unequal slopes to the numeric fallback', 0, () => {
      const node: ExprNode | null = parsedSimplified('e^x*sin(2*x)');
      if (node === null) {
        expect(false).assertTrue();
        return;
      }
      expect(analyzeExponentialTrig(node) === null).assertTrue();
      const data: GraphAnalysisData = provider.analyze('e^x*sin(2*x)', new AnalysisOptions());
      expect(data.overrides === null).assertTrue();
    });

    it('skips the family outside radian mode', 0, () => {
      const options = new AnalysisOptions();
      options.trigUnit = 'deg';
      const data: GraphAnalysisData = provider.analyze('e^x*sin(x)', options);
      expect(data.overrides === null).assertTrue();
    });
  });
}
