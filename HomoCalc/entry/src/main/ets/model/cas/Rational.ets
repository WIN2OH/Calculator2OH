/**
 * 精确有理数（CAS 数值基础）。
 *
 * 表示为既约分数 numerator / denominator：
 *   - denominator 恒为正；
 *   - 零统一为 0 / 1；
 *   - 所有运算结果自动约分。
 *
 * 使用 BigInt 承载分子/分母（项目已在 ProgrammerEngine / Decimal 中验证 ArkTS 支持）。
 * 对应计划 docs/cas-port-plan.md M0-1。
 */

/** 非负最大公约数 */
function bigGcd(left: bigint, right: bigint): bigint {
  let a: bigint = left < 0n ? -left : left;
  let b: bigint = right < 0n ? -right : right;
  while (b !== 0n) {
    const remainder: bigint = a % b;
    a = b;
    b = remainder;
  }
  return a;
}

/** 非负整数幂（平方乘法，避免依赖 BigInt 的 ** 运算符） */
function bigPow(base: bigint, exponent: number): bigint {
  let result: bigint = 1n;
  let factor: bigint = base;
  let remaining: number = exponent;
  while (remaining > 0) {
    if (remaining % 2 === 1) {
      result *= factor;
    }
    remaining = Math.floor(remaining / 2);
    if (remaining > 0) {
      factor *= factor;
    }
  }
  return result;
}

/** 十进制字符串转 BigInt，兼容显式正号 */
function parseBigInt(text: string): bigint {
  const normalized: string = text.startsWith('+') ? text.substring(1) : text;
  return BigInt(normalized);
}

/** 字符串形式的最大指数/位数保护，避免恶意长输入拖垮计算 */
const MAX_PARSE_DIGITS: number = 10000;
const MAX_PARSE_EXPONENT: number = 10000;

export class Rational {
  readonly numerator: bigint;
  readonly denominator: bigint;

  constructor(numerator: bigint, denominator: bigint = 1n) {
    if (denominator === 0n) {
      throw new Error('Rational: denominator must not be zero');
    }
    let num: bigint = numerator;
    let den: bigint = denominator;
    if (den < 0n) {
      num = -num;
      den = -den;
    }
    if (num === 0n) {
      this.numerator = 0n;
      this.denominator = 1n;
      return;
    }
    const divisor: bigint = bigGcd(num, den);
    this.numerator = num / divisor;
    this.denominator = den / divisor;
  }

  static zero(): Rational {
    return new Rational(0n);
  }

  static one(): Rational {
    return new Rational(1n);
  }

  /**
   * 解析十进制字面量：整数、小数、科学计数法、分数（a/b）。
   * 非法输入返回 null。
   */
  static fromString(text: string): Rational | null {
    const trimmed: string = text.trim();
    if (trimmed.length === 0) {
      return null;
    }
    const fraction: RegExpMatchArray | null = trimmed.match(/^([+-]?\d+)\s*\/\s*([+-]?\d+)$/);
    if (fraction !== null) {
      const numeratorText: string = fraction[1];
      const denominatorText: string = fraction[2];
      if (numeratorText.length > MAX_PARSE_DIGITS || denominatorText.length > MAX_PARSE_DIGITS) {
        return null;
      }
      const denominator: bigint = parseBigInt(denominatorText);
      if (denominator === 0n) {
        return null;
      }
      return new Rational(parseBigInt(numeratorText), denominator);
    }
    const decimal: RegExpMatchArray | null =
      trimmed.match(/^([+-]?)(\d+)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$/);
    if (decimal === null) {
      return null;
    }
    const sign: bigint = decimal[1] === '-' ? -1n : 1n;
    const integerPart: string = decimal[2];
    const fractionPart: string = decimal[3] === undefined ? '' : decimal[3];
    const exponentText: string = decimal[4] === undefined ? '0' : decimal[4];
    const exponentValue: number = parseInt(exponentText, 10);
    if (!isFinite(exponentValue) || Math.abs(exponentValue) > MAX_PARSE_EXPONENT) {
      return null;
    }
    const digits: string = integerPart + fractionPart;
    if (digits.length > MAX_PARSE_DIGITS) {
      return null;
    }
    const scale: number = exponentValue - fractionPart.length;
    const magnitude: bigint = parseBigInt(digits);
    if (scale >= 0) {
      return new Rational(sign * magnitude * bigPow(10n, scale));
    }
    return new Rational(sign * magnitude, bigPow(10n, -scale));
  }

  add(other: Rational): Rational {
    return new Rational(
      this.numerator * other.denominator + other.numerator * this.denominator,
      this.denominator * other.denominator
    );
  }

  subtract(other: Rational): Rational {
    return new Rational(
      this.numerator * other.denominator - other.numerator * this.denominator,
      this.denominator * other.denominator
    );
  }

  multiply(other: Rational): Rational {
    return new Rational(this.numerator * other.numerator, this.denominator * other.denominator);
  }

  divide(other: Rational): Rational {
    if (other.numerator === 0n) {
      throw new Error('Rational: division by zero');
    }
    return new Rational(this.numerator * other.denominator, this.denominator * other.numerator);
  }

  negate(): Rational {
    return new Rational(-this.numerator, this.denominator);
  }

  abs(): Rational {
    return new Rational(this.numerator < 0n ? -this.numerator : this.numerator, this.denominator);
  }

  reciprocal(): Rational {
    if (this.numerator === 0n) {
      throw new Error('Rational: reciprocal of zero');
    }
    return new Rational(this.denominator, this.numerator);
  }

  /** 整数次幂；负指数取倒数 */
  pow(exponent: number): Rational {
    if (!Number.isInteger(exponent)) {
      throw new Error('Rational: exponent must be an integer');
    }
    if (exponent === 0) {
      return Rational.one();
    }
    const base: Rational = exponent < 0 ? this.reciprocal() : this;
    const magnitude: number = Math.abs(exponent);
    let result: Rational = Rational.one();
    let factor: Rational = base;
    let remaining: number = magnitude;
    while (remaining > 0) {
      if (remaining % 2 === 1) {
        result = result.multiply(factor);
      }
      remaining = Math.floor(remaining / 2);
      if (remaining > 0) {
        factor = factor.multiply(factor);
      }
    }
    return result;
  }

  compare(other: Rational): number {
    const left: bigint = this.numerator * other.denominator;
    const right: bigint = other.numerator * this.denominator;
    if (left < right) {
      return -1;
    }
    if (left > right) {
      return 1;
    }
    return 0;
  }

  equals(other: Rational): boolean {
    return this.numerator === other.numerator && this.denominator === other.denominator;
  }

  isZero(): boolean {
    return this.numerator === 0n;
  }

  isInteger(): boolean {
    return this.denominator === 1n;
  }

  isNegative(): boolean {
    return this.numerator < 0n;
  }

  /** 近似 double（仅用于数值校验/绘图桥接；精确判定不得依赖它） */
  toNumber(): number {
    return Number(this.numerator) / Number(this.denominator);
  }

  /** 精确文本：整数输出 "n"，分数输出 "n/d" */
  toString(): string {
    if (this.denominator === 1n) {
      return this.numerator.toString();
    }
    return this.numerator.toString() + '/' + this.denominator.toString();
  }
}
