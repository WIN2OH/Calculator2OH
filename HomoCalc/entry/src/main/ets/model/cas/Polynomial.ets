/**
 * 精确多项式（有理系数，按升幂存储）。
 *
 * 供有理函数分析使用：加减乘、非负整数幂、求导、求值、带余除法与最大公因式。
 * 所有系数都是 `Rational`，因此整除、零点与奇偶性判定不依赖浮点误差。
 * 对应计划 docs/cas-port-plan.md M1-1/M1-4 的代数底座。
 */

import { Rational } from './Rational';

/** 带余除法结果 */
export class PolynomialDivision {
  quotient: Polynomial;
  remainder: Polynomial;

  constructor(quotient: Polynomial, remainder: Polynomial) {
    this.quotient = quotient;
    this.remainder = remainder;
  }
}

export class Polynomial {
  /** 升幂系数；零多项式为空数组 */
  readonly coefficients: Rational[];

  constructor(coefficients: Rational[]) {
    const trimmed: Rational[] = coefficients.slice();
    while (trimmed.length > 0 && trimmed[trimmed.length - 1].isZero()) {
      trimmed.pop();
    }
    this.coefficients = trimmed;
  }

  static zero(): Polynomial {
    return new Polynomial([]);
  }

  static constant(value: Rational): Polynomial {
    return value.isZero() ? Polynomial.zero() : new Polynomial([value]);
  }

  static one(): Polynomial {
    return Polynomial.constant(Rational.one());
  }

  static variable(): Polynomial {
    return new Polynomial([Rational.zero(), Rational.one()]);
  }

  /** 零多项式返回 -1 */
  degree(): number {
    return this.coefficients.length - 1;
  }

  isZero(): boolean {
    return this.coefficients.length === 0;
  }

  isConstant(): boolean {
    return this.coefficients.length <= 1;
  }

  coefficient(index: number): Rational {
    if (index < 0 || index >= this.coefficients.length) {
      return Rational.zero();
    }
    return this.coefficients[index];
  }

  leading(): Rational | null {
    if (this.isZero()) {
      return null;
    }
    return this.coefficients[this.coefficients.length - 1];
  }

  add(other: Polynomial): Polynomial {
    const length: number = Math.max(this.coefficients.length, other.coefficients.length);
    const result: Rational[] = [];
    for (let i = 0; i < length; i++) {
      result.push(this.coefficient(i).add(other.coefficient(i)));
    }
    return new Polynomial(result);
  }

  subtract(other: Polynomial): Polynomial {
    const length: number = Math.max(this.coefficients.length, other.coefficients.length);
    const result: Rational[] = [];
    for (let i = 0; i < length; i++) {
      result.push(this.coefficient(i).subtract(other.coefficient(i)));
    }
    return new Polynomial(result);
  }

  negate(): Polynomial {
    const result: Rational[] = [];
    for (let i = 0; i < this.coefficients.length; i++) {
      result.push(this.coefficients[i].negate());
    }
    return new Polynomial(result);
  }

  scale(factor: Rational): Polynomial {
    if (factor.isZero()) {
      return Polynomial.zero();
    }
    const result: Rational[] = [];
    for (let i = 0; i < this.coefficients.length; i++) {
      result.push(this.coefficients[i].multiply(factor));
    }
    return new Polynomial(result);
  }

  multiply(other: Polynomial): Polynomial {
    if (this.isZero() || other.isZero()) {
      return Polynomial.zero();
    }
    const result: Rational[] = [];
    for (let i = 0; i < this.coefficients.length + other.coefficients.length - 1; i++) {
      result.push(Rational.zero());
    }
    for (let i = 0; i < this.coefficients.length; i++) {
      for (let j = 0; j < other.coefficients.length; j++) {
        result[i + j] = result[i + j].add(this.coefficients[i].multiply(other.coefficients[j]));
      }
    }
    return new Polynomial(result);
  }

