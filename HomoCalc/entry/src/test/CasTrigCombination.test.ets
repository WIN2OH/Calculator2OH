import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  PARITY_EVEN,
  PARITY_NEITHER,
  PARITY_ODD,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

/**
 * 同频正余弦叠加与乘积恒等式的回归测试。
 *
 * `sin(x)+cos(x)`、`2sin(x)+3cos(x)`、`sin(x)·cos(x)` 原先都落在数值兜底：
 * 值域带 1e-6 级误差、零点/极值是 ±100 内的 8 个采样点。现在应给出
 * 合振幅（√2、√13、5）与合相位（π/4、arctan(3/2)）的精确周期族。
 */

function overridesOf(data: GraphAnalysisData): AnalysisTextOverrides | null {
  return data.overrides;
}

function rangeText(data: GraphAnalysisData): string {
  const overrides = overridesOf(data);
  return overrides === null ? '' : overrides.range;
}

function zeroText(data: GraphAnalysisData, index: number): string {
  const overrides = overridesOf(data);
  if (overrides === null || overrides.xIntercepts === null) {
    return '';
  }
  return overrides.xIntercepts[index];
}

function extremeText(data: GraphAnalysisData, which: string, index: number): string {
  const overrides = overridesOf(data);
  if (overrides === null) {
    return '';
  }
  const texts: string[] | null = which === 'max' ? overrides.maxima : overrides.minima;
  return texts === null ? '' : texts[index];
}

function periodTextOf(data: GraphAnalysisData): string {
  const overrides = overridesOf(data);
  return overrides === null ? '' : overrides.periodicity;
}

function rowText(data: GraphAnalysisData, index: number): string {
  const overrides = overridesOf(data);
  if (overrides === null || overrides.monotoneRows === null) {
    return '';
  }
  return overrides.monotoneRows[index].interval;
}

function rowDirection(data: GraphAnalysisData, index: number): string {
  const overrides = overridesOf(data);
  if (overrides === null || overrides.monotoneRows === null) {
    return '';
  }
  return overrides.monotoneRows[index].direction;
}

function yInterceptText(data: GraphAnalysisData): string {
  const overrides = overridesOf(data);
  if (overrides === null || overrides.yIntercepts === null || overrides.yIntercepts.length === 0) {
    return '';
  }
  return overrides.yIntercepts[0];
}

