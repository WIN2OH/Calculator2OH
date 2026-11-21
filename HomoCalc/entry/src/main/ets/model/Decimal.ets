/**
 * 任意精度十进制数（方案 B：计算器四则运算的精确内核）。
 *
 * 表示：value = sign × digits × 10^exponent
 *   - digits：十进制数字数组，高位在前，无前导零、无尾随零；空数组表示 0
 *   - exponent：十进制指数，可为负
 *
 * 只使用 number 承载 0..9 的数字与指数，不依赖 BigInt，符合 ArkTS 约束。
 * 内部保留 34 位有效数字（对齐 Windows 计算器的 32 位并留冗余），
 * 加减乘除均为精确十进制运算，仅在超出位数时做四舍五入。
 */

/** 内部保留的有效数字上限 */
export const DECIMAL_INTERNAL_DIGITS: number = 34;

/** 把数字数组右端补 count 个 0（即乘以 10^count） */
function padLowOrder(digits: number[], count: number): number[] {
  if (count <= 0) return digits.slice();
  const result: number[] = digits.slice();
  for (let i = 0; i < count; i++) result.push(0);
  return result;
}

/** 去掉高位前导零 */
function trimHighZeros(digits: number[]): number[] {
  let start: number = 0;
  while (start < digits.length && digits[start] === 0) start++;
  return start === 0 ? digits.slice() : digits.slice(start);
}

/** 整数加法：输入高位在前，允许不等长 */
function addDigitArrays(left: number[], right: number[]): number[] {
  const length: number = Math.max(left.length, right.length);
  const result: number[] = [];
  for (let i = 0; i < length; i++) result.push(0);
  let carry: number = 0;
  for (let i = 0; i < length; i++) {
    const a: number = i < left.length ? left[left.length - 1 - i] : 0;
    const b: number = i < right.length ? right[right.length - 1 - i] : 0;
    const sum: number = a + b + carry;
    result[length - 1 - i] = sum % 10;
    carry = Math.floor(sum / 10);
  }
  if (carry > 0) result.unshift(carry);
  return result;
}

/** 整数比较：输入须已去前导零 */
function compareDigitArrays(left: number[], right: number[]): number {
  if (left.length !== right.length) return left.length > right.length ? 1 : -1;
  for (let i = 0; i < left.length; i++) {
    if (left[i] !== right[i]) return left[i] > right[i] ? 1 : -1;
  }
  return 0;
}

/** 整数减法：要求 left >= right，输入已去前导零 */
function subtractDigitArrays(left: number[], right: number[]): number[] {
  const length: number = Math.max(left.length, right.length);
  const result: number[] = [];
  for (let i = 0; i < length; i++) result.push(0);
  let borrow: number = 0;
  for (let i = 0; i < length; i++) {
    const a: number = i < left.length ? left[left.length - 1 - i] : 0;
    const b: number = i < right.length ? right[right.length - 1 - i] : 0;
    let diff: number = a - b - borrow;
    if (diff < 0) {
      diff += 10;
      borrow = 1;
    } else {
      borrow = 0;
    }
    result[length - 1 - i] = diff;
  }
  return trimHighZeros(result);
}

/** 整数除法：返回商与余数，均高位在前 */
function divideDigitArrays(dividend: number[], divisor: number[]): DigitDivision {
  let remainder: number[] = [];
  const quotient: number[] = [];
  for (let i = 0; i < dividend.length; i++) {
    if (remainder.length > 0) remainder.push(dividend[i]);
    else remainder = dividend[i] === 0 ? [] : [dividend[i]];
    let digit: number = 0;
    while (remainder.length > 0 && compareDigitArrays(remainder, divisor) >= 0) {
      remainder = subtractDigitArrays(remainder, divisor);
      digit++;
    }
    quotient.push(digit);
  }
  return new DigitDivision(trimHighZeros(quotient), remainder);
}

/** 整数除法的商与余数载体（ArkTS 不允许对象字面量作为返回类型） */
class DigitDivision {
  quotient: number[];
  remainder: number[];

  constructor(quotient: number[], remainder: number[]) {
    this.quotient = quotient;
    this.remainder = remainder;
  }
}

export class Decimal {
  private readonly negativeValue: boolean;
  private readonly digitsValue: number[];
  private readonly exponentValue: number;

  private constructor(negative: boolean, digits: number[], exponent: number) {
    let start: number = 0;
    while (start < digits.length && digits[start] === 0) start++;
    let end: number = digits.length;
    while (end > start && digits[end - 1] === 0) end--;
    const kept: number[] = digits.slice(start, end);
    this.digitsValue = kept;
    // 去掉的低位 0 需要折算进指数，保证数值不变
    this.exponentValue = exponent + (digits.length - end);
    this.negativeValue = kept.length === 0 ? false : negative;
  }

  static zero(): Decimal {
    return new Decimal(false, [], 0);
  }

