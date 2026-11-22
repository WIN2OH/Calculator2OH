/**
 * CAS 抽象语法树（AST）。
 *
 * 设计目标：与绘图引擎的 token 流解耦，供符号求值、求导、化简与分析复用。
 * 所有节点都是显式类（ArkTS 不允许对象字面量作为返回类型）。
 * 对应计划 docs/cas-port-plan.md M0-2。
 */

import { Rational } from './Rational';

/** 节点基类：kind 用于调试与序列化 */
export class ExprNode {
  readonly kind: string;

  constructor(kind: string) {
    this.kind = kind;
  }
}

/** 数值节点：精确有理数 */
export class NumberNode extends ExprNode {
  readonly value: Rational;

  constructor(value: Rational) {
    super('number');
    this.value = value;
  }
}

/** 变量节点（分析场景只接受 x） */
export class VariableNode extends ExprNode {
  readonly name: string;

  constructor(name: string) {
    super('variable');
    this.name = name;
  }
}

/** 常量节点：π / e */
export class ConstantNode extends ExprNode {
  readonly name: string;

  constructor(name: string) {
    super('constant');
    this.name = name;
  }
}

/** 一元节点：+ / − */
export class UnaryNode extends ExprNode {
  readonly operator: string;
  readonly operand: ExprNode;

  constructor(operator: string, operand: ExprNode) {
    super('unary');
    this.operator = operator;
    this.operand = operand;
  }
}

/** 二元节点：+ − * / ^ */
export class BinaryNode extends ExprNode {
  readonly operator: string;
  readonly left: ExprNode;
  readonly right: ExprNode;

  constructor(operator: string, left: ExprNode, right: ExprNode) {
    super('binary');
    this.operator = operator;
    this.left = left;
    this.right = right;
  }
}

/** 函数调用节点（单参数，与绘图语法一致） */
export class FunctionNode extends ExprNode {
  readonly name: string;
  readonly argument: ExprNode;

  constructor(name: string, argument: ExprNode) {
    super('function');
    this.name = name;
    this.argument = argument;
  }
}