export default function casTrigCombinationTest() {
  const provider = new SymbolicAnalysisProvider();
  const options = new AnalysisOptions();

  describe('CasTrigCombination', () => {
    it('combines sin(x) + cos(x) into a √2 sine with π/4 phase', 0, () => {
      const data = provider.analyze('sin(x)+cos(x)', options);
      expect(data.error).assertEqual('');
      expect(rangeText(data)).assertEqual('y ∈ [-√2, √2]');
      expect(data.range === null ? true : data.range.contains(1.4)).assertTrue();
      expect(data.range === null ? true : data.range.contains(1.5)).assertFalse();
      expect(zeroText(data, 0)).assertEqual('x = π(4n₁ − 1)/4, n₁ ∈ ℤ');
      expect(extremeText(data, 'max', 0)).assertEqual('(π(8n₁ + 1)/4, √2), n₁ ∈ ℤ');
      expect(extremeText(data, 'min', 0)).assertEqual('(π(8n₁ + 5)/4, −√2), n₁ ∈ ℤ');
      expect(periodTextOf(data)).assertEqual('2π');
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(yInterceptText(data)).assertEqual('y = 1');
      expect(rowDirection(data, 0)).assertEqual(MONOTONE_DECREASING);
      expect(rowDirection(data, 1)).assertEqual(MONOTONE_INCREASING);
      expect(rowText(data, 1)).assertEqual('(π(8n₁ + 5)/4, π(8n₁ + 9)/4), n₁ ∈ ℤ');
    });

    it('handles the sign variants of sin ± cos', 0, () => {
      const minusCosine = provider.analyze('sin(x)-cos(x)', options);
      expect(zeroText(minusCosine, 0)).assertEqual('x = π(4n₁ − 3)/4, n₁ ∈ ℤ');
      expect(minusCosine.yIntercept).assertEqual(-1);

      const minusSine = provider.analyze('-sin(x)+cos(x)', options);
      expect(rangeText(minusSine)).assertEqual('y ∈ [-√2, √2]');
      expect(extremeText(minusSine, 'max', 0)).assertEqual('(π(8n₁ − 1)/4, √2), n₁ ∈ ℤ');
      expect(minusSine.yIntercept).assertEqual(1);
    });

    it('writes an arctan phase family when the ratio is not a π fraction', 0, () => {
      const data = provider.analyze('2*sin(x)+3*cos(x)', options);
      expect(rangeText(data)).assertEqual('y ∈ [-√13, √13]');
      expect(zeroText(data, 0)).assertEqual('x = πn₁ − arctan(3/2), n₁ ∈ ℤ');
      expect(extremeText(data, 'max', 0)).assertEqual('(π(4n₁ + 1)/2 − arctan(3/2), √13), n₁ ∈ ℤ');
      expect(extremeText(data, 'min', 0)).assertEqual('(π(4n₁ + 3)/2 − arctan(3/2), −√13), n₁ ∈ ℤ');
      expect(rowText(data, 0))
        .assertEqual('(π(4n₁ + 1)/2 − arctan(3/2), π(4n₁ + 3)/2 − arctan(3/2)), n₁ ∈ ℤ');
      expect(periodTextOf(data)).assertEqual('2π');
      expect(data.parity).assertEqual(PARITY_NEITHER);
      expect(data.yIntercept).assertEqual(3);
    });

    it('keeps exact rational and radical amplitudes', 0, () => {
      // 3-4-5：合振幅恰为有理数 5
      const pythagorean = provider.analyze('3*sin(x)+4*cos(x)', options);
      expect(rangeText(pythagorean)).assertEqual('y ∈ [-5, 5]');
      expect(extremeText(pythagorean, 'max', 0)).assertEqual('(π(4n₁ + 1)/2 − arctan(4/3), 5), n₁ ∈ ℤ');
      expect(zeroText(pythagorean, 0)).assertEqual('x = πn₁ − arctan(4/3), n₁ ∈ ℤ');

      // √3·sin + cos = 2·sin(x + π/6)：合相位仍是有理 π 分数
      const radical = provider.analyze('sqrt(3)*sin(x)+cos(x)', options);
      expect(rangeText(radical)).assertEqual('y ∈ [-2, 2]');
      expect(zeroText(radical, 0)).assertEqual('x = π(6n₁ − 1)/6, n₁ ∈ ℤ');
      expect(extremeText(radical, 'max', 0)).assertEqual('(π(6n₁ + 1)/3, 2), n₁ ∈ ℤ');

      // √2·sin + √2·cos = 2·sin(x + π/4)
      const sameRadical = provider.analyze('sqrt(2)*sin(x)+sqrt(2)*cos(x)', options);
      expect(rangeText(sameRadical)).assertEqual('y ∈ [-2, 2]');
      expect(zeroText(sameRadical, 0)).assertEqual('x = π(4n₁ − 1)/4, n₁ ∈ ℤ');
    });

    it('scales the frequency and keeps the phase families reduced', 0, () => {
      const doubled = provider.analyze('sin(2*x)+cos(2*x)', options);
      expect(zeroText(doubled, 0)).assertEqual('x = π(4n₁ − 1)/8, n₁ ∈ ℤ');
      expect(extremeText(doubled, 'max', 0)).assertEqual('(π(8n₁ + 1)/8, √2), n₁ ∈ ℤ');
      expect(periodTextOf(doubled)).assertEqual('π');

      const arctanSlope = provider.analyze('sin(2*x)+2*cos(2*x)', options);
      expect(zeroText(arctanSlope, 0)).assertEqual('x = πn₁/2 − arctan(2)/2, n₁ ∈ ℤ');
      expect(extremeText(arctanSlope, 'max', 0)).assertEqual('(π(4n₁ + 1)/4 − arctan(2)/2, √5), n₁ ∈ ℤ');
      expect(periodTextOf(arctanSlope)).assertEqual('π');

      const triple = provider.analyze('sin(3*x)+cos(3*x)', options);
      expect(periodTextOf(triple)).assertEqual('2π/3');
      expect(zeroText(triple, 0)).assertEqual('x = π(4n₁ − 1)/12, n₁ ∈ ℤ');
    });

    it('folds sin(x)*cos(x) into a doubled-angle family', 0, () => {
      const data = provider.analyze('sin(x)*cos(x)', options);
      expect(data.error).assertEqual('');
      expect(rangeText(data)).assertEqual('y ∈ [-0.5, 0.5]');
      expect(zeroText(data, 0)).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(extremeText(data, 'max', 0)).assertEqual('(π(4n₁ + 1)/4, 0.5), n₁ ∈ ℤ');
      expect(extremeText(data, 'min', 0)).assertEqual('(π(4n₁ + 3)/4, −0.5), n₁ ∈ ℤ');
      expect(periodTextOf(data)).assertEqual('π');
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(data.yIntercept).assertEqual(0);

      const scaled = provider.analyze('2*sin(x)*cos(x)', options);
      expect(rangeText(scaled)).assertEqual('y ∈ [-1, 1]');
      expect(extremeText(scaled, 'max', 0)).assertEqual('(π(4n₁ + 1)/4, 1), n₁ ∈ ℤ');

      const negated = provider.analyze('-sin(x)*cos(x)', options);
      expect(rangeText(negated)).assertEqual('y ∈ [-0.5, 0.5]');
      expect(zeroText(negated, 0)).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(extremeText(negated, 'max', 0)).assertEqual('(π(4n₁ − 1)/4, 0.5), n₁ ∈ ℤ');
      expect(negated.parity).assertEqual(PARITY_ODD);

      // 根式系数：√2·sin·cos = (√2/2)·sin(2x)
      const radical = provider.analyze('sqrt(2)*sin(x)*cos(x)', options);
      expect(rangeText(radical)).assertEqual('y ∈ [-√2/2, √2/2]');
      expect(extremeText(radical, 'max', 0)).assertEqual('(π(4n₁ + 1)/4, √2/2), n₁ ∈ ℤ');
    });

    it('supports phased sums, vertical shifts and rational slopes', 0, () => {
      const phased = provider.analyze('sin(x+pi/4)+cos(x+pi/4)', options);
      expect(rangeText(phased)).assertEqual('y ∈ [-√2, √2]');
      expect(zeroText(phased, 0)).assertEqual('x = π(2n₁ − 1)/2, n₁ ∈ ℤ');
      expect(extremeText(phased, 'max', 0)).assertEqual('(2πn₁, √2), n₁ ∈ ℤ');
      expect(phased.parity).assertEqual(PARITY_EVEN);
      expect(yInterceptText(phased)).assertEqual('y = √2');

      const shifted = provider.analyze('sin(x)+cos(x)+1', options);
      expect(rangeText(shifted)).assertEqual('y ∈ [1 - √2, 1 + √2]');
      expect(extremeText(shifted, 'max', 0)).assertEqual('(π(8n₁ + 1)/4, 1 + √2), n₁ ∈ ℤ');
      expect(extremeText(shifted, 'min', 0)).assertEqual('(π(8n₁ + 5)/4, 1 − √2), n₁ ∈ ℤ');
      // |c| < A：零点不再是 π 分数，保留采样列表
      expect(shifted.overrides === null ? true : shifted.overrides.xIntercepts).assertEqual(null);
      expect(shifted.xIntercepts.length > 0).assertTrue();
      expect(shifted.yIntercept).assertEqual(2);
      expect(shifted.parity).assertEqual(PARITY_NEITHER);

      const above = provider.analyze('sin(x)+cos(x)+2', options);
      expect(rangeText(above)).assertEqual('y ∈ [2 - √2, 2 + √2]');
      expect(above.overrides === null || above.overrides.xIntercepts === null
        ? -1 : above.overrides.xIntercepts.length).assertEqual(0);

      const rationalSlope = provider.analyze('sin(x/2)+cos(x/2)', options);
      expect(rangeText(rationalSlope)).assertEqual('y ∈ [-√2, √2]');
      expect(zeroText(rationalSlope, 0)).assertEqual('x = π(4n₁ − 1)/2, n₁ ∈ ℤ');
      expect(periodTextOf(rationalSlope)).assertEqual('4π');

      const scaledArctan = provider.analyze('sin(x/2)+2*cos(x/2)', options);
      expect(zeroText(scaledArctan, 0)).assertEqual('x = 2πn₁ − 2arctan(2), n₁ ∈ ℤ');
      expect(extremeText(scaledArctan, 'max', 0))
        .assertEqual('(π(4n₁ + 1) − 2arctan(2), √5), n₁ ∈ ℤ');

      const productShift = provider.analyze('sin(x)*cos(x)+1', options);
      expect(rangeText(productShift)).assertEqual('y ∈ [0.5, 1.5]');
      expect(extremeText(productShift, 'max', 0)).assertEqual('(π(4n₁ + 1)/4, 1.5), n₁ ∈ ℤ');
      expect(productShift.overrides === null ? -1 : productShift.overrides.xIntercepts.length)
        .assertEqual(0);
      expect(yInterceptText(productShift)).assertEqual('y = 1');
    });

    it('leaves remaining variants on the sampled path', 0, () => {
      // 合矢量 P/Q 不是单一根式：sin(x+π/4)+cos(x) 的合振幅含嵌套根式
      const nested = provider.analyze('sin(x+pi/4)+cos(x)', options);
      expect(rangeText(nested)).assertEqual('');

      const irrationalRatio = provider.analyze('2/sqrt(3)*sin(x)+cos(x)', options);
      expect(rangeText(irrationalRatio)).assertEqual('');

      // π 吸收斜率 + 相位：族文本会落到带 1/π 的空间，仍走采样
      const piAbsorbed = provider.analyze('sin(pi*x+pi/6)+cos(pi*x+pi/6)', options);
      expect(rangeText(piAbsorbed)).assertEqual('');

      // 同频同名的乘积（sin²）现在由积化和差接管（见下一个用例）
    });

    it('normalizes same-slope trig products through sum-to-product identities', 0, () => {
      const square = provider.analyze('sin(x)*sin(x)', options);
      expect(rangeText(square)).assertEqual('y ∈ [0, 1]');
      expect(zeroText(square, 0)).assertEqual('(πn₁, 0), n₁ ∈ ℤ');
      expect(extremeText(square, 'max', 0)).assertEqual('(π(2n₁ − 1)/2, 1), n₁ ∈ ℤ');
      expect(extremeText(square, 'min', 0)).assertEqual('(πn₁, 0), n₁ ∈ ℤ');
      expect(periodTextOf(square)).assertEqual('π');
      expect(square.parity).assertEqual(PARITY_EVEN);
      expect(yInterceptText(square)).assertEqual('y = 0');

      const cosineSquare = provider.analyze('cos(x)*cos(x)', options);
      expect(rangeText(cosineSquare)).assertEqual('y ∈ [0, 1]');
      expect(extremeText(cosineSquare, 'max', 0)).assertEqual('(πn₁, 1), n₁ ∈ ℤ');
      expect(extremeText(cosineSquare, 'min', 0)).assertEqual('(π(2n₁ + 1)/2, 0), n₁ ∈ ℤ');
      expect(yInterceptText(cosineSquare)).assertEqual('y = 1');

      const scaled = provider.analyze('2*sin(x)*sin(x)+1', options);
      expect(rangeText(scaled)).assertEqual('y ∈ [1, 3]');
      expect(extremeText(scaled, 'max', 0)).assertEqual('(π(2n₁ − 1)/2, 3), n₁ ∈ ℤ');
      expect(extremeText(scaled, 'min', 0)).assertEqual('(πn₁, 1), n₁ ∈ ℤ');
      expect(scaled.overrides === null ? false : scaled.overrides.xIntercepts).assertEqual([]);

      const negated = provider.analyze('-sin(x)*sin(x)', options);
      expect(rangeText(negated)).assertEqual('y ∈ [-1, 0]');
      expect(extremeText(negated, 'min', 0)).assertEqual('(π(2n₁ + 1)/2, −1), n₁ ∈ ℤ');

      // 异相位但同斜率：sin u·sin v = [cos(u−v) − cos(u+v)]/2，常数项 1/4
      const phased = provider.analyze('sin(x)*sin(x+pi/3)', options);
      expect(rangeText(phased)).assertEqual('y ∈ [-0.25, 0.75]');
      expect(extremeText(phased, 'max', 0)).assertEqual('(π(3n₁ − 2)/3, 0.75), n₁ ∈ ℤ');
      expect(extremeText(phased, 'min', 0)).assertEqual('(π(6n₁ − 1)/6, −0.25), n₁ ∈ ℤ');
      expect(periodTextOf(phased)).assertEqual('π');
      expect(phased.parity).assertEqual(PARITY_NEITHER);
      expect(phased.overrides === null ? true : phased.overrides.xIntercepts === null).assertTrue();

      const phasedCosine = provider.analyze('cos(x)*cos(x+pi/3)', options);
      expect(yInterceptText(phasedCosine)).assertEqual('y = 0.5');
      expect(rangeText(phasedCosine)).assertEqual('y ∈ [-0.25, 0.75]');

      // 常数项无理的相位差（cos 1）与异频乘积仍回退采样
      const irrationalPhase = provider.analyze('sin(x)*sin(x+1)', options);
      expect(rangeText(irrationalPhase)).assertEqual('');
      const differentFrequencies = provider.analyze('sin(x)*sin(2x)', options);
      expect(rangeText(differentFrequencies)).assertEqual('');
    });
  });
}
