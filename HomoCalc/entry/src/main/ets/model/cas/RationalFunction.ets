/**
 * 有理函数：P(x) / Q(x)（P、Q 为精确多项式）。
 *
 * - 构造时约去公因式并把分母首一化，供零点、渐近线与奇偶性使用；
 * - `domainDenominator` 单独记录“原表达式出现过的所有分母因子”的乘积，
 *   用于定义域：约分只能消掉表达式中的孔洞，不能把它们变成可去点。
 * - 只接受四则运算、整数幂与 x；遇到函数、π/e 等返回 null，由调用方回退数值分析。
 * 对应计划 docs/cas-port-plan.md M1-1/M1-4。
 */

import { Polynomial } from './Polynomial';
import { Rational } from './Rational';
import {
  ExprNode,
  NumberNode,
  VariableNode,
  UnaryNode,
  BinaryNode,
} from './Ast';

/** 分析规模上限：次数过高的表达式交给数值 provider，避免卡住 UI */
export const MAX_RATIONAL_DEGREE: number = 40;
const MAX_POWER: number = 24;

export class RationalFunction {
  /** 约分后的分子 */
  readonly numerator: Polynomial;
  /** 约分且首一化后的分母 */
  readonly denominator: Polynomial;
  /** 原表达式中所有分母因子的乘积（不求值、不约分） */
  readonly domainDenominator: Polynomial;

  private constructor(numerator: Polynomial, denominator: Polynomial, domainDenominator: Polynomial) {
    this.numerator = numerator;
    this.denominator = denominator;
    this.domainDenominator = domainDenominator;
  }

  static one(): RationalFunction {
    return new RationalFunction(Polynomial.one(), Polynomial.one(), Polynomial.one());
  }

  static variable(): RationalFunction {
    return new RationalFunction(Polynomial.variable(), Polynomial.one(), Polynomial.one());
  }

  static constant(value: Rational): RationalFunction | null {
    return RationalFunction.build(Polynomial.constant(value), Polynomial.one(), Polynomial.one());
  }

  /** 构造并约分；分母为零或次数超限返回 null */
  static build(numerator: Polynomial, denominator: Polynomial, domainDenominator: Polynomial): RationalFunction | null {
    if (denominator.isZero() || domainDenominator.isZero()) {
      return null;
    }
    const common: Polynomial = Polynomial.gcd(numerator, denominator);
    let reducedNumerator: Polynomial = numerator;
    let reducedDenominator: Polynomial = denominator;
    if (!common.isZero()) {
      try {
        reducedNumerator = numerator.divideWithRemainder(common).quotient;
        reducedDenominator = denominator.divideWithRemainder(common).quotient;
      } catch (error) {
        return null;
      }
    }
    const lead = reducedDenominator.leading();
    if (lead === null) {
      return null;
    }
    if (!lead.equals(Rational.one())) {
      const inverse = lead.reciprocal();
      reducedNumerator = reducedNumerator.scale(inverse);
      reducedDenominator = reducedDenominator.scale(inverse);
    }
    if (reducedNumerator.degree() > MAX_RATIONAL_DEGREE
      || reducedDenominator.degree() > MAX_RATIONAL_DEGREE
      || domainDenominator.degree() > MAX_RATIONAL_DEGREE) {
      return null;
    }
    return new RationalFunction(reducedNumerator, reducedDenominator, domainDenominator);
  }