  static one(): Decimal {
    return new Decimal(false, [1], 0);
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
    const expText: string = match[4] === undefined ? '' : match[4];
    const expValue: number = expText.length === 0 ? 0 : Number(expText);
    if (!isFinite(expValue)) return null;
    const joined: string = intPart + fracPart;
    const digits: number[] = [];
    for (let i = 0; i < joined.length; i++) digits.push(joined.charCodeAt(i) - 48);
    return new Decimal(match[1] === '-', digits, expValue - fracPart.length);
  }

  /** 由 number 的最短往返表示构造；NaN/Infinity 返回 null */
  static fromNumber(value: number): Decimal | null {
    if (!isFinite(value)) return null;
    return Decimal.fromString(value.toString());
  }

  isZero(): boolean {
    return this.digitsValue.length === 0;
  }

  isNegative(): boolean {
    return this.negativeValue;
  }

  negated(): Decimal {
    return new Decimal(!this.negativeValue, this.digitsValue, this.exponentValue);
  }

  /** 最高有效位的十进制阶（0.25 → -1，1234 → 3） */
  orderOfMagnitude(): number {
    if (this.isZero()) return 0;
    return this.exponentValue + this.digitsValue.length - 1;
  }

  /** 与另一个数按数值比较：大于返回 1，小于 -1，相等 0 */
  compareTo(other: Decimal): number {
    const leftZero: boolean = this.isZero();
    const rightZero: boolean = other.isZero();
    if (leftZero && rightZero) return 0;
    if (this.negativeValue !== other.negativeValue) return this.negativeValue ? -1 : 1;
    const magnitude: number = Decimal.compareMagnitude(this, other);
    return this.negativeValue ? -magnitude : magnitude;
  }

  private static compareMagnitude(left: Decimal, right: Decimal): number {
    if (left.isZero() && right.isZero()) return 0;
    if (left.isZero()) return -1;
    if (right.isZero()) return 1;
    const leftOrder: number = left.orderOfMagnitude();
    const rightOrder: number = right.orderOfMagnitude();
    if (leftOrder !== rightOrder) return leftOrder > rightOrder ? 1 : -1;
    const length: number = Math.max(left.digitsValue.length, right.digitsValue.length);
    for (let i = 0; i < length; i++) {
      const a: number = i < left.digitsValue.length ? left.digitsValue[i] : 0;
      const b: number = i < right.digitsValue.length ? right.digitsValue[i] : 0;
      if (a !== b) return a > b ? 1 : -1;
    }
    return 0;
  }

  static add(left: Decimal, right: Decimal): Decimal {
    if (left.isZero()) return right;
    if (right.isZero()) return left;
    if (left.negativeValue === right.negativeValue) {
      return Decimal.addMagnitudes(left, right, left.negativeValue);
    }
    const magnitude: number = Decimal.compareMagnitude(left, right);
    if (magnitude === 0) return Decimal.zero();
    return magnitude > 0
      ? Decimal.subtractMagnitudes(left, right, left.negativeValue)
      : Decimal.subtractMagnitudes(right, left, right.negativeValue);
  }

  static subtract(left: Decimal, right: Decimal): Decimal {
    return Decimal.add(left, right.negated());
  }

  private static addMagnitudes(left: Decimal, right: Decimal, negative: boolean): Decimal {
    const exponent: number = Math.min(left.exponentValue, right.exponentValue);
    const a: number[] = padLowOrder(left.digitsValue, left.exponentValue - exponent);
    const b: number[] = padLowOrder(right.digitsValue, right.exponentValue - exponent);
    return new Decimal(negative, addDigitArrays(a, b), exponent);
  }

  private static subtractMagnitudes(larger: Decimal, smaller: Decimal, negative: boolean): Decimal {
    const exponent: number = Math.min(larger.exponentValue, smaller.exponentValue);
    const a: number[] = padLowOrder(larger.digitsValue, larger.exponentValue - exponent);
    const b: number[] = padLowOrder(smaller.digitsValue, smaller.exponentValue - exponent);
    return new Decimal(negative, subtractDigitArrays(a, b), exponent);
  }

  static multiply(left: Decimal, right: Decimal): Decimal {
    if (left.isZero() || right.isZero()) return Decimal.zero();
    const leftDigits: number[] = left.digitsValue;
    const rightDigits: number[] = right.digitsValue;
    const raw: number[] = [];
    for (let i = 0; i < leftDigits.length + rightDigits.length; i++) raw.push(0);
    for (let i = leftDigits.length - 1; i >= 0; i--) {
      for (let j = rightDigits.length - 1; j >= 0; j--) {
        raw[i + j + 1] += leftDigits[i] * rightDigits[j];
      }
    }
    for (let i = raw.length - 1; i > 0; i--) {
      const carry: number = Math.floor(raw[i] / 10);
      raw[i] = raw[i] - carry * 10;
      raw[i - 1] += carry;
    }
    // 最高位可能因进位超过 9，逐位拆开
    while (raw[0] > 9) {
      const head: number = Math.floor(raw[0] / 10);
      raw[0] = raw[0] - head * 10;
      raw.unshift(head);
    }
    const product: Decimal = new Decimal(
      left.negativeValue !== right.negativeValue,
      raw,
      left.exponentValue + right.exponentValue
    );
    return Decimal.roundTo(product, DECIMAL_INTERNAL_DIGITS);
  }

