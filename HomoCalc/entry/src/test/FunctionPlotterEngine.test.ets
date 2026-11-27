import { describe, it, expect } from '@ohos/hypium';
import { FunctionPlotterEngine } from '../main/ets/model/FunctionPlotterEngine';

export default function functionPlotterEngineTest() {
  describe('FunctionPlotterEngine', () => {
    it('parses and evaluates x squared', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x^2')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.evaluateAt(1)).assertEqual(1);
      expect(engine.evaluateAt(2)).assertEqual(4);
      expect(engine.evaluateAt(3)).assertEqual(9);
    });

    it('accepts ASCII pi as the constant π', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sin(2*pi*x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(0.25) - 1) < 1e-10).assertTrue();
      expect(engine.parseExpression('pi*x')).assertTrue();
      expect(Math.abs(engine.evaluateAt(1) - Math.PI) < 1e-12).assertTrue();
      // 引入自定义参数后，任意字母序列按单字母拆分（pix → p·i·x），
      // 不再以“未知函数名”报错；语法错误仍应失败
      expect(engine.parseExpression('sin(2*pi*x')).assertFalse();
    });

    it('evaluates polynomial with coefficients', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('2*x + 1')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(1);
      expect(engine.evaluateAt(1)).assertEqual(3);
      expect(engine.evaluateAt(5)).assertEqual(11);
    });

    it('strips y= prefix', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('y=x^2+1')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(1);
      expect(engine.evaluateAt(1)).assertEqual(2);
      expect(engine.evaluateAt(2)).assertEqual(5);
    });

    it('strips f(x)= prefix', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('f(x)=x*2')).assertTrue();
      expect(engine.evaluateAt(1)).assertEqual(2);
      expect(engine.evaluateAt(3)).assertEqual(6);
    });

    it('evaluates sin function', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sin(x)')).assertTrue();
      const y0 = engine.evaluateAt(0);
      const yPi2 = engine.evaluateAt(Math.PI / 2);
      const yPi = engine.evaluateAt(Math.PI);
      expect(Math.abs(y0 - 0) < 1e-10).assertTrue();
      expect(Math.abs(yPi2 - 1) < 1e-10).assertTrue();
      expect(Math.abs(yPi - 0) < 1e-10).assertTrue();
    });

    it('evaluates cos function', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('cos(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(0) - 1) < 1e-10).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI) - (-1)) < 1e-10).assertTrue();
    });

    it('returns NaN for 1/x at x=0', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('1/x')).assertTrue();
      const result = engine.evaluateAt(0);
      expect(isNaN(result)).assertTrue();
      expect(engine.evaluateAt(1)).assertEqual(1);
      expect(engine.evaluateAt(2)).assertEqual(0.5);
    });

    it('returns NaN for sqrt of negative', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sqrt(x)')).assertTrue();
      expect(isNaN(engine.evaluateAt(-1))).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.evaluateAt(4)).assertEqual(2);
    });

    it('returns NaN for ln of non-positive', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('ln(x)')).assertTrue();
      expect(isNaN(engine.evaluateAt(0))).assertTrue();
      expect(isNaN(engine.evaluateAt(-5))).assertTrue();
      expect(engine.evaluateAt(1)).assertEqual(0);
    });

    it('evaluates cubic polynomial', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x^3 - 2*x')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.evaluateAt(1)).assertEqual(-1);
      expect(engine.evaluateAt(2)).assertEqual(4);
    });

    it('evaluates composite trig expression', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('2*sin(x) + cos(x)')).assertTrue();
      const y0 = engine.evaluateAt(0);
      expect(Math.abs(y0 - 1) < 1e-10).assertTrue();
    });

    it('evaluates pi constant', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('π*x')).assertTrue();
      const y1 = engine.evaluateAt(1);
      expect(Math.abs(y1 - Math.PI) < 1e-10).assertTrue();
    });

    it('sampleRange returns correct array length', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x^2')).assertTrue();
      const samples = engine.sampleRange(0, 10, 10);
      expect(samples.length).assertEqual(11);
      expect(samples[0]).assertEqual(0);
      expect(samples[10]).assertEqual(100);
    });

    it('rejects invalid expression', 0, () => {
      const engine = new FunctionPlotterEngine();
      const result = engine.parseExpression('x + + +');
      expect(result).assertFalse();
    });

    it('handles unary minus', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('-x^2')).assertTrue();
      expect(engine.evaluateAt(1)).assertEqual(-1);
      expect(engine.evaluateAt(2)).assertEqual(-4);
    });

    it('unary minus has lower precedence than power', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('(-2)^2')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(4);
      expect(engine.parseExpression('2^-1')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0.5);
      expect(engine.parseExpression('-2x')).assertTrue();
      expect(engine.evaluateAt(3)).assertEqual(-6);
    });

    it('rejects operator sequences like 9+//', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('9+//')).assertFalse();
    });

    it('rejects trailing operator like x+', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x+')).assertFalse();
    });

    it('rejects unclosed parenthesis', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('(x+1')).assertFalse();
    });

    it('rejects extra closing parenthesis', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x+1)')).assertFalse();
    });

    it('treats empty expression as non-error invalid', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('')).assertFalse();
      expect(engine.getParseError()).assertEqual('');
    });

    it('accepts domain-limited expression as syntactically valid', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sqrt(x-5)')).assertTrue();
      expect(isNaN(engine.evaluateAt(1))).assertTrue();
      expect(engine.evaluateAt(9)).assertEqual(2);
    });

    it('parses implicit multiplication', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('2x')).assertTrue();
      expect(engine.evaluateAt(3)).assertEqual(6);
      expect(engine.parseExpression('x(x+1)')).assertTrue();
      expect(engine.evaluateAt(2)).assertEqual(6);
    });

    it('supports floor and ceil functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('floor(x)')).assertTrue();
      expect(engine.evaluateAt(2.7)).assertEqual(2);
      expect(engine.evaluateAt(-2.3)).assertEqual(-3);
      expect(engine.parseExpression('ceil(x)')).assertTrue();
      expect(engine.evaluateAt(2.1)).assertEqual(3);
      expect(engine.evaluateAt(-2.7)).assertEqual(-2);
    });

    it('supports round and sign functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('round(x)')).assertTrue();
      expect(engine.evaluateAt(2.6)).assertEqual(3);
      expect(engine.parseExpression('sign(x)')).assertTrue();
      expect(engine.evaluateAt(-5)).assertEqual(-1);
      expect(engine.evaluateAt(0)).assertEqual(0);
    });

    it('supports reciprocal trigonometric functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sec(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI / 3) - 2) < 1e-9).assertTrue();
      expect(engine.parseExpression('csc(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI / 2) - 1) < 1e-9).assertTrue();
      expect(engine.parseExpression('cot(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI / 4) - 1) < 1e-9).assertTrue();
    });

    it('parses inverse trig labels with superscript minus one', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sin⁻¹(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(1) - Math.PI / 2) < 1e-9).assertTrue();
      expect(engine.parseExpression('cosh⁻¹(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(1)) < 1e-9).assertTrue();
    });

    it('converts inverse trig results to the active angle unit', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('asin(x)')).assertTrue();
      engine.setTrigUnitMode(2);
      expect(Math.abs(engine.evaluateAt(1) - 90) < 1e-9).assertTrue();
      engine.setTrigUnitMode(3);
      expect(Math.abs(engine.evaluateAt(1) - 100) < 1e-9).assertTrue();
      engine.setTrigUnitMode(1);
    });

    it('supports hyperbolic and inverse hyperbolic functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sinh(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.parseExpression('cosh(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(1);
      expect(engine.parseExpression('tanh(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.parseExpression('sech(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(1);
      expect(engine.parseExpression('asinh(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
      expect(engine.parseExpression('acosh(x)')).assertTrue();
      expect(engine.evaluateAt(1)).assertEqual(0);
      expect(engine.parseExpression('atanh(x)')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(0);
    });

    it('respects inverse function domains', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('asin(x)')).assertTrue();
      expect(Number.isNaN(engine.evaluateAt(2))).assertTrue();
      expect(engine.parseExpression('acosh(x)')).assertTrue();
      expect(Number.isNaN(engine.evaluateAt(0.5))).assertTrue();
      expect(engine.parseExpression('atanh(x)')).assertTrue();
      expect(Number.isNaN(engine.evaluateAt(2))).assertTrue();
      expect(engine.parseExpression('asech(x)')).assertTrue();
      expect(Number.isNaN(engine.evaluateAt(0))).assertTrue();
    });

    it('accepts ascii inverse aliases and rejects unknown inverses', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('arcsin(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(0)) < 1e-9).assertTrue();
      expect(engine.parseExpression('ln⁻¹(x)')).assertFalse();
    });

    it('accepts power-written trig forms sin^2(x) and sin²(x)', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('sin^2(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI / 2) - 1) < 1e-9).assertTrue();
      expect(Math.abs(engine.evaluateAt(0)) < 1e-9).assertTrue();
      expect(engine.parseExpression('sin²(x) + 0')).assertTrue();
      expect(Math.abs(engine.evaluateAt(Math.PI / 2) - 1) < 1e-9).assertTrue();
      expect(engine.parseExpression('cos³(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(0) - 1) < 1e-9).assertTrue();
      // 与括号写法等价
      const squared = new FunctionPlotterEngine();
      expect(squared.parseExpression('(sin(x))^2')).assertTrue();
      expect(Math.abs(squared.evaluateAt(1) - Math.pow(Math.sin(1), 2)) < 1e-9).assertTrue();
      expect(engine.parseExpression('sin^2(x)')).assertTrue();
      expect(Math.abs(engine.evaluateAt(1) - squared.evaluateAt(1)) < 1e-9).assertTrue();
    });

    it('treats superscript digits as powers for variables and numbers', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('x²')).assertTrue();
      expect(engine.evaluateAt(3)).assertEqual(9);
      expect(engine.parseExpression('2²')).assertTrue();
      expect(engine.evaluateAt(0)).assertEqual(4);
    });
  });
}
