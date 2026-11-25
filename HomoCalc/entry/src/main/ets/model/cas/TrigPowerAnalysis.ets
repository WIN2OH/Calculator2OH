/**
 * 三角函数幂次分析：sin^n(x) / cos^n(x)（n 为 2..12 的整数）。
 *
 * 结构：
 *   n 偶：非负，值域 [0, 1]，周期 π/k，极值为 0（极小）与 1（极大）；
 *   n 奇：值域 [-1, 1]，周期 2π/k，极值为 ±1。
 * 内层参数走 `parseGeneralLinear`，因此 `sin(2x)^2`、`sin(πx)^2`、`sin(e*x)^2`
 * 与相位平移都与一阶三角分析一致。族文本经 `familyIn` 映射回 x。
 *
 * 拐点：n = 2 时 θ = π/4 + πn/2（值 1/2）为完整精确族；
 * n ≥ 3 的真实拐点还包含 cos²θ = 1/n 的无理族，无法精确表达，
 * 因此不做声明（与 `exp(sin/cos)` 的处理保持一致）。
 */

import { ExprNode, BinaryNode, FunctionNode, NumberNode } from './Ast';
import { Rational } from './Rational';
import { IntervalSet } from './IntervalSet';
import {
  familyIn,
  formatTrigValue,
  GeneralLinear,
  parseGeneralLinear,
  periodTextFor,
} from './TrigAnalysis';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
  MONOTONE_STATUS_OK,
  PARITY_EVEN,
  PARITY_NEITHER,
  PARITY_ODD,
} from './Types';

const MIN_POWER: number = 2;
const MAX_POWER: number = 12;

/** 解析结果：底函数名、整数幂次与内层线性参数 */
class TrigPowerNode {
  readonly baseName: string;
  readonly power: number;
  readonly linear: GeneralLinear;

  constructor(baseName: string, power: number, linear: GeneralLinear) {
    this.baseName = baseName;
    this.power = power;
    this.linear = linear;
  }
}

