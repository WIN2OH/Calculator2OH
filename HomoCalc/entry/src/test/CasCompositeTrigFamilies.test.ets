import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import {
  analyzeCompositeTrigFamilies,
  CompositeTrigFamiliesResult,
} from '../main/ets/model/cas/CompositeTrigFamilies';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { AnalysisOptions, MONOTONE_INCREASING, MONOTONE_DECREASING } from '../main/ets/model/cas/Types';

/**
 * 复合三角函数的周期族事实测试：锁定 arctan 型双参数族与有界内层继承族。
 */

function facts(expression: string): CompositeTrigFamiliesResult | null {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) {
    throw new Error('Failed to parse: ' + expression);
  }
  return analyzeCompositeTrigFamilies(node);
}

function rowInterval(result: CompositeTrigFamiliesResult | null, index: number): string {
  if (result === null || result.monotone === null || result.monotone.length <= index) {
    return '';
  }
  return result.monotone[index].interval;
}

function rowDirection(result: CompositeTrigFamiliesResult | null, index: number): string {
  if (result === null || result.monotone === null || result.monotone.length <= index) {
    return '';
  }
  return result.monotone[index].direction;
}

function firstOf(values: string[] | null): string {
  return values === null || values.length === 0 ? '' : values[0];
}

function listLength(values: string[] | null): number {
  return values === null ? -1 : values.length;
}

export default function casCompositeTrigFamiliesTest() {
  describe('CasCompositeTrigFamilies', () => {
    it('gives arctan families for sin over tan', 0, () => {
      const result = facts('sin(tan(x))');
      expect(result === null ? -1 : (result.monotone === null ? -1 : result.monotone.length))
        .assertEqual(2);
      expect(rowInterval(result, 0))
        .assertEqual('(arctan(π(4m₁ − 1)/2) + πn₁, arctan(π(4m₁ + 1)/2) + πn₁), m₁, n₁ ∈ ℤ');
      expect(rowDirection(result, 0)).assertEqual(MONOTONE_INCREASING);
      expect(rowInterval(result, 1))
        .assertEqual('(arctan(π(4m₁ + 1)/2) + πn₁, arctan(π(4m₁ + 3)/2) + πn₁), m₁, n₁ ∈ ℤ');
      expect(rowDirection(result, 1)).assertEqual(MONOTONE_DECREASING);
      expect(firstOf(result === null ? null : result.zeros))
        .assertEqual('x = arctan(πm₁) + πn₁, m₁, n₁ ∈ ℤ');
      expect(firstOf(result === null ? null : result.maxima))
        .assertEqual('(arctan(π(4m₁ + 1)/2) + πn₁, 1), m₁, n₁ ∈ ℤ');
      expect(firstOf(result === null ? null : result.minima))
        .assertEqual('(arctan(π(4m₁ + 3)/2) + πn₁, −1), m₁, n₁ ∈ ℤ');
    });

    it('gives arctan families for cos over tan', 0, () => {
      const result = facts('cos(tan(x))');
      expect(rowInterval(result, 0))
        .assertEqual('(arctan(2πm₁) + πn₁, arctan(π(2m₁ + 1)) + πn₁), m₁, n₁ ∈ ℤ');
      expect(rowDirection(result, 0)).assertEqual(MONOTONE_DECREASING);
      expect(rowDirection(result, 1)).assertEqual(MONOTONE_INCREASING);
      expect(firstOf(result === null ? null : result.zeros))
        .assertEqual('x = arctan(π(2m₁ + 1)/2) + πn₁, m₁, n₁ ∈ ℤ');
      expect(firstOf(result === null ? null : result.maxima))
        .assertEqual('(arctan(2πm₁) + πn₁, 1), m₁, n₁ ∈ ℤ');
    });

    it('clears sampled extrema for tan/cot outers', 0, () => {
      const tangent = facts('tan(tan(x))');
      expect(rowInterval(tangent, 0))
        .assertEqual('(arctan(π(2m₁ − 1)/2) + πn₁, arctan(π(2m₁ + 1)/2) + πn₁), m₁, n₁ ∈ ℤ');
      expect(tangent === null ? -1 : listLength(tangent.minima)).assertEqual(0);
      expect(tangent === null ? -1 : listLength(tangent.maxima)).assertEqual(0);
      expect(firstOf(tangent === null ? null : tangent.zeros))
        .assertEqual('x = arctan(πm₁) + πn₁, m₁, n₁ ∈ ℤ');

      const cotangent = facts('cot(tan(x))');
      expect(rowInterval(cotangent, 0))
        .assertEqual('(arctan(πm₁) + πn₁, arctan(π(m₁ + 1)) + πn₁), m₁, n₁ ∈ ℤ');
      expect(rowDirection(cotangent, 0)).assertEqual(MONOTONE_DECREASING);
    });

    it('inherits monotone rows for bounded inner expressions', 0, () => {
      // sin(sin(x))：sin 在 [−1, 1] 上递增，单调区间与 sin(x) 相同
      const sine = facts('sin(sin(x))');
      expect(sine === null ? -1 : (sine.monotone === null ? -1 : sine.monotone.length))
        .assertEqual(2);
      expect(rowInterval(sine, 0)).assertEqual('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ');
      expect(rowDirection(sine, 0)).assertEqual(MONOTONE_DECREASING);
      expect(firstOf(sine === null ? null : sine.zeros)).assertEqual('x = πn₁, n₁ ∈ ℤ');

      // tan(sin(x))：tan 同样在 [−1, 1] 上递增
      const tangent = facts('tan(sin(x))');
      expect(tangent === null ? -1 : (tangent.monotone === null ? -1 : tangent.monotone.length))
        .assertEqual(2);
    });

    it('declines compositions outside the provable cases', 0, () => {
      expect(facts('sin(tan(x^2))') === null).assertTrue();
      expect(facts('sin(x)') === null).assertTrue();
      expect(facts('cos(cos(x))') === null).assertTrue();
      expect(facts('sin(tan(2x))') === null).assertTrue();
    });

    it('publishes the families through the numeric fallback', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const data = provider.analyze('sin(tan(x))', new AnalysisOptions());
      const overrides = data.overrides;
      expect(overrides === null ? -1 : (overrides.monotoneRows === null ? -1 : overrides.monotoneRows.length))
        .assertEqual(2);
      expect(overrides === null || overrides.monotoneRows === null
        ? '' : overrides.monotoneRows[0].interval)
        .assertEqual('(arctan(π(4m₁ − 1)/2) + πn₁, arctan(π(4m₁ + 1)/2) + πn₁), m₁, n₁ ∈ ℤ');
      expect(overrides === null || overrides.xIntercepts === null ? '' : overrides.xIntercepts[0])
        .assertEqual('x = arctan(πm₁) + πn₁, m₁, n₁ ∈ ℤ');
      expect(overrides === null || overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(arctan(π(4m₁ + 1)/2) + πn₁, 1), m₁, n₁ ∈ ℤ');
    });
  });
}