/**
 * 任意精度十进制数，表示为 coefficient × 10^exponent。
 * BigInt 系数负责精确四则运算，超越函数仍由调用方转成 double 计算。
 */
export const DECIMAL_INTERNAL_DIGITS: number = 34;
const DIVISION_GUARD_DIGITS: number = 2;
const MAX_LITERAL_DIGITS: number = 10000;
const MAX_LITERAL_EXPONENT: number = 10000;

function absBigInt(value: bigint): bigint {
  return value < 0n ? -value : value;
}

function digitCount(value: bigint): number {
  return absBigInt(value).toString().length;
}

/** BigInt 幂运算的 ArkTS 兼容实现，使用平方乘法 */
function powerOfTen(exponent: number): bigint {
  if (exponent <= 0) return 1n;
  let result: bigint = 1n;
  let factor: bigint = 10n;
  let remaining: bigint = BigInt(exponent);
  while (remaining > 0n) {
    if ((remaining & 1n) === 1n) result *= factor;
    remaining >>= 1n;
    if (remaining > 0n) factor *= factor;
  }
  return result;
}

export class Decimal {
  private readonly coefficientValue: bigint;
  private readonly exponentValue: number;

  private constructor(coefficient: bigint, exponent: number) {
    let normalized: bigint = coefficient;
    let normalizedExponent: number = exponent;
    if (normalized === 0n) {
      normalizedExponent = 0;
    } else {
      while (normalized % 10n === 0n) {
        normalized /= 10n;
        normalizedExponent++;
      }
    }
    this.coefficientValue = normalized;
    this.exponentValue = normalizedExponent;
  }

  static zero(): Decimal {
    return new Decimal(0n, 0);
  }

  static one(): Decimal {
    return new Decimal(1n, 0);
  }

  /** 解析十进制字符串，支持符号、小数、科学计数法；非法返回 null */
  static fromString(text: string): Decimal | null {
    if (text.length === 0) return null;
    const pattern: RegExp = /^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$/;
    const match: RegExpMatchArray | null = text.match(pattern);
    if (match === null) return null;
    const intPart: string = match[2] === undefined ? '' : match[2];
    const fracPart: string = match[3] === undefined ? '' : match[3];
    if (intPart.length === 0 && fracPart.length === 0) return null;
    const joined: string = intPart + fracPart;
    if (joined.length > MAX_LITERAL_DIGITS) return null;
    const expText: string = match[4] === undefined ? '' : match[4];
    const explicitExponent: number = expText.length === 0 ? 0 : Number(expText);
    if (!isFinite(explicitExponent) || Math.abs(explicitExponent) > MAX_LITERAL_EXPONENT) return null;
    let coefficient: bigint = BigInt(joined);
    if (match[1] === '-') coefficient = -coefficient;
    return new Decimal(coefficient, explicitExponent - fracPart.length);
  }

  /** 由 number 的最短往返表示构造；NaN/Infinity 返回 null */
  static fromNumber(value: number): Decimal | null {
    if (!isFinite(value)) return null;
    return Decimal.fromString(value.toString());
  }

  isZero(): boolean {
    return this.coefficientValue === 0n;
  }

  isNegative(): boolean {
    return this.coefficientValue < 0n;
  }

  negated(): Decimal {
    return new Decimal(-this.coefficientValue, this.exponentValue);
  }

  /** 最高有效位的十进制阶（0.25 → -1，1234 → 3） */
  orderOfMagnitude(): number {
    if (this.isZero()) return 0;
    return digitCount(this.coefficientValue) + this.exponentValue - 1;
  }

  /** 与另一个数按数值比较：大于返回 1，小于 -1，相等 0 */
  compareTo(other: Decimal): number {
    if (this.coefficientValue === other.coefficientValue && this.exponentValue === other.exponentValue) return 0;
    if (this.coefficientValue < 0n && other.coefficientValue >= 0n) return -1;
    if (this.coefficientValue >= 0n && other.coefficientValue < 0n) return 1;
    const negative: boolean = this.coefficientValue < 0n;
    const leftOrder: number = this.orderOfMagnitude();
    const rightOrder: number = other.orderOfMagnitude();
    if (leftOrder !== rightOrder) {
      const magnitude: number = leftOrder > rightOrder ? 1 : -1;
      return negative ? -magnitude : magnitude;
    }
    const leftDigits: string = absBigInt(this.coefficientValue).toString();
    const rightDigits: string = absBigInt(other.coefficientValue).toString();
    const length: number = Math.max(leftDigits.length, rightDigits.length);
    for (let i = 0; i < length; i++) {
      const a: number = i < leftDigits.length ? Number(leftDigits.charAt(i)) : 0;
      const b: number = i < rightDigits.length ? Number(rightDigits.charAt(i)) : 0;
      if (a !== b) {
        const magnitude: number = a > b ? 1 : -1;
        return negative ? -magnitude : magnitude;
      }
    }
    return 0;
  }

