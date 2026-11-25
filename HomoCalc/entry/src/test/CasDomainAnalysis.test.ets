import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { analyzeDomain, analyzeDomainDetailed } from '../main/ets/model/cas/DomainAnalysis';
import { IntervalSet } from '../main/ets/model/cas/IntervalSet';
import { AnalysisOptions } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function domainOf(expression: string): IntervalSet | null {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) throw new Error('parse failed: ' + expression);
  return analyzeDomain(node);
}

/** 复合定义域族文本；无法确定时返回空串 */
function familyOf(expression: string): string {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) throw new Error('parse failed: ' + expression);
  const result = analyzeDomainDetailed(node, true);
  return result === null ? '' : result.familyText;
}

function countOf(domain: IntervalSet | null): number {
  return domain === null ? -1 : domain.intervalCount();
}

function contains(domain: IntervalSet | null, value: number): boolean {
  return domain !== null && domain.contains(value);
}

export default function casDomainAnalysisTest() {
  describe('CasDomainAnalysis', () => {
    it('handles square roots with nonnegative radicands', 0, () => {
      const domain = domainOf('sqrt(x)');
      expect(countOf(domain)).assertEqual(1);
      expect(contains(domain, 0)).assertTrue();
      expect(contains(domain, 1)).assertTrue();
      expect(contains(domain, -1)).assertFalse();
      const radicand = domainOf('sqrt(x^2 - 1)');
      expect(countOf(radicand)).assertEqual(2);
      expect(contains(radicand, -1)).assertTrue();
      expect(contains(radicand, 1)).assertTrue();
      expect(contains(radicand, 0)).assertFalse();
    });

    it('handles logarithms with positive arguments', 0, () => {
      const domain = domainOf('ln(x)');
      expect(countOf(domain)).assertEqual(1);
      expect(contains(domain, 0)).assertFalse();
      expect(contains(domain, 1)).assertTrue();
      const squared = domainOf('ln(x^2 - 1)');
      expect(countOf(squared)).assertEqual(2);
      expect(contains(squared, -1)).assertFalse();
      expect(contains(squared, 1)).assertFalse();
      expect(contains(squared, 2)).assertTrue();
    });

    it('combines division with root constraints', 0, () => {
      const domain = domainOf('1/sqrt(x)');
      expect(countOf(domain)).assertEqual(1);
      expect(contains(domain, 0)).assertFalse();
      expect(contains(domain, 1)).assertTrue();
    });

    it('excludes zeros of logarithmic denominators', 0, () => {
      const domain = domainOf('sqrt(x)/ln(x)');
      expect(countOf(domain)).assertEqual(2);
      expect(contains(domain, 0.5)).assertTrue();
      expect(contains(domain, 1)).assertFalse();
      expect(contains(domain, 2)).assertTrue();
    });

    it('handles rational denominators alongside roots', 0, () => {
      const domain = domainOf('sqrt(x + 2)/(x - 1)');
      expect(countOf(domain)).assertEqual(2);
      expect(contains(domain, -2)).assertTrue();
      expect(contains(domain, 0)).assertTrue();
      expect(contains(domain, 1)).assertFalse();
    });

    it('supports fractional powers', 0, () => {
      const domain = domainOf('x^0.5');
      expect(countOf(domain)).assertEqual(1);
      expect(contains(domain, 0)).assertTrue();
      expect(contains(domain, -1)).assertFalse();
    });

    it('accepts functions with an all-real domain', 0, () => {
      const domain = domainOf('sin(x)');
      expect(domain === null ? false : domain.isAll()).assertTrue();
    });

    it('declines periodic domains that are not a finite union', 0, () => {
      expect(domainOf('tan(x)') === null).assertTrue();
    });

    it('handles inverse trigonometric bounds', 0, () => {
      const domain = domainOf('asin(x/2)');
      expect(countOf(domain)).assertEqual(1);
      expect(contains(domain, -2)).assertTrue();
      expect(contains(domain, 2)).assertTrue();
      expect(contains(domain, 3)).assertFalse();
      const hyperbolic = domainOf('atanh(x)');
      expect(contains(hyperbolic, 0)).assertTrue();
      expect(contains(hyperbolic, -1)).assertFalse();
      expect(contains(hyperbolic, 1)).assertFalse();
    });

    it('excludes zeros of csch/coth', 0, () => {
      const domain = domainOf('csch(x)');
      expect(countOf(domain)).assertEqual(2);
      expect(contains(domain, 0)).assertFalse();
      expect(contains(domain, 1)).assertTrue();
    });

    it('reports an empty domain when the radicand is always negative', 0, () => {
      const domain = domainOf('sqrt(-1 - x^2)');
      expect(domain === null ? true : domain.isEmpty()).assertTrue();
    });

    it('keeps removable holes from cancelled rational factors', 0, () => {
      const domain = domainOf('sqrt((x^2 - 1)/(x - 1))');
      expect(countOf(domain)).assertEqual(2);
      expect(contains(domain, -0.5)).assertTrue();
      expect(contains(domain, 1)).assertFalse();
    });

    it('overrides the numeric domain in the analysis provider', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const root = provider.analyze('sqrt(x)', new AnalysisOptions());
      expect(root.domain === null ? false : root.domain.contains(0)).assertTrue();
      expect(root.domain === null ? true : root.domain.contains(-1)).assertFalse();
      const logarithm = provider.analyze('ln(x)', new AnalysisOptions());
      expect(logarithm.domain === null ? true : logarithm.domain.contains(0)).assertFalse();
      const empty = provider.analyze('sqrt(-1 - x^2)', new AnalysisOptions());
      expect(empty.domain === null ? true : empty.domain.isEmpty()).assertTrue();
    });

    it('computes zeros at domain boundaries for roots and logarithms', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const root = provider.analyze('sqrt(x)', new AnalysisOptions());
      expect(root.xIntercepts.length).assertEqual(1);
      expect(Math.abs(root.xIntercepts[0]) <= 1e-9).assertTrue();
      const logarithm = provider.analyze('ln(x)', new AnalysisOptions());
      expect(logarithm.xIntercepts.length).assertEqual(1);
      expect(Math.abs(logarithm.xIntercepts[0] - 1) <= 1e-9).assertTrue();
      const absolute = provider.analyze('abs(x - 2)', new AnalysisOptions());
      expect(absolute.xIntercepts.length).assertEqual(1);
      expect(Math.abs(absolute.xIntercepts[0] - 2) <= 1e-9).assertTrue();
    });

    it('derives pole families for trig compositions', 0, () => {
      // 对齐原版：sin(tan(x)) 定义域排除 tan 的极点族
      expect(familyOf('sin(tan(x))')).assertEqual('x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ');
      expect(familyOf('cos(tan(x))')).assertEqual('x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ');
      expect(familyOf('abs(sec(x))')).assertEqual('x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ');
      expect(familyOf('exp(csc(x))')).assertEqual('x ≠ πn₁, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(2x))')).assertEqual('x ≠ π(2n₁ + 1)/4, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(3x))')).assertEqual('x ≠ π(2n₁ + 1)/6, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(x/2))')).assertEqual('x ≠ π(2n₁ + 1), ∀n₁ ∈ ℤ');
      expect(familyOf('sin(cot(x/2))')).assertEqual('x ≠ 2πn₁, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(x + π/2))')).assertEqual('x ≠ πn₁, ∀n₁ ∈ ℤ');
      // 原始弧度相位与无理斜率也进入通用精确路径
      expect(familyOf('sin(tan(x + 1))')).assertEqual('x ≠ π(2n₁ + 1)/2 − 1, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(sqrt(2)*x))'))
        .assertEqual('x ≠ π√2n₁/2 + π√2/4, ∀n₁ ∈ ℤ');
      expect(familyOf('sin(tan(e*x))')).assertEqual('x ≠ πn₁/e + π/(2e), ∀n₁ ∈ ℤ');
      // 极点族嵌套暂不支持
      expect(familyOf('sin(tan(tan(x)))')).assertEqual('');
    });

    it('declines composite domains outside the family pass', 0, () => {
      // 外层极点函数无法取原像
      expect(familyOf('tan(sin(x))')).assertEqual('');
      // 周期族与多项式约束混用
      expect(familyOf('sin(tan(x))/x')).assertEqual('');
      // 非仿射参数
      expect(familyOf('sin(tan(x^2))')).assertEqual('');
    });

    it('exposes the pole family through the numeric fallback enrichment', 0, () => {
      const provider = new SymbolicAnalysisProvider();
      const data = provider.analyze('sin(tan(x))', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.overrides === null ? '' : data.overrides.domain)
        .assertEqual('x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ');
      expect(data.domain === null).assertTrue();
    });
  });
}
