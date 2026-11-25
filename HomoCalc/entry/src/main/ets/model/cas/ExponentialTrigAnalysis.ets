/**
 * 指数×三角乘积族分析：A·e^(k·x+c)·sin(m·x+φ) / A·e^(k·x+c)·cos(m·x+φ)。
 *
 * 曾经的缺口：`e^x·sin(x)` 这类乘积没有任何规则命中，落到数值采样后
 * 值域只有下界、零点/极值/单调区间全是采样点（还会混入竖直渐近线伪影），
 * 而原版 Windows 计算器能给出精确的周期族：
 *   零点 x = πn₁；极大值 (2πn₁ + 3π/4, √2·e^(2πn₁ + 3π/4)/2)；
 *   极小值 (2πn₁ + 7π/4, −√2·e^(2πn₁ + 7π/4)/2)。
 *
 * 数学依据（f = A·e^(kx+c)·g(θ)，θ = mx + φ，g ∈ {sin, cos}）：
 *   - 定义域 ℝ；因为 e^(kx) 在某一侧无界、sin/cos 在相邻周期内取到 ±1，
 *     两侧符号都无界或趋于 0，值域也是 ℝ（原版给出"无法计算"，这里更强）；
 *   - 零点来自 g 的零点：sin → θ = πn，cos → θ = π/2 + πn；
 *   - 驻点解 k·g(θ) + m·g′(θ) = 0：
 *       sin → tanθ = −m/k（取 (sin, cos) ∝ (m, −k)/√(k²+m²)）；
 *       cos → tanθ = k/m（取 (sin, cos) ∝ (k, m)/√(k²+m²)）；
 *     该点处 f″ = −A·m·√(k²+m²)·e^(kx+c)，所以 A·m > 0 时是极大值；
 *     极值的 y 幅值 = |A|·m/√(k²+m²) · e^(kx+c)；
 *   - 拐点解 (k²−m²)·g ± 2km·g′ = 0；k² = m² 时退化为 sin x 的 θ = π/2 + πn /
 *     cos x 的 θ = πn，否则 tanθ = ∓2km/(k²−m²)；
 *   - k ≠ 0 时水平渐近线 y = 0（指数因子在有界侧趋于 0），奇偶性既非奇也非偶。
 *
 * 本族只接管能精确表达的形态：指数部分必须是 e 的仿射指数（可带常数因子、
 * 取负、除以常数，`1/e^u` 等价于 e^(−u)），三角部分必须是 sin/cos 的
 * k·x + φ 且斜率为正整数量级、相位为 π 的精确分数（可叠加有理弧度常数）。
 * 驻点/拐点相位 θ 还必须落在 π 的有理倍数上，否则族文本会引入 arctan 系数，
 * 此时返回 null 交给数值兜底（如 `e^x·sin(2x)`）。
 */

import { ExprNode, BinaryNode, UnaryNode, FunctionNode, NumberNode, ConstantNode } from './Ast';
import { Rational } from './Rational';
import { AffineParameter, parseAffine } from './AffineParameter';
import { IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MONOTONE_DECREASING,
  MONOTONE_INCREASING,
  MONOTONE_STATUS_OK,
  PARITY_NEITHER,
} from './Types';
import {
  GeneralLinear,
  formatTrigValue,
  parseGeneralLinear,
  piTimesText,
  plainRationalText,
} from './TrigAnalysis';

/** 指数斜率与三角斜率的整数上界 */
const MAX_PRODUCT_SLOPE: number = 12;
/** 相位 π 分数允许的最大分母 */
const MAX_PHASE_DENOMINATOR: number = 12;
/** 弧度相位常数允许的最大绝对值 */
const MAX_PHASE_RAD: number = 1000;
/** 指数常数项允许的最大绝对值 */
const MAX_EXPONENT_OFFSET: number = 1000;
/** 相位分母识别容差（θ/π 与 p/q 的比较） */
const PHASE_TOLERANCE: number = 1e-9;

/** 乘积扫描结果：A·e^(k·x+c)·g(m·x+φ) 的各个系数 */
class ProductScan {
  /** 外层常数因子 A（可含符号） */
  amplitude: Rational = Rational.one();
  /** 指数斜率 k（整数，可负） */
  slope: Rational = Rational.zero();
  /** 指数常数项 c */
  offset: Rational = Rational.zero();
  hasExponential: boolean = false;
  /** 三角函数名：sin / cos */
  trigName: string = '';
  /** 三角斜率 m（正整数） */
  argumentSlope: Rational = Rational.zero();
  /** 相位 π 分数（φ 的 π 部分，单位 π） */
  phasePi: Rational = Rational.zero();
  /** 相位弧度常数（φ 的无 π 部分） */
  phaseRad: Rational = Rational.zero();
  hasTrig: boolean = false;
}