  /** 非负整数幂 */
  pow(exponent: number): Polynomial {
    if (exponent < 0 || !Number.isInteger(exponent)) {
      throw new Error('Polynomial: exponent must be a non-negative integer');
    }
    let result: Polynomial = Polynomial.one();
    let factor: Polynomial = this;
    let remaining: number = exponent;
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

  derivative(): Polynomial {
    const result: Rational[] = [];
    for (let i = 1; i < this.coefficients.length; i++) {
      result.push(this.coefficients[i].multiply(new Rational(BigInt(i))));
    }
    return new Polynomial(result);
  }

  /** 精确求值（Horner） */
  evaluate(value: Rational): Rational {
    let result: Rational = Rational.zero();
    for (let i = this.coefficients.length - 1; i >= 0; i--) {
      result = result.multiply(value).add(this.coefficients[i]);
    }
    return result;
  }

  evaluateNumber(value: number): number {
    let result: number = 0;
    for (let i = this.coefficients.length - 1; i >= 0; i--) {
      result = result * value + this.coefficients[i].toNumber();
    }
    return result;
  }

  equals(other: Polynomial): boolean {
    if (this.coefficients.length !== other.coefficients.length) {
      return false;
    }
    for (let i = 0; i < this.coefficients.length; i++) {
      if (!this.coefficients[i].equals(other.coefficients[i])) {
        return false;
      }
    }
    return true;
  }

  /** 带余除法：this = quotient * divisor + remainder */
  divideWithRemainder(divisor: Polynomial): PolynomialDivision {
    if (divisor.isZero()) {
      throw new Error('Polynomial: division by zero polynomial');
    }
    const divisorLead: Rational | null = divisor.leading();
    if (divisorLead === null) {
      throw new Error('Polynomial: division by zero polynomial');
    }
    const remainder: Rational[] = this.coefficients.slice();
    const degreeDifference: number = this.degree() - divisor.degree();
    const quotient: Rational[] = [];
    for (let i = 0; i <= degreeDifference; i++) {
      quotient.push(Rational.zero());
    }
    for (let i = degreeDifference; i >= 0; i--) {
      const numeratorLead: Rational = remainder[i + divisor.degree()];
      const factor: Rational = numeratorLead.divide(divisorLead);
      quotient[i] = factor;
      for (let j = 0; j <= divisor.degree(); j++) {
        const index: number = i + j;
        remainder[index] = remainder[index].subtract(factor.multiply(divisor.coefficient(j)));
      }
    }
    return new PolynomialDivision(new Polynomial(quotient), new Polynomial(remainder));
  }

  /** 首一化：除以首项系数；零多项式保持为零 */
  monic(): Polynomial {
    const lead: Rational | null = this.leading();
    if (lead === null || lead.equals(Rational.one())) {
      return this;
    }
    return this.scale(lead.reciprocal());
  }

  /** 首一最大公因式；gcd(0, 0) 为零多项式 */
  static gcd(left: Polynomial, right: Polynomial): Polynomial {
    let a: Polynomial = left;
    let b: Polynomial = right;
    while (!b.isZero()) {
      const remainder: Polynomial = a.divideWithRemainder(b).remainder;
      a = b;
      b = remainder;
    }
    return a.monic();
  }

  /** 调试/测试用：按降幂输出，例如 2x^2 - 3x + 1 */
  toString(): string {
    if (this.isZero()) {
      return '0';
    }
    const parts: string[] = [];
    for (let i = this.coefficients.length - 1; i >= 0; i--) {
      const coefficient: Rational = this.coefficients[i];
      if (coefficient.isZero()) {
        continue;
      }
      const magnitude: Rational = coefficient.abs();
      const sign: string = coefficient.isNegative() ? ' - ' : (parts.length === 0 ? '' : ' + ');
      let term: string;
      if (i === 0) {
        term = magnitude.toString();
      } else {
        term = magnitude.equals(Rational.one()) ? '' : magnitude.toString();
        term += 'x';
        if (i > 1) {
          term += '^' + i.toString();
        }
      }
      parts.push(sign + term);
    }
    return parts.join('');
  }
}