  /** 从 CAS AST 构造；不支持的节点（函数、常量、非 x 变量）返回 null */
  static fromExpr(node: ExprNode): RationalFunction | null {
    if (node instanceof NumberNode) {
      return RationalFunction.constant(node.value);
    }
    if (node instanceof VariableNode) {
      return node.name === 'x' ? RationalFunction.variable() : null;
    }
    if (node instanceof UnaryNode) {
      const operand: RationalFunction | null = RationalFunction.fromExpr(node.operand);
      if (operand === null) {
        return null;
      }
      return operand.negate();
    }
    if (node instanceof BinaryNode) {
      const left: RationalFunction | null = RationalFunction.fromExpr(node.left);
      if (left === null) {
        return null;
      }
      const right: RationalFunction | null = RationalFunction.fromExpr(node.right);
      if (right === null) {
        return null;
      }
      if (node.operator === '+') {
        return left.add(right);
      }
      if (node.operator === '-') {
        return left.subtract(right);
      }
      if (node.operator === '*') {
        return left.multiply(right);
      }
      if (node.operator === '/') {
        return left.divide(right);
      }
      if (node.operator === '^') {
        const exponentNode: ExprNode = node.right;
        if (!(exponentNode instanceof NumberNode)) {
          return null;
        }
        const exponent = exponentNode.value;
        if (!exponent.isInteger()) {
          return null;
        }
        const magnitude: number = Number(exponent.numerator);
        if (!isFinite(magnitude) || Math.abs(magnitude) > MAX_POWER) {
          return null;
        }
        return left.pow(magnitude);
      }
      return null;
    }
    return null;
  }

  negate(): RationalFunction | null {
    return RationalFunction.build(this.numerator.negate(), this.denominator, this.domainDenominator);
  }

  add(other: RationalFunction): RationalFunction | null {
    const numerator: Polynomial = this.numerator.multiply(other.denominator)
      .add(other.numerator.multiply(this.denominator));
    const denominator: Polynomial = this.denominator.multiply(other.denominator);
    const domain: Polynomial = this.domainDenominator.multiply(other.domainDenominator);
    return RationalFunction.build(numerator, denominator, domain);
  }

  subtract(other: RationalFunction): RationalFunction | null {
    const numerator: Polynomial = this.numerator.multiply(other.denominator)
      .subtract(other.numerator.multiply(this.denominator));
    const denominator: Polynomial = this.denominator.multiply(other.denominator);
    const domain: Polynomial = this.domainDenominator.multiply(other.domainDenominator);
    return RationalFunction.build(numerator, denominator, domain);
  }

  multiply(other: RationalFunction): RationalFunction | null {
    const numerator: Polynomial = this.numerator.multiply(other.numerator);
    const denominator: Polynomial = this.denominator.multiply(other.denominator);
    const domain: Polynomial = this.domainDenominator.multiply(other.domainDenominator);
    return RationalFunction.build(numerator, denominator, domain);
  }

  divide(other: RationalFunction): RationalFunction | null {
    if (other.numerator.isZero()) {
      return null;
    }
    const numerator: Polynomial = this.numerator.multiply(other.denominator);
    const denominator: Polynomial = this.denominator.multiply(other.numerator);
    // 除以 other 时，other 的分子零点同样是原表达式的无定义点
    const domain: Polynomial = this.domainDenominator
      .multiply(other.domainDenominator)
      .multiply(other.numerator);
    return RationalFunction.build(numerator, denominator, domain);
  }

  reciprocal(): RationalFunction | null {
    if (this.numerator.isZero()) {
      return null;
    }
    const domain: Polynomial = this.domainDenominator.multiply(this.numerator);
    return RationalFunction.build(this.denominator, this.numerator, domain);
  }

  pow(exponent: number): RationalFunction | null {
    if (!Number.isInteger(exponent)) {
      return null;
    }
    if (exponent === 0) {
      return RationalFunction.one();
    }
    if (exponent < 0) {
      const reciprocal: RationalFunction | null = this.reciprocal();
      if (reciprocal === null) {
        return null;
      }
      return reciprocal.pow(-exponent);
    }
    if (exponent > MAX_POWER) {
      return null;
    }
    return RationalFunction.build(
      this.numerator.pow(exponent),
      this.denominator.pow(exponent),
      this.domainDenominator.pow(exponent)
    );
  }

  /** 精确求值 P(x)/Q(x)；分母为零返回 null */
  evaluate(value: Rational): Rational | null {
    const denominator: import('./Rational').Rational = this.denominator.evaluate(value);
    if (denominator.isZero()) {
      return null;
    }
    return this.numerator.evaluate(value).divide(denominator);
  }

  toString(): string {
    const denominator: string = this.denominator.isConstant()
      ? '' : ' / (' + this.denominator.toString() + ')';
    return this.numerator.toString() + denominator;
  }
}