/** 平方因子分解：N = square² · residual，residual 无平方因子 */
class SquareSplit {
  readonly square: number;
  readonly residual: number;

  constructor(square: number, residual: number) {
    this.square = square;
    this.residual = residual;
  }
}

function absoluteBigInt(value: bigint): bigint {
  return value < 0n ? -value : value;
}

/** 非零整数斜率且绝对值不超过 limit */
function isIntegerSlope(value: Rational, limit: number): boolean {
  if (value.denominator !== 1n || value.isZero()) {
    return false;
  }
  return absoluteBigInt(value.numerator) <= BigInt(limit);
}

/** 有理数分母与绝对值双重上限 */
function withinLimits(value: Rational, denominatorLimit: number, valueLimit: number): boolean {
  if (value.denominator > BigInt(denominatorLimit)) {
    return false;
  }
  return Math.abs(value.toNumber()) <= valueLimit;
}

/** 表达式的 θ/π 落在分母不超过 12 的有理数上时返回该分数 */
function piFractionOfAngle(angle: number): Rational | null {
  if (!isFinite(angle)) {
    return null;
  }
  const ratio: number = angle / Math.PI;
  for (let denominator = 1; denominator <= MAX_PHASE_DENOMINATOR; denominator++) {
    const scaled: number = ratio * denominator;
    const numerator: number = Math.round(scaled);
    if (Math.abs(scaled - numerator) <= PHASE_TOLERANCE) {
      return new Rational(BigInt(numerator), BigInt(denominator));
    }
  }
  return null;
}

/** N 的平方因子分解，N 为小整数 */
function squareSplitOf(value: number): SquareSplit {
  let square: number = 1;
  let residual: number = value;
  for (let factor = 2; factor * factor <= residual; factor++) {
    while (residual % (factor * factor) === 0) {
      residual /= factor * factor;
      square *= factor;
    }
  }
  return new SquareSplit(square, residual);
}

/** coeff·πn₁ 文本（含符号）：πn₁、2πn₁、3πn₁/2 */
function piTermText(coefficient: Rational): string {
  const negative: boolean = coefficient.isNegative();
  const magnitude: Rational = coefficient.abs();
  const numerator: number = Number(magnitude.numerator);
  const denominator: number = Number(magnitude.denominator);
  const head: string = numerator === 1 ? '' : numerator.toString();
  const core: string = denominator === 1
    ? head + 'πn₁'
    : head + 'πn₁/' + denominator.toString();
  return (negative ? '−' : '') + core;
}

/** 带符号的偏移项文本：π 项走 piTimesText，弧度常数走 plainRationalText */
function offsetTermText(value: Rational, isPi: boolean): string {
  const magnitude: Rational = value.abs();
  const body: string = isPi ? piTimesText(magnitude) : plainRationalText(magnitude);
  return (value.isNegative() ? '−' : '') + body;
}

/**
 * 周期族文本 coeffN·πn₁ + π·offsetPi + offsetRad，采用原版拆项写法：
 * `2πn₁ + 3π/4`、`πn₁/2 − 1`（与 sin(x) 的既有面板风格一致）。
 */
function piLinearText(coeffN: Rational, offsetPi: Rational, offsetRad: Rational): string {
  const pieces: string[] = [];
  if (!coeffN.isZero()) {
    pieces.push(piTermText(coeffN));
  }
  if (!offsetPi.isZero()) {
    pieces.push(offsetTermText(offsetPi, true));
  }
  if (!offsetRad.isZero()) {
    pieces.push(offsetTermText(offsetRad, false));
  }
  if (pieces.length === 0) {
    return '0';
  }
  let text: string = pieces[0];
  for (let i = 1; i < pieces.length; i++) {
    const piece: string = pieces[i];
    text += piece.startsWith('−') ? ' − ' + piece.substring(1) : ' + ' + piece;
  }
  return text;
}

