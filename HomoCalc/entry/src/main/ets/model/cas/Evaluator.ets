/**
 * CAS 数值求值器（AST → double）。
 *
 * 用于数值校验、极限/求根的初值采样；符号判定仍应走精确路径。
 * 函数语义与 FunctionPlotterEngine 保持一致（含 DEG/RAD/GRAD）。
 * 对应计划 docs/cas-port-plan.md M0-3。
 */

import {
  ExprNode,
  NumberNode,
  VariableNode,
  ConstantNode,
  UnaryNode,
  BinaryNode,
  FunctionNode,
} from './Ast';

export class CasEvaluator {
  private trigUnit: number = 1;

  setTrigUnitMode(unit: number): void {
    this.trigUnit = unit;
  }

  getTrigUnitMode(): number {
    return this.trigUnit;
  }

  evaluateAt(node: ExprNode, x: number): number {
    return this.evaluate(node, x);
  }

  private evaluate(node: ExprNode, x: number): number {
    if (node instanceof NumberNode) {
      return node.value.toNumber();
    }
    if (node instanceof VariableNode) {
      return node.name === 'x' ? x : NaN;
    }
    if (node instanceof ConstantNode) {
      return node.name === 'pi' ? Math.PI : Math.E;
    }
    if (node instanceof UnaryNode) {
      const value: number = this.evaluate(node.operand, x);
      return node.operator === '-' ? -value : value;
    }
    if (node instanceof BinaryNode) {
      const left: number = this.evaluate(node.left, x);
      const right: number = this.evaluate(node.right, x);
      switch (node.operator) {
        case '+': return left + right;
        case '-': return left - right;
        case '*': return left * right;
        case '/': return left / right;
        case '^': return Math.pow(left, right);
        default: return NaN;
      }
    }
    if (node instanceof FunctionNode) {
      return this.applyFunction(node.name, this.evaluate(node.argument, x));
    }
    return NaN;
  }

  private toRadians(angle: number): number {
    if (this.trigUnit === 2) return angle * Math.PI / 180;
    if (this.trigUnit === 3) return angle * Math.PI / 200;
    return angle;
  }

  private fromRadians(radians: number): number {
    if (!isFinite(radians)) return NaN;
    if (this.trigUnit === 2) return radians * 180 / Math.PI;
    if (this.trigUnit === 3) return radians * 200 / Math.PI;
    return radians;
  }

  private applyFunction(name: string, x: number): number {
    switch (name) {
      case 'sin': return Math.sin(this.toRadians(x));
      case 'cos': return Math.cos(this.toRadians(x));
      case 'tan': return Math.tan(this.toRadians(x));
      case 'sec': return 1 / Math.cos(this.toRadians(x));
      case 'csc': return 1 / Math.sin(this.toRadians(x));
      case 'cot': return 1 / Math.tan(this.toRadians(x));
      case 'asin': return this.fromRadians(Math.asin(x));
      case 'acos': return this.fromRadians(Math.acos(x));
      case 'atan': return this.fromRadians(Math.atan(x));
      case 'asec': return this.fromRadians(Math.acos(1 / x));
      case 'acsc': return this.fromRadians(Math.asin(1 / x));
      case 'acot': return this.fromRadians(Math.atan2(1, x));
      case 'sinh': return Math.sinh(x);
      case 'cosh': return Math.cosh(x);
      case 'tanh': return Math.tanh(x);
      case 'sech': return 1 / Math.cosh(x);
      case 'csch': return 1 / Math.sinh(x);
      case 'coth': return 1 / Math.tanh(x);
      case 'asinh': return Math.asinh(x);
      case 'acosh': return Math.acosh(x);
      case 'atanh': return Math.atanh(x);
      case 'asech': return x > 0 ? Math.acosh(1 / x) : NaN;
      case 'acsch': return x !== 0 ? Math.asinh(1 / x) : NaN;
      case 'acoth': return Math.abs(x) > 1 ? Math.atanh(1 / x) : NaN;
      case 'ln': return x > 0 ? Math.log(x) : NaN;
      case 'log': return x > 0 ? Math.log10(x) : NaN;
      case 'sqrt': return x >= 0 ? Math.sqrt(x) : NaN;
      case 'abs': return Math.abs(x);
      case 'exp': return Math.exp(x);
      case 'floor': return Math.floor(x);
      case 'ceil': return Math.ceil(x);
      case 'round': return Math.round(x);
      case 'sign': return Math.sign(x);
      default: return NaN;
    }
  }
}