function trigPowerOf(node: ExprNode): TrigPowerNode | null {
  if (!(node instanceof BinaryNode) || node.operator !== '^') {
    return null;
  }
  if (!(node.left instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.left.name;
  if (name !== 'sin' && name !== 'cos') {
    return null;
  }
  if (!(node.right instanceof NumberNode)) {
    return null;
  }
  const exponent: Rational = node.right.value;
  if (exponent.denominator !== 1n) {
    return null;
  }
  const power: number = Number(exponent.numerator);
  if (!Number.isInteger(power) || power < MIN_POWER || power > MAX_POWER) {
    return null;
  }
  const linear: GeneralLinear | null = parseGeneralLinear(node.left.argument);
  if (linear === null) {
    return null;
  }
  return new TrigPowerNode(name, power, linear);
}

/** x = 0 处的精确底值：相位为 π 整数倍或半整数倍时给出 0/±1，否则 null */
function exactPhaseValue(baseName: string, pi: Rational, rad: Rational): Rational | null {
  if (!rad.isZero()) {
    return null;
  }
  const half: Rational = new Rational(1n, 2n);
  if (pi.denominator === 1n) {
    if (baseName === 'sin') {
      return Rational.zero();
    }
    return new Rational(pi.numerator % 2n === 0n ? 1n : -1n);
  }
  const shifted: Rational = pi.subtract(half);
  if (shifted.denominator === 1n) {
    if (baseName === 'cos') {
      return Rational.zero();
    }
    return new Rational(shifted.numerator % 2n === 0n ? 1n : -1n);
  }
  return null;
}

/** 有理数小整数幂（输入仅为 0/±1，幂次 ≥ 2） */
function rationalPower(value: Rational, power: number): Rational {
  if (value.isZero()) {
    return Rational.zero();
  }
  if (power % 2 === 0) {
    return Rational.one();
  }
  return value;
}

function signedValueText(value: Rational): string {
  if (value.isZero()) {
    return '0';
  }
  return value.numerator < 0n ? '−1' : '1';
}

/** sin^n / cos^n（含广义内层参数）；不匹配返回 null */
export function analyzeTrigPower(node: ExprNode): GraphAnalysisData | null {
  const parsed: TrigPowerNode | null = trigPowerOf(node);
  if (parsed === null) {
    return null;
  }
  const linear: GeneralLinear = parsed.linear;
  const power: number = parsed.power;
  const isEven: boolean = power % 2 === 0;
  const isSin: boolean = parsed.baseName === 'sin';
  const m: Rational = Rational.one().divide(linear.k);
  const one: Rational = Rational.one();
  const two: Rational = new Rational(2n);
  const half: Rational = new Rational(1n, 2n);
  const threeHalf: Rational = new Rational(3n, 2n);

  const fam = (coeff: Rational, offset: Rational): string =>
    familyIn(linear.lambdaIsPi, linear.unitKind, linear.unitIndex, m, linear.pi, linear.rad,
      coeff, offset, linear.phaseUnitKind, linear.phaseUnitIndex, linear.phaseUnitCoeff);

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;
  data.domain = IntervalSet.all();
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];
  overrides.domain = 'x ∈ ℝ';
  overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = [];
  overrides.obliqueAsymptotes = [];
  data.range = isEven ? IntervalSet.closed(0, 1) : IntervalSet.closed(-1, 1);
  overrides.range = isEven ? 'y ∈ [0, 1]' : 'y ∈ [-1, 1]';
  overrides.periodicity = periodTextFor(linear.lambdaIsPi, linear.unitKind, linear.unitIndex,
    isEven ? m : two.multiply(m));

  // 奇偶性：相位为 π 整数倍时 sin^n/cos^n 保持原奇偶；相位为半整数倍时互换 sin↔cos
  const phaseUnitFree: boolean = linear.phaseUnitKind === 'none';
  const phasePiMultiple: boolean = phaseUnitFree && linear.rad.isZero()
    && linear.pi.denominator === 1n;
  const phaseHalfPiOdd: boolean = phaseUnitFree && linear.rad.isZero()
    && linear.pi.subtract(half).denominator === 1n;
  let parity: string = PARITY_NEITHER;
  if (isEven) {
    if (phasePiMultiple || phaseHalfPiOdd) {
      parity = PARITY_EVEN;
    }
  } else if (phasePiMultiple) {
    parity = isSin ? PARITY_ODD : PARITY_EVEN;
  } else if (phaseHalfPiOdd) {
    parity = isSin ? PARITY_EVEN : PARITY_ODD;
  }
  data.parity = parity;

  let zeroX: string;
  let maxX: string;
  let minX: string;
  let maxValue: string;
  let minValue: string;
  let monotoneRows: AnalysisGridRow[];
  if (isSin) {
    zeroX = fam(one, Rational.zero());
    if (isEven) {
      maxX = fam(one, half);
      maxValue = '1';
      minX = zeroX;
      minValue = '0';
      monotoneRows = [
        new AnalysisGridRow('(' + fam(one, Rational.zero()) + ', ' + fam(one, half) + '), n₁ ∈ ℤ',
          MONOTONE_INCREASING),
        new AnalysisGridRow('(' + fam(one, half) + ', ' + fam(one, one) + '), n₁ ∈ ℤ',
          MONOTONE_DECREASING),
      ];
    } else {
      maxX = fam(two, half);
      maxValue = '1';
      minX = fam(two, threeHalf);
      minValue = '−1';
      monotoneRows = [
        new AnalysisGridRow('(' + fam(two, half.negate()) + ', ' + fam(two, half) + '), n₁ ∈ ℤ',
          MONOTONE_INCREASING),
        new AnalysisGridRow('(' + fam(two, half) + ', ' + fam(two, threeHalf) + '), n₁ ∈ ℤ',
          MONOTONE_DECREASING),
      ];
    }
  } else {
    zeroX = fam(one, half);
    if (isEven) {
      maxX = fam(one, Rational.zero());
      maxValue = '1';
      minX = zeroX;
      minValue = '0';
      monotoneRows = [
        new AnalysisGridRow('(' + fam(one, Rational.zero()) + ', ' + fam(one, half) + '), n₁ ∈ ℤ',
          MONOTONE_DECREASING),
        new AnalysisGridRow('(' + fam(one, half) + ', ' + fam(one, one) + '), n₁ ∈ ℤ',
          MONOTONE_INCREASING),
      ];
    } else {
      maxX = fam(two, Rational.zero());
      maxValue = '1';
      minX = fam(two, one);
      minValue = '−1';
      monotoneRows = [
        new AnalysisGridRow('(' + fam(two, Rational.zero()) + ', ' + fam(two, one) + '), n₁ ∈ ℤ',
          MONOTONE_DECREASING),
        new AnalysisGridRow('(' + fam(two, one) + ', ' + fam(two, two) + '), n₁ ∈ ℤ',
          MONOTONE_INCREASING),
      ];
    }
  }

  overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
  overrides.maxima = ['(' + maxX + ', ' + maxValue + '), n₁ ∈ ℤ'];
  overrides.minima = ['(' + minX + ', ' + minValue + '), n₁ ∈ ℤ'];
  overrides.monotoneRows = monotoneRows;
  if (power === 2) {
    // sin²θ = cos²θ = 1/2 的 θ = π/4 + πn/2（经 familyIn 映射回 x）
    overrides.inflections = ['(' + fam(half, new Rational(1n, 4n)) + ', 1/2), n₁ ∈ ℤ'];
  } else {
    overrides.inflections = [];
  }

  const exactBase: Rational | null = linear.phaseUnitKind === 'none'
    ? exactPhaseValue(parsed.baseName, linear.pi, linear.rad)
    : null;
  if (exactBase !== null) {
    const value: Rational = rationalPower(exactBase, power);
    data.yIntercept = value.toNumber();
    overrides.yIntercepts = ['y = ' + signedValueText(value)];
  } else {
    const phase: number = Math.PI * linear.pi.toNumber() + linear.rad.toNumber()
      + (linear.phaseUnitKind === 'e' ? Math.E * linear.phaseUnitCoeff.toNumber()
        : linear.phaseUnitKind === 'sqrt'
          ? Math.sqrt(linear.phaseUnitIndex) * linear.phaseUnitCoeff.toNumber() : 0);
    const base: number = isSin ? Math.sin(phase) : Math.cos(phase);
    const value: number = Math.pow(base, power);
    data.yIntercept = Math.abs(value) < 1e-12 ? 0 : value;
    overrides.yIntercepts = ['y = ' + formatTrigValue(data.yIntercept)];
  }
  return data;
}