  static add(left: Decimal, right: Decimal): Decimal {
    if (left.isZero()) return right;
    if (right.isZero()) return left;
    const exponent: number = Math.min(left.exponentValue, right.exponentValue);
    const leftScaled: bigint = left.coefficientValue * powerOfTen(left.exponentValue - exponent);
    const rightScaled: bigint = right.coefficientValue * powerOfTen(right.exponentValue - exponent);
    return Decimal.roundTo(new Decimal(leftScaled + rightScaled, exponent), DECIMAL_INTERNAL_DIGITS);
  }

  static subtract(left: Decimal, right: Decimal): Decimal {
    return Decimal.add(left, right.negated());
  }

  static multiply(left: Decimal, right: Decimal): Decimal {
    if (left.isZero() || right.isZero()) return Decimal.zero();
    const product: Decimal = new Decimal(
      left.coefficientValue * right.coefficientValue,
      left.exponentValue + right.exponentValue
    );
    return Decimal.roundTo(product, DECIMAL_INTERNAL_DIGITS);
  }

  /** 除法保留 34 位有效数字，额外计算 2 位保护位后四舍五入 */
  static divide(left: Decimal, right: Decimal): Decimal | null {
    if (right.isZero()) return null;
    if (left.isZero()) return Decimal.zero();
    const precision: number = DECIMAL_INTERNAL_DIGITS + DIVISION_GUARD_DIGITS;
    const scale: number = Math.max(0, precision + digitCount(right.coefficientValue) - digitCount(left.coefficientValue));
    const numerator: bigint = absBigInt(left.coefficientValue) * powerOfTen(scale);
    let quotient: bigint = numerator / absBigInt(right.coefficientValue);
    if ((left.coefficientValue < 0n) !== (right.coefficientValue < 0n)) quotient = -quotient;
    const raw: Decimal = new Decimal(quotient, left.exponentValue - right.exponentValue - scale);
    return Decimal.roundTo(raw, DECIMAL_INTERNAL_DIGITS);
  }

  /** 按给定有效数字四舍五入（半进位） */
  static roundTo(value: Decimal, significantDigits: number): Decimal {
    if (value.isZero() || significantDigits <= 0) return value;
    const length: number = digitCount(value.coefficientValue);
    if (length <= significantDigits) return value;
    const cut: number = length - significantDigits;
    const divisor: bigint = powerOfTen(cut);
    const magnitude: bigint = absBigInt(value.coefficientValue);
    let rounded: bigint = magnitude / divisor;
    const remainder: bigint = magnitude % divisor;
    if (remainder * 2n >= divisor) rounded++;
    if (value.coefficientValue < 0n) rounded = -rounded;
    return new Decimal(rounded, value.exponentValue + cut);
  }

  /** 转回 number，仅供超越函数等必须以 double 计算的场景 */
  toNumber(): number {
    if (this.isZero()) return 0;
    return Number(this.coefficientValue) * Math.pow(10, this.exponentValue);
  }

  toInternalString(): string {
    if (this.isZero()) return '0';
    const order: number = this.orderOfMagnitude();
    if (order >= -40 && order <= 40) return this.toPlainString();
    return this.toExponentialString();
  }

  toPlainString(): string {
    if (this.isZero()) return '0';
    const negative: boolean = this.coefficientValue < 0n;
    const digits: string = absBigInt(this.coefficientValue).toString();
    const point: number = digits.length + this.exponentValue;
    let body: string;
    if (point <= 0) {
      body = '0.';
      for (let i = 0; i < -point; i++) body += '0';
      body += digits;
    } else if (point >= digits.length) {
      body = digits;
      for (let i = digits.length; i < point; i++) body += '0';
    } else {
      body = digits.substring(0, point) + '.' + digits.substring(point);
    }
    return negative ? '-' + body : body;
  }

  toExponentialString(): string {
    if (this.isZero()) return '0';
    const negative: boolean = this.coefficientValue < 0n;
    const digits: string = absBigInt(this.coefficientValue).toString();
    const order: number = this.orderOfMagnitude();
    const mantissa: string = digits.length > 1 ? digits.charAt(0) + '.' + digits.substring(1) : digits;
    const sign: string = order >= 0 ? '+' : '-';
    const exponent: number = Math.abs(order);
    return (negative ? '-' : '') + mantissa + 'e' + sign + String(exponent);
  }

  /** 显示用表示：按有效数字舍入，可读量级 [-6, 15) 用定点 */
  toDisplayString(significantDigits: number): string {
    const rounded: Decimal = Decimal.roundTo(this, significantDigits);
    if (rounded.isZero()) return '0';
    const order: number = rounded.orderOfMagnitude();
    if (order >= -6 && order < 15) return rounded.toPlainString();
    return rounded.toExponentialString();
  }
}

export function decimalApply(operator: string, left: Decimal, right: Decimal): Decimal | null {
  if (operator === '+') return Decimal.add(left, right);
  if (operator === '−') return Decimal.subtract(left, right);
  if (operator === '×') return Decimal.multiply(left, right);
  if (operator === '÷') return Decimal.divide(left, right);
  return null;
}