/** coeff·√radical·e^(exponent) 文本：√2e^(2πn₁ + 3π/4)/2、−4e^(…)/5、e^(…) */
function radicalExpText(coefficient: Rational, radical: number, exponentText: string): string {
  const negative: boolean = coefficient.isNegative();
  const magnitude: Rational = coefficient.abs();
  const numerator: number = Number(magnitude.numerator);
  const denominator: number = Number(magnitude.denominator);
  const head: string = radical === 1
    ? (numerator === 1 ? '' : numerator.toString())
    : (numerator === 1 ? '' : numerator.toString()) + '√' + radical.toString();
  const tail: string = denominator === 1 ? '' : '/' + denominator.toString();
  return (negative ? '−' : '') + head + 'e^(' + exponentText + ')' + tail;
}

/** 把 e^(仿射) 或 exp(仿射) 并入扫描结果；invert 表示处于分母（等价于指数取负） */
function scanExponential(argument: ExprNode, invert: boolean, scan: ProductScan): boolean {
  if (scan.hasExponential) {
    return false;
  }
  const affine: AffineParameter | null = parseAffine(argument);
  if (affine === null) {
    return false;
  }
  const slope: Rational = invert ? affine.slope.negate() : affine.slope;
  const offset: Rational = invert ? affine.offset.negate() : affine.offset;
  if (!isIntegerSlope(slope, MAX_PRODUCT_SLOPE)) {
    return false;
  }
  if (!withinLimits(offset, 1000, MAX_EXPONENT_OFFSET)) {
    return false;
  }
  scan.slope = slope;
  scan.offset = offset;
  scan.hasExponential = true;
  return true;
}

/** sin/cos(m·x + φ)：只接受正整斜率与 π 分数相位 */
function scanTrig(node: FunctionNode, scan: ProductScan): boolean {
  if (scan.hasTrig) {
    return false;
  }
  const linear: GeneralLinear | null = parseGeneralLinear(node.argument);
  if (linear === null) {
    return false;
  }
  if (linear.lambdaIsPi || linear.unitKind !== 'none' || linear.phaseUnitKind !== 'none') {
    return false;
  }
  if (!isIntegerSlope(linear.k, MAX_PRODUCT_SLOPE) || linear.k.isNegative()) {
    return false;
  }
  if (!withinLimits(linear.pi, MAX_PHASE_DENOMINATOR, MAX_PHASE_DENOMINATOR)) {
    return false;
  }
  if (!withinLimits(linear.rad, 1000, MAX_PHASE_RAD)) {
    return false;
  }
  scan.trigName = node.name;
  scan.argumentSlope = linear.k;
  scan.phasePi = linear.pi;
  scan.phaseRad = linear.rad;
  scan.hasTrig = true;
  return true;
}

/**
 * 乘法因子扫描：把 A·exp(kx+c)·sin(mx+φ)、除法与取负展开到 ProductScan。
 * 任何其它因子（x、多项式、ln、|…|、第二个指数/三角）都让整族放弃。
 * 取负统一折算进外层常数（`-e^x·sin(x)` 的两种绑定方式都会命中一次）。
 */
function collectFactors(node: ExprNode, invert: boolean, scan: ProductScan): boolean {
  if (node instanceof UnaryNode) {
    if (node.operator !== '-' && node.operator !== '+') {
      return false;
    }
    if (node.operator === '-') {
      scan.amplitude = scan.amplitude.negate();
    }
    return collectFactors(node.operand, invert, scan);
  }
  if (node instanceof NumberNode) {
    if (node.value.isZero()) {
      return false;
    }
    scan.amplitude = invert ? scan.amplitude.divide(node.value) : scan.amplitude.multiply(node.value);
    return true;
  }
  if (node instanceof BinaryNode) {
    if (node.operator === '*') {
      return collectFactors(node.left, invert, scan) && collectFactors(node.right, invert, scan);
    }
    if (node.operator === '/') {
      return collectFactors(node.left, invert, scan)
        && collectFactors(node.right, !invert, scan);
    }
    if (node.operator === '^' && node.left instanceof ConstantNode && node.left.name === 'e') {
      return scanExponential(node.right, invert, scan);
    }
    return false;
  }
  if (node instanceof FunctionNode) {
    if (node.name === 'exp') {
      return scanExponential(node.argument, invert, scan);
    }
    if (invert) {
      // 除以三角因子会得到 sec/csc，不属于本族
      return false;
    }
    if (node.name === 'sin' || node.name === 'cos') {
      return scanTrig(node, scan);
    }
    return false;
  }
  return false;
}

