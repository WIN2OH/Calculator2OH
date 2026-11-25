import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { CasEvaluator } from '../main/ets/model/cas/Evaluator';
import { BinaryNode, NumberNode, UnaryNode, VariableNode } from '../main/ets/model/cas/Ast';

function evaluate(expression: string, x: number): number {
  const parser = new CasParser();
  const node = parser.parse(expression);
  if (node === null) {
    throw new Error('parse failed: ' + expression + ' / ' + parser.getError());
  }
  return new CasEvaluator().evaluateAt(node, x);
}

export default function casParserTest() {
  describe('CasParser', () => {
    it('respects arithmetic precedence', 0, () => {
      expect(evaluate('2+3*4', 0)).assertEqual(14);
      expect(evaluate('(2+3)*4', 0)).assertEqual(20);
      expect(evaluate('10-2-3', 0)).assertEqual(5);
      expect(evaluate('8/4/2', 0)).assertEqual(1);
    });

    it('makes power right associative and unary lower precedence', 0, () => {
      expect(evaluate('2^3^2', 0)).assertEqual(512);
      expect(evaluate('-x^2', 2)).assertEqual(-4);
      expect(evaluate('(-x)^2', 2)).assertEqual(4);
      expect(evaluate('2^-2', 0)).assertEqual(0.25);
    });

    it('supports implicit multiplication', 0, () => {
      expect(evaluate('2x', 3)).assertEqual(6);
      expect(evaluate('(x+1)(x-1)', 3)).assertEqual(8);
      expect(evaluate('2sin(0)', 0)).assertEqual(0);
      expect(evaluate('3(x+2)', 1)).assertEqual(9);
    });

    it('supports constants and unicode operators', 0, () => {
      expect(Math.abs(evaluate('π', 0) - Math.PI) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('e', 0) - Math.E) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('2π', 0) - 2 * Math.PI) < 1e-12).assertTrue();
      // 兼容 ASCII 写法 pi（用户手打），与 π 完全等价
      expect(Math.abs(evaluate('pi', 0) - Math.PI) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('2*pi', 0) - 2 * Math.PI) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('sin(pi/2)', 0) - 1) < 1e-9).assertTrue();
      expect(evaluate('6×2', 0)).assertEqual(12);
      expect(evaluate('6÷2', 0)).assertEqual(3);
      expect(evaluate('5−2', 0)).assertEqual(3);
    });

    it('strips equation prefixes', 0, () => {
      expect(evaluate('y=x^2', 3)).assertEqual(9);
      expect(evaluate('f(x)=2x', 3)).assertEqual(6);
      expect(evaluate(' y = x + 1 ', 2)).assertEqual(3);
    });

    it('parses functions including inverse and hyperbolic', 0, () => {
      expect(evaluate('sec(0)', 0)).assertEqual(1);
      expect(evaluate('cosh(0)', 0)).assertEqual(1);
      expect(evaluate('asinh(0)', 0)).assertEqual(0);
      expect(evaluate('sin⁻¹(x)', 1)).assertEqual(Math.PI / 2);
      expect(evaluate('sinh⁻¹(x)', 0)).assertEqual(0);
    });

    it('applies the angle unit to inverse trig', 0, () => {
      const parser = new CasParser();
      const node = parser.parse('asin(x)');
      expect(node !== null).assertTrue();
      const evaluator = new CasEvaluator();
      evaluator.setTrigUnitMode(2);
      if (node !== null) {
        expect(Math.abs(evaluator.evaluateAt(node, 1) - 90) < 1e-9).assertTrue();
      }
      evaluator.setTrigUnitMode(3);
      if (node !== null) {
        expect(Math.abs(evaluator.evaluateAt(node, 1) - 100) < 1e-9).assertTrue();
      }
    });

    it('returns NaN outside function domains', 0, () => {
      expect(Number.isNaN(evaluate('ln(-1)', 0))).assertTrue();
      expect(Number.isNaN(evaluate('asin(2)', 0))).assertTrue();
      expect(Number.isNaN(evaluate('acosh(0.5)', 0))).assertTrue();
    });

    it('builds the expected AST shape', 0, () => {
      const parser = new CasParser();
      const node = parser.parse('-x^2');
      expect(node instanceof UnaryNode).assertTrue();
      if (node instanceof UnaryNode) {
        expect(node.operand instanceof BinaryNode).assertTrue();
        if (node.operand instanceof BinaryNode) {
          expect(node.operand.left instanceof VariableNode).assertTrue();
          expect(node.operand.right instanceof NumberNode).assertTrue();
        }
      }
    });

    it('reports parse errors', 0, () => {
      const parser = new CasParser();
      expect(parser.parse('')).assertEqual(null);
      expect(parser.getError()).assertEqual('empty');
      expect(parser.parse('2+')).assertEqual(null);
      expect(parser.parse('foo(x)')).assertEqual(null);
      expect(parser.getError()).assertEqual('unknown_function');
      expect(parser.parse('sin x')).assertEqual(null);
      expect(parser.parse('2 3')).assertEqual(null);
      expect(parser.parse('1..2')).assertEqual(null);
    });

    it('parses power-written trig forms sin^2(x) and sin²(x)', 0, () => {
      const reference: number = evaluate('(sin(x))^2', 1);
      expect(Math.abs(evaluate('sin^2(x)', 1) - reference) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('sin²(x)', 1) - reference) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('cos³(x)', 1) - Math.pow(Math.cos(1), 3)) < 1e-12).assertTrue();
      // 幂作用于函数整体，且可与隐式乘法、加减混合
      expect(Math.abs(evaluate('2sin^2(x)+1', 0) - 1) < 1e-12).assertTrue();
      expect(Math.abs(evaluate('sin^2(x)cos^2(x)', 1)
        - Math.pow(Math.sin(1), 2) * Math.pow(Math.cos(1), 2)) < 1e-12).assertTrue();
    });

    it('treats superscript digits as powers for variables and numbers', 0, () => {
      expect(evaluate('x²', 3)).assertEqual(9);
      expect(evaluate('2²', 0)).assertEqual(4);
      expect(evaluate('x²+1', 2)).assertEqual(5);
    });
  });
}
