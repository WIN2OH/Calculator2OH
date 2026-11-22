import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { analyzeDomain } from '../main/ets/model/cas/DomainAnalysis';
import { IntervalSet } from '../main/ets/model/cas/IntervalSet';
import { AnalysisOptions } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function domainOf(expression: string): IntervalSet | null {
  const node: ExprNode | null = new CasParser().parse(expression);
  if (node === null) throw new Error('parse failed: ' + expression);
  return analyzeDomain(node);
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
  });
}