  /** 精确到内部位数的除法；除数为 0 时返回 null，由调用方决定错误表现 */
  static divide(left: Decimal, right: Decimal): Decimal | null {
    if (right.isZero()) return null;
    if (left.isZero()) return Decimal.zero();
    const want: number = DECIMAL_INTERNAL_DIGITS + 2;
    const lengthGap: number = right.digitsValue.length - left.digitsValue.length;
    const scale: number = want + 2 + (lengthGap > 0 ? lengthGap : 0);
    const numerator: number[] = padLowOrder(left.digitsValue, scale);
    const division: DigitDivision = divideDigitArrays(numerator, right.digitsValue);
    // 分子被放大了 10^scale，指数需相应回退
    const exponent: number = left.exponentValue - scale - right.exponentValue;
    const raw: Decimal = new Decimal(left.negativeValue !== right.negativeValue, division.quotient, exponent);
    return Decimal.roundTo(raw, DECIMAL_INTERNAL_DIGITS);
  }

  /** 按给定有效数字四舍五入（半进位） */
  static roundTo(value: Decimal, significantDigits: number): Decimal {
    if (value.digitsValue.length <= significantDigits) return value;
    const cut: number = value.digitsValue.length - significantDigits;
    let kept: number[] = value.digitsValue.slice(0, significantDigits);
    let exponent: number = value.exponentValue + cut;
    if (value.digitsValue[significantDigits] >= 5) {
      let index: number = kept.length - 1;
      while (index >= 0) {
        if (kept[index] === 9) {
          kept[index] = 0;
          index--;
        } else {
          kept[index] = kept[index] + 1;
          break;
        }
      }
      if (index < 0) kept.unshift(1);
    }
    if (kept.length > significantDigits) {
      kept = kept.slice(0, significantDigits);
      exponent = exponent + 1;
    }
    return new Decimal(value.negativeValue, kept, exponent);
  }

  /** 转回 number，用于超越函数等必须以 double 计算的场景 */
  toNumber(): number {
    if (this.isZero()) return 0;
    const sign: string = this.negativeValue ? '-' : '';
    return Number(sign + this.digitsText() + 'e' + String(this.exponentValue));
  }

  private digitsText(): string {
    let text: string = '';
    for (let i = 0; i < this.digitsValue.length; i++) text += String(this.digitsValue[i]);
    return text;
  }

  /** 完整精度的内部表示，供运算间传递，可被 fromString 原样解析 */
  toInternalString(): string {
    if (this.isZero()) return '0';
    const order: number = this.orderOfMagnitude();
    if (order >= -40 && order <= 40) return this.toPlainString();
    return this.toExponentialString();
  }

  /** 定点表示 */
  toPlainString(): string {
    if (this.isZero()) return '0';
    const order: number = this.orderOfMagnitude();
    let text: string = '';
    if (order >= 0) {
      for (let i = 0; i <= order; i++) {
        text += String(i < this.digitsValue.length ? this.digitsValue[i] : 0);
      }
      if (this.digitsValue.length > order + 1) {
        text += '.';
        for (let i = order + 1; i < this.digitsValue.length; i++) text += String(this.digitsValue[i]);
      }
    } else {
      text = '0.';
      for (let i = 0; i < -order - 1; i++) text += '0';
      for (let i = 0; i < this.digitsValue.length; i++) text += String(this.digitsValue[i]);
    }
    return (this.negativeValue ? '-' : '') + text;
  }

  /** 科学计数法表示（尾数不含多余 0） */
  toExponentialString(): string {
    if (this.isZero()) return '0';
    const order: number = this.orderOfMagnitude();
    let mantissa: string = String(this.digitsValue[0]);
    if (this.digitsValue.length > 1) {
      mantissa += '.';
      for (let i = 1; i < this.digitsValue.length; i++) mantissa += String(this.digitsValue[i]);
    }
    const sign: string = order >= 0 ? '+' : '-';
    const magnitude: number = order >= 0 ? order : -order;
    return (this.negativeValue ? '-' : '') + mantissa + 'e' + sign + String(magnitude);
  }

  /**
   * 显示用表示：先按 significantDigits 位四舍五入，
   * 可读量级 [-6, 15) 用定点，其余用科学计数法。
   */
  toDisplayString(significantDigits: number): string {
    const rounded: Decimal = Decimal.roundTo(this, significantDigits);
    if (rounded.isZero()) return '0';
    const order: number = rounded.orderOfMagnitude();
    if (order >= -6 && order < 15) return rounded.toPlainString();
    return rounded.toExponentialString();
  }
}

/** 供引擎使用的四则运算包装：除零返回 null */
export function decimalApply(operator: string, left: Decimal, right: Decimal): Decimal | null {
  if (operator === '+') return Decimal.add(left, right);
  if (operator === '−') return Decimal.subtract(left, right);
  if (operator === '×') return Decimal.multiply(left, right);
  if (operator === '÷') return Decimal.divide(left, right);
  return null;
}
