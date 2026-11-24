import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
  PARITY_EVEN,
  PARITY_ODD,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

/**
 * 三角函数幂次：sin^n / cos^n（n = 2..12）。
 * 族文本与一阶三角保持一致（n₁ ∈ ℤ），π 吸收斜率与 e/√n 斜率经同一条 familyIn 通道。
 */

function overrideDomain(data: ReturnType<SymbolicAnalysisProvider['analyze']>): string {
  return data.overrides === null ? '' : data.overrides.domain;
}

function overrideRange(data: ReturnType<SymbolicAnalysisProvider['analyze']>): string {
  return data.overrides === null ? '' : data.overrides.range;
}

function overridePeriod(data: ReturnType<SymbolicAnalysisProvider['analyze']>): string {
  return data.overrides === null ? '' : data.overrides.periodicity;
}

function firstRow(data: ReturnType<SymbolicAnalysisProvider['analyze']>, index: number): string {
  const rows = data.overrides === null ? null : data.overrides.monotoneRows;
  return rows === null || rows.length <= index ? '' : rows[index].interval;
}

function rowDirection(data: ReturnType<SymbolicAnalysisProvider['analyze']>, index: number): string {
  const rows = data.overrides === null ? null : data.overrides.monotoneRows;
  return rows === null || rows.length <= index ? '' : rows[index].direction;
}

export default function casTrigPowerTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasTrigPower', () => {
    it('analyzes (sin(x))^2 with even-power families', 0, () => {
      const data = provider.analyze('(sin(x))^2', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(overrideDomain(data)).assertEqual('x ∈ ℝ');
      expect(overrideRange(data)).assertEqual('y ∈ [0, 1]');
      expect(overridePeriod(data)).assertEqual('π');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(πn₁, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(2n₁ + 1)/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[0]).assertEqual('(π(2n₁ + 1)/4, 1/2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(0);
      expect(firstRow(data, 0)).assertEqual('(πn₁, π(2n₁ + 1)/2), n₁ ∈ ℤ');
      expect(rowDirection(data, 0)).assertEqual(MONOTONE_INCREASING);
      expect(firstRow(data, 1)).assertEqual('(π(2n₁ + 1)/2, π(n₁ + 1)), n₁ ∈ ℤ');
      expect(rowDirection(data, 1)).assertEqual(MONOTONE_DECREASING);
    });

    it('analyzes (cos(x))^2 with a shifted zero family', 0, () => {
      const data = provider.analyze('(cos(x))^2', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(overrideRange(data)).assertEqual('y ∈ [0, 1]');
      expect(overridePeriod(data)).assertEqual('π');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = π(2n₁ + 1)/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(πn₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1)/2, 0), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[0]).assertEqual('(π(2n₁ + 1)/4, 1/2), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(1);
      expect(rowDirection(data, 0)).assertEqual(MONOTONE_DECREASING);
      expect(rowDirection(data, 1)).assertEqual(MONOTONE_INCREASING);
    });

    it('analyzes sin(x)^3 with odd-power extrema', 0, () => {
      const data = provider.analyze('sin(x)^3', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_ODD);
      expect(overrideRange(data)).assertEqual('y ∈ [-1, 1]');
      expect(overridePeriod(data)).assertEqual('2π');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = πn₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(4n₁ + 1)/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(4n₁ + 3)/2, −1), n₁ ∈ ℤ');
      expect(overrides === null || overrides.inflections === null ? -1
        : overrides.inflections.length).assertEqual(0);
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(0);
    });

    it('analyzes cos(x)^3 with even parity', 0, () => {
      const data = provider.analyze('cos(x)^3', new AnalysisOptions());
      expect(data.parity).assertEqual(PARITY_EVEN);
      expect(overridePeriod(data)).assertEqual('2π');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(2πn₁, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.minima === null ? '' : overrides.minima[0])
        .assertEqual('(π(2n₁ + 1), −1), n₁ ∈ ℤ');
      expect(data.yIntercept === null ? -99 : data.yIntercept).assertEqual(1);
    });

    it('scales families for sin(2x)^2', 0, () => {
      const data = provider.analyze('sin(2*x)^2', new AnalysisOptions());
      expect(overridePeriod(data)).assertEqual('π/2');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = πn₁/2, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(π(2n₁ + 1)/4, 1), n₁ ∈ ℤ');
    });

    it('absorbs π slopes in sin(πx)^2', 0, () => {
      const data = provider.analyze('sin(πx)^2', new AnalysisOptions());
      expect(overridePeriod(data)).assertEqual('1');
      const overrides = data.overrides;
      expect(overrides === null ? '' : overrides.xIntercepts === null ? ''
        : overrides.xIntercepts[0]).assertEqual('x = n₁, n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.maxima === null ? '' : overrides.maxima[0])
        .assertEqual('(n₁ + 1/2, 1), n₁ ∈ ℤ');
      expect(overrides === null ? '' : overrides.inflections === null ? ''
        : overrides.inflections[0]).assertEqual('(n₁/2 + 1/4, 1/2), n₁ ∈ ℤ');
    });

    it('keeps even parity for a half-π phase', 0, () => {
      const squaredCos = provider.analyze('sin(x + π/2)^2', new AnalysisOptions());
      expect(squaredCos.parity).assertEqual(PARITY_EVEN);
      expect(squaredCos.yIntercept === null ? -99 : squaredCos.yIntercept).assertEqual(1);
      const cubedCos = provider.analyze('sin(x + π/2)^3', new AnalysisOptions());
      expect(cubedCos.parity).assertEqual(PARITY_EVEN);
    });

    it('leaves unsupported powers to the fallback path', 0, () => {
      // ^1 化简为裸 sin，走一阶三角规则
      const linear = provider.analyze('sin(x)^1', new AnalysisOptions());
      expect(linear.parity).assertEqual(PARITY_ODD);
      expect(overrideRange(linear)).assertEqual('y ∈ [-1, 1]');
      const fractional = provider.analyze('sin(x)^2.5', new AnalysisOptions());
      expect(fractional.overrides === null || fractional.overrides.domain.length === 0).assertTrue();
      const tooBig = provider.analyze('sin(x)^13', new AnalysisOptions());
      expect(tooBig.overrides === null || tooBig.overrides.domain.length === 0).assertTrue();
    });
  });
}