/** 驻点相位 θa（取 g(θ) 与 A·m 同号的一侧）对应的数值角 */
function criticalAngle(scan: ProductScan, slope: number, argumentSlope: number): number {
  if (scan.trigName === 'sin') {
    return Math.atan2(argumentSlope, -slope);
  }
  return Math.atan2(slope, argumentSlope);
}

/** 拐点相位与 g(θ) 在该点的精确值 */
class InflectionPhase {
  readonly angle: number;
  readonly value: Rational;

  constructor(angle: number, value: Rational) {
    this.angle = angle;
    this.value = value;
  }
}

function inflectionPhaseOf(scan: ProductScan, slope: number, argumentSlope: number): InflectionPhase {
  const slopeSquared: number = slope * slope;
  const argumentSquared: number = argumentSlope * argumentSlope;
  const total: number = slopeSquared + argumentSquared;
  if (slopeSquared === argumentSquared) {
    // f″ 只剩单项：sin 的拐点在 cos θ = 0，cos 的拐点在 sin θ = 0
    return scan.trigName === 'sin'
      ? new InflectionPhase(Math.PI / 2, Rational.one())
      : new InflectionPhase(0, Rational.one());
  }
  if (scan.trigName === 'sin') {
    // (k²−m²)·sinθ + 2km·cosθ = 0 → (sinθ, cosθ) ∝ (−2km, k²−m²)/N
    return new InflectionPhase(
      Math.atan2(-2 * slope * argumentSlope, slopeSquared - argumentSquared),
      new Rational(BigInt(-2 * slope * argumentSlope), BigInt(total)));
  }
  // (k²−m²)·cosθ − 2km·sinθ = 0 → (sinθ, cosθ) ∝ (k²−m², 2km)/N
  return new InflectionPhase(
    Math.atan2(slopeSquared - argumentSquared, 2 * slope * argumentSlope),
    new Rational(BigInt(2 * slope * argumentSlope), BigInt(total)));
}

