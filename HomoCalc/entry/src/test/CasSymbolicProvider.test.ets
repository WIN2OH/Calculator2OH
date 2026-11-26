import { describe, it, expect } from '@ohos/hypium';
import { AnalysisOptions, ANALYSIS_ERROR_TOO_COMPLEX, PARITY_EVEN, PARITY_ODD, PARITY_NEITHER } from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

export default function casSymbolicProviderTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasSymbolicProvider', () => {
    it('analyzes x^2 - 2 symbolically', 0, () => {
      const data = provider.analyze('x^2 - 2', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(closeTo(data.xIntercepts[0], -Math.sqrt(2), 1e-9)).assertTrue();
      expect(closeTo(data.xIntercepts[1], Math.sqrt(2), 1e-9)).assertTrue();
      expect(data.overrides === null ? null : data.overrides.xIntercepts)
        .assertEqual(['x = −√2', 'x = √2']);
      expect(closeTo(data.yIntercept === null ? 0 : data.yIntercept, -2, 1e-12)).assertTrue();
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(data.verticalAsymptotes.length).assertEqual(0);
    });

    it('writes quadratic-formula zero texts in simplified radical form', 0, () => {
      // 判别式非完全平方：p ± q√r，按 x 升序
      const phi = provider.analyze('x^2 + x - 1', new AnalysisOptions());
      expect(phi.overrides === null ? null : phi.overrides.xIntercepts)
        .assertEqual(['x = (−1 − √5)/2', 'x = (−1 + √5)/2']);

      const scaled = provider.analyze('2*x^2 - 2*x - 1', new AnalysisOptions());
      expect(scaled.overrides === null ? null : scaled.overrides.xIntercepts)
        .assertEqual(['x = (1 − √3)/2', 'x = (1 + √3)/2']);

      // 判别式为完全平方：根为有理数，写最简分数/整数
      const rationalRoots = provider.analyze('x^2 - 4', new AnalysisOptions());
      expect(rationalRoots.overrides === null ? null : rationalRoots.overrides.xIntercepts)
        .assertEqual(['x = −2', 'x = 2']);

      // 重根只写一次
      const repeated = provider.analyze('x^2 + 2*x + 1', new AnalysisOptions());
      expect(repeated.overrides === null ? null : repeated.overrides.xIntercepts)
        .assertEqual(['x = −1']);

      // 分式函数、根式与对数内部的二次零点同样精确
      const quotient = provider.analyze('(x^2 - 2)/(x - 3)', new AnalysisOptions());
      expect(quotient.overrides === null ? null : quotient.overrides.xIntercepts)
        .assertEqual(['x = −√2', 'x = √2']);

      const radical = provider.analyze('sqrt(x^2 - 2)', new AnalysisOptions());
      expect(radical.overrides === null ? null : radical.overrides.xIntercepts)
        .assertEqual(['x = −√2', 'x = √2']);

      const logarithm = provider.analyze('ln(x^2 - 2)', new AnalysisOptions());
      expect(logarithm.overrides === null ? null : logarithm.overrides.xIntercepts)
        .assertEqual(['x = −√3', 'x = √3']);
    });

    it('writes exact cubic zero texts', 0, () => {
      // 三个实根且无有理根：三角解法（与 Windows 原版同源）
      const trigonometric = provider.analyze('x^3 - 2*x^2 - 3*x + 2', new AnalysisOptions());
      expect(trigonometric.overrides === null ? null : trigonometric.overrides.xIntercepts)
        .assertEqual([
          'x = (2 − √13 cos(arccos(8√13/169)/3) − √39 sin(arccos(8√13/169)/3))/3',
          'x = (2 − √13 cos(arccos(8√13/169)/3) + √39 sin(arccos(8√13/169)/3))/3',
          'x = (2 + 2√13 cos(arccos(8√13/169)/3))/3',
        ]);

      // 有理根 + 二次因式：直接化简
      const reducible = provider.analyze('x^3 - 3*x + 2', new AnalysisOptions());
      expect(reducible.overrides === null ? null : reducible.overrides.xIntercepts)
        .assertEqual(['x = −2', 'x = 1']);
      const monomial = provider.analyze('x^3 - x', new AnalysisOptions());
      expect(monomial.overrides === null ? null : monomial.overrides.xIntercepts)
        .assertEqual(['x = −1', 'x = 0', 'x = 1']);

      // 只有一个实根且无有理根：当前回退数值
      const cardanoOnly = provider.analyze('x^3 + x + 1', new AnalysisOptions());
      expect(cardanoOnly.overrides === null ? true : cardanoOnly.overrides.xIntercepts === null)
        .assertTrue();
    });

    it('writes exact extrema, inflections and y-intercept fractions', 0, () => {
      const cubic = provider.analyze('x^3 - 2*x^2 - 3*x + 2', new AnalysisOptions());
      expect(cubic.overrides === null ? null : cubic.overrides.minima)
        .assertEqual(['((2 + √13)/3, (−16 − 26√13)/27)']);
      expect(cubic.overrides === null ? null : cubic.overrides.maxima)
        .assertEqual(['((2 − √13)/3, (−16 + 26√13)/27)']);
      expect(cubic.overrides === null ? null : cubic.overrides.inflections)
        .assertEqual(['(2/3, −16/27)']);

      // 四阶（三次导数含有理根 + 二次因式）：分数与 √57 根式
      const quartic = provider.analyze('x^4 + x^3 - 2*x^2 - 3*x + 2', new AnalysisOptions());
      expect(quartic.overrides === null ? null : quartic.overrides.minima)
        .assertEqual(['(−1, 3)', '(1, −1)']);
      expect(quartic.overrides === null ? null : quartic.overrides.maxima)
        .assertEqual(['(−3/4, 773/256)']);
      expect(quartic.overrides === null ? null : quartic.overrides.inflections)
        .assertEqual([
          '((−3 − √57)/12, (527 + 45√57)/288)',
          '((−3 + √57)/12, (527 − 45√57)/288)',
        ]);

      // 有理函数极值的根式坐标与截距分数
      const quotient = provider.analyze('(x^2 + 1)/(x - 1)', new AnalysisOptions());
      expect(quotient.overrides === null ? null : quotient.overrides.minima)
        .assertEqual(['(1 + √2, 2 + 2√2)']);
      expect(quotient.overrides === null ? null : quotient.overrides.maxima)
        .assertEqual(['(1 − √2, 2 − 2√2)']);

      const fraction = provider.analyze('(x^2 - 1)/(x - 2)', new AnalysisOptions());
      expect(fraction.overrides === null ? null : fraction.overrides.yIntercepts)
        .assertEqual(['y = 1/2']);
    });

    it('analyzes 1/x with an exact domain and asymptote', 0, () => {
      const data = provider.analyze('1/x', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.domain === null ? true : data.domain.contains(0)).assertFalse();
      expect(data.domain === null ? false : data.domain.contains(1)).assertTrue();
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.yIntercept === null).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(1);
      expect(closeTo(data.verticalAsymptotes[0], 0, 1e-12)).assertTrue();
      expect(data.parity).assertEqual(PARITY_ODD);
    });

    it('analyzes odd polynomials', 0, () => {
      const data = provider.analyze('x^3', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.xIntercepts.length).assertEqual(1);
      expect(closeTo(data.xIntercepts[0], 0, 1e-12)).assertTrue();
      expect(closeTo(data.yIntercept === null ? 1 : data.yIntercept, 0, 1e-12)).assertTrue();
    });

    it('analyzes rational functions with a pole', 0, () => {
      const data = provider.analyze('(x^2 - 1)/(x - 2)', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.domain === null ? true : data.domain.contains(2)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(2);
      expect(closeTo(data.xIntercepts[0], -1, 1e-9)).assertTrue();
      expect(closeTo(data.xIntercepts[1], 1, 1e-9)).assertTrue();
      expect(closeTo(data.yIntercept === null ? 0 : data.yIntercept, 0.5, 1e-12)).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(1);
      expect(closeTo(data.verticalAsymptotes[0], 2, 1e-9)).assertTrue();
      expect(data.parity).assertEqual(PARITY_NEITHER);
    });

    it('keeps removable singularities out of the domain', 0, () => {
      const data = provider.analyze('(x^2 - 1)/(x - 1)', new AnalysisOptions());
      expect(data.domain === null ? true : data.domain.contains(1)).assertFalse();
      expect(data.xIntercepts.length).assertEqual(1);
      expect(closeTo(data.xIntercepts[0], -1, 1e-9)).assertTrue();
      expect(closeTo(data.yIntercept === null ? 0 : data.yIntercept, 1, 1e-12)).assertTrue();
      expect(data.verticalAsymptotes.length).assertEqual(0);
      expect(data.parity).assertEqual(PARITY_NEITHER);
    });

    it('reports no zeros for x^2 + 1', 0, () => {
      const data = provider.analyze('x^2 + 1', new AnalysisOptions());
      expect(data.xIntercepts.length).assertEqual(0);
      expect(data.domain === null ? false : data.domain.isAll()).assertTrue();
      expect(data.parity).assertEqual(PARITY_EVEN);
    });

    it('computes horizontal and oblique asymptotes for rational functions', 0, () => {
      const hole = provider.analyze('x/x', new AnalysisOptions());
      expect(hole.horizontalAsymptotes === null ? -1 : hole.horizontalAsymptotes.length).assertEqual(1);
      expect(closeTo(hole.horizontalAsymptotes === null ? 0 : hole.horizontalAsymptotes[0], 1, 1e-12))
        .assertTrue();
      const reciprocal = provider.analyze('1/x', new AnalysisOptions());
      expect(reciprocal.horizontalAsymptotes === null ? -1 : reciprocal.horizontalAsymptotes.length)
        .assertEqual(1);
      expect(closeTo(reciprocal.horizontalAsymptotes === null ? 1 : reciprocal.horizontalAsymptotes[0],
        0, 1e-12)).assertTrue();
      const oblique = provider.analyze('(x^2 - 1)/(x - 2)', new AnalysisOptions());
      expect(oblique.obliqueAsymptotes === null ? -1 : oblique.obliqueAsymptotes.length).assertEqual(1);
      if (oblique.obliqueAsymptotes !== null) {
        expect(closeTo(oblique.obliqueAsymptotes[0].slope, 1, 1e-12)).assertTrue();
        expect(closeTo(oblique.obliqueAsymptotes[0].intercept, 2, 1e-12)).assertTrue();
      }
    });

    it('analyzes sin(x) symbolically with a period', 0, () => {
      const data = provider.analyze('sin(x)', new AnalysisOptions());
      expect(data.error).assertEqual('');
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('2π');
      const intercepts = data.overrides === null ? null : data.overrides.xIntercepts;
      expect(intercepts === null ? '' : intercepts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
    });

    it('honors the AST node budget', 0, () => {
      const options = new AnalysisOptions();
      options.maxNodes = 5;
      const data = provider.analyze('x + x + x + x + x', options);
      expect(data.error).assertEqual(ANALYSIS_ERROR_TOO_COMPLEX);
    });

    it('derives parity for general expressions', 0, () => {
      const product = provider.analyze('sin(x) * x', new AnalysisOptions());
      expect(product.parity).assertEqual(PARITY_EVEN);

      const sum = provider.analyze('sin(x) + x', new AnalysisOptions());
      expect(sum.parity).assertEqual(PARITY_ODD);

      const mixed = provider.analyze('sin(x) + x^2', new AnalysisOptions());
      expect(mixed.parity).assertEqual(PARITY_NEITHER);

      const quotient = provider.analyze('cos(x) / x', new AnalysisOptions());
      expect(quotient.parity).assertEqual(PARITY_ODD);
    });
    it('writes exact radical endpoints for rational-function ranges', 0, () => {
      // (x²+1)/(x−1) 的临界点为 1±√2，极值 2±2√2 —— 值域端点应用根式排版
      const data = provider.analyze('(x^2+1)/(x-1)', new AnalysisOptions());
      expect(data.overrides === null ? '' : data.overrides.range)
        .assertEqual('y ∈ (−∞, 2 - 2√2] ∪ [2 + 2√2, ∞)');
      expect(data.range === null ? false : data.range.contains(5)).assertTrue();
      expect(data.range === null ? true : data.range.contains(0)).assertFalse();

      // 临界值为有理数（判别式为完全平方）时不强行加根式文本
      const rational = provider.analyze('x/(x^2+1)', new AnalysisOptions());
      expect(rational.overrides === null ? '' : rational.overrides.range).assertEqual('');
    });
  });
}