/** A·e^(k·x+c)·sin/cos(m·x+φ) 的精确分析；不匹配或相位无法精确表达时返回 null */
export function analyzeExponentialTrig(node: ExprNode): GraphAnalysisData | null {
  const scan: ProductScan = new ProductScan();
  if (!collectFactors(node, false, scan)) {
    return null;
  }
  if (!scan.hasExponential || !scan.hasTrig) {
    return null;
  }

  const slope: number = scan.slope.toNumber();
  const argumentSlope: number = scan.argumentSlope.toNumber();
  const acuteAngle: number = criticalAngle(scan, slope, argumentSlope);
  const acuteFraction: Rational | null = piFractionOfAngle(acuteAngle);
  if (acuteFraction === null) {
    return null;
  }
  // A·m > 0（m > 0）时该驻点满足 f″ < 0，是极大值；否则极小值
  const positiveAmplitude: boolean = !scan.amplitude.isNegative();
  const maximumFraction: Rational = positiveAmplitude
    ? acuteFraction : acuteFraction.add(Rational.one());
  const minimumFraction: Rational = positiveAmplitude
    ? acuteFraction.add(Rational.one()) : acuteFraction;

  const inflection: InflectionPhase = inflectionPhaseOf(scan, slope, argumentSlope);
  const inflectionFraction: Rational | null = piFractionOfAngle(inflection.angle);
  if (inflectionFraction === null) {
    return null;
  }

  const inverseSlope: Rational = Rational.one().divide(scan.argumentSlope);
  const twoInverseSlope: Rational = new Rational(2n).divide(scan.argumentSlope);
  const slopeRatio: Rational = scan.slope.divide(scan.argumentSlope);
  const radTerm: Rational = scan.phaseRad.negate().divide(scan.argumentSlope);
  const exponentRad: Rational = scan.offset.subtract(slopeRatio.multiply(scan.phaseRad));
  const exponentCoefficient: Rational = twoInverseSlope.multiply(scan.slope);

  const maximumX: string = piLinearText(twoInverseSlope,
    maximumFraction.subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);
  const minimumX: string = piLinearText(twoInverseSlope,
    minimumFraction.subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);
  const nextMaximumX: string = piLinearText(twoInverseSlope,
    maximumFraction.add(new Rational(2n)).subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);
  const nextMinimumX: string = piLinearText(twoInverseSlope,
    minimumFraction.add(new Rational(2n)).subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);

  const maximumExponent: string = piLinearText(exponentCoefficient,
    slopeRatio.multiply(maximumFraction.subtract(scan.phasePi)), exponentRad);
  const minimumExponent: string = piLinearText(exponentCoefficient,
    slopeRatio.multiply(minimumFraction.subtract(scan.phasePi)), exponentRad);

  // 极值幅值 |A|·m/√(k²+m²) = q·√residual（平方因子提到有理系数里）
  const total: number = slope * slope + argumentSlope * argumentSlope;
  const split: SquareSplit = squareSplitOf(total);
  const magnitude: Rational = scan.amplitude.abs().multiply(scan.argumentSlope)
    .divide(new Rational(BigInt(split.square * split.residual)));
  const maximumValue: string = radicalExpText(magnitude, split.residual, maximumExponent);
  const minimumValue: string = radicalExpText(magnitude.negate(), split.residual, minimumExponent);

  const zeroFraction: Rational = scan.trigName === 'sin' ? Rational.zero() : new Rational(1n, 2n);
  const zeroX: string = piLinearText(inverseSlope,
    zeroFraction.subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);

  const inflectionX: string = piLinearText(twoInverseSlope,
    inflectionFraction.subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);
  const nextInflectionX: string = piLinearText(twoInverseSlope,
    inflectionFraction.add(Rational.one()).subtract(scan.phasePi).divide(scan.argumentSlope), radTerm);
  const inflectionExponent: string = piLinearText(exponentCoefficient,
    slopeRatio.multiply(inflectionFraction.subtract(scan.phasePi)), exponentRad);
  const nextInflectionExponent: string = piLinearText(exponentCoefficient,
    slopeRatio.multiply(inflectionFraction.add(Rational.one()).subtract(scan.phasePi)), exponentRad);
  const inflectionCoefficient: Rational = scan.amplitude.multiply(inflection.value);

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  // 指数因子在一侧趋于 0、另一侧无界且 sin/cos 在相邻周期内取到 ±1 → 值域为 ℝ
  data.domain = IntervalSet.all();
  data.range = IntervalSet.all();
  data.horizontalAsymptotes = [0];
  data.obliqueAsymptotes = [];
  data.verticalAsymptotes = [];
  data.parity = PARITY_NEITHER;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  const phaseValue: number = Math.PI * scan.phasePi.toNumber() + scan.phaseRad.toNumber();
  const trigValue: number = scan.trigName === 'sin' ? Math.sin(phaseValue) : Math.cos(phaseValue);
  const yValue: number = scan.amplitude.toNumber() * Math.exp(scan.offset.toNumber()) * trigValue;
  data.yIntercept = Math.abs(yValue) < 1e-12 ? 0 : yValue;

  overrides.domain = 'x ∈ ℝ';
  overrides.range = 'y ∈ ℝ';
  overrides.xIntercepts = ['x = ' + zeroX + ', n₁ ∈ ℤ'];
  overrides.yIntercepts = ['y = ' + formatTrigValue(yValue)];
  overrides.maxima = ['(' + maximumX + ', ' + maximumValue + '), n₁ ∈ ℤ'];
  overrides.minima = ['(' + minimumX + ', ' + minimumValue + '), n₁ ∈ ℤ'];
  overrides.inflections = [
    '(' + inflectionX + ', ' + radicalExpText(inflectionCoefficient, 1, inflectionExponent) + '), n₁ ∈ ℤ',
    '(' + nextInflectionX + ', ' + radicalExpText(inflectionCoefficient.negate(), 1, nextInflectionExponent)
      + '), n₁ ∈ ℤ',
  ];
  overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = ['y = 0'];
  overrides.obliqueAsymptotes = [];

  const rows: AnalysisGridRow[] = [];
  if (positiveAmplitude) {
    rows.push(new AnalysisGridRow('(' + maximumX + ', ' + minimumX + '), n₁ ∈ ℤ',
      MONOTONE_DECREASING));
    rows.push(new AnalysisGridRow('(' + minimumX + ', ' + nextMaximumX + '), n₁ ∈ ℤ',
      MONOTONE_INCREASING));
  } else {
    rows.push(new AnalysisGridRow('(' + minimumX + ', ' + maximumX + '), n₁ ∈ ℤ',
      MONOTONE_INCREASING));
    rows.push(new AnalysisGridRow('(' + maximumX + ', ' + nextMinimumX + '), n₁ ∈ ℤ',
      MONOTONE_DECREASING));
  }
  overrides.monotoneRows = rows;
  return data;
}
