import { describe, it, expect } from '@ohos/hypium';
import { CalculatorEngine } from '../main/ets/model/CalculatorEngine';

export default function calculatorEngineTest() {
  describe('CalculatorEngine', () => {
    it('calculates hyperbolic and rounding functions', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.pressScientific('sinh');
      // 双曲函数不做角度换算，sinh(1) 直接按弧度计算
      expect(engine.getSnapshot().display).assertEqual('1.1752011936438');
      engine.press('3');
      engine.pressScientific('floor');
      expect(engine.getSnapshot().display).assertEqual('3');
    });

    it('calculates scientific power and modulo', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.pressScientific('xʸ');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('8');
      engine.press('1');
      engine.press('0');
      engine.pressScientific('mod');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1');
    });

    it('calculates random values in range', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressScientific('rand');
      const value: number = Number(engine.getSnapshot().display);
      expect(value >= 0 && value < 1).assertTrue();
    });

    it('calculates trigonometric functions in degree mode', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('9');
      engine.press('0');
      engine.pressScientific('sin');
      expect(engine.getSnapshot().display).assertEqual('1');
    });

    it('supports radian mode and inverse trigonometry', 0, () => {
      const engine = new CalculatorEngine();
      engine.setAngleMode('RAD');
      engine.press('1');
      engine.pressScientific('sin⁻¹');
      expect(engine.getSnapshot().display).assertEqual('1.5707963267949');
    });

    it('supports gradian mode', 0, () => {
      const engine = new CalculatorEngine();
      engine.setAngleMode('GRAD');
      engine.press('1');
      engine.press('0');
      engine.press('0');
      engine.pressScientific('sin');
      expect(engine.getSnapshot().display).assertEqual('1');
      engine.pressScientific('sin⁻¹');
      expect(engine.getSnapshot().display).assertEqual('100');
    });

    it('enters exponent with exp key', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('.');
      engine.press('5');
      engine.pressScientific('exp');
      expect(engine.getSnapshot().display).assertEqual('1.5e+0');
      engine.press('3');
      expect(engine.getSnapshot().display).assertEqual('1.5e+3');
      engine.press('±');
      expect(engine.getSnapshot().display).assertEqual('1.5e-3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.0015');
    });

    it('commits exp entry on operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.pressScientific('exp');
      engine.press('3');
      engine.press('+');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('2002');
    });

    it('backspace exits exponent entry', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('7');
      engine.pressScientific('exp');
      expect(engine.getSnapshot().display).assertEqual('7.e+0');
      engine.press('⌫');
      expect(engine.getSnapshot().display).assertEqual('7');
      engine.press('2');
      expect(engine.getSnapshot().display).assertEqual('72');
    });

    it('exposes scientific notation flag', 0, () => {
      const engine = new CalculatorEngine();
      expect(engine.getSnapshot().scientificNotation).assertFalse();
      engine.toggleScientificNotation();
      expect(engine.getSnapshot().scientificNotation).assertTrue();
    });

    it('calculates logarithm and factorial', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('0');
      engine.pressScientific('log');
      expect(engine.getSnapshot().display).assertEqual('1');
      engine.press('5');
      engine.pressScientific('x!');
      expect(engine.getSnapshot().display).assertEqual('120');
    });

    it('supports mathematical constants', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressScientific('π');
      expect(engine.getSnapshot().display).assertEqual('3.14159265358979');
    });

    it('adds operands and records history', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('=');
      const state = engine.getSnapshot();
      expect(state.display).assertEqual('5');
      expect(state.history[0].expression).assertEqual('2 + 3=');
      expect(state.history[0].result).assertEqual('5');
    });

    it('keeps the finished expression visible after equals', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      expect(engine.getSnapshot().expression).assertEqual('2 +');
      engine.press('=');
      expect(engine.getSnapshot().expression).assertEqual('2 + 3=');
      engine.press('7');
      expect(engine.getSnapshot().expression).assertEqual('');
    });

    it('records a bare equals press like the original', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('=');
      const state = engine.getSnapshot();
      expect(state.display).assertEqual('0');
      expect(state.history.length).assertEqual(1);
      expect(state.history[0].expression).assertEqual('0=');
      expect(state.history[0].result).assertEqual('0');
      engine.press('=');
      expect(engine.getSnapshot().history.length).assertEqual(2);
    });

    it('chains operations left to right', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('8');
      engine.press('−');
      engine.press('3');
      engine.press('+');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('7');
    });

    it('reports division by zero', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('9');
      engine.press('÷');
      engine.press('0');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('ERR_DIV_BY_ZERO');
    });

    it('formats decimal results', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('4');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.25');
    });

    it('stores and recalls memory', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('4');
      engine.memoryAdd();
      engine.press('C');
      engine.memoryRecall();
      expect(engine.getSnapshot().display).assertEqual('4');
      expect(engine.getSnapshot().hasMemory).assertTrue();
    });

    it('calculates permutations and combinations', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.pressScientific('nPr');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('20');
      engine.press('5');
      engine.pressScientific('nCr');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('10');
    });

    it('stores the current display in memory', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('4');
      engine.press('2');
      engine.memoryStore();
      engine.press('9');
      engine.memoryRecall();
      expect(engine.getSnapshot().display).assertEqual('42');
      expect(engine.getSnapshot().hasMemory).assertTrue();
    });

    it('clears history and restores a selected result', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('6');
      engine.press('×');
      engine.press('7');
      engine.press('=');
      engine.restoreHistoryItem(0);
      expect(engine.getSnapshot().display).assertEqual('42');
      expect(engine.getSnapshot().expression).assertEqual('6 × 7=');
      engine.clearHistory();
      expect(engine.getSnapshot().history.length).assertEqual(0);
    });

    it('shows the typed expression in the expression field', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      expect(engine.getSnapshot().expression).assertEqual('(');
      engine.press('2');
      expect(engine.getSnapshot().expression).assertEqual('(');
      engine.press('+');
      expect(engine.getSnapshot().expression).assertEqual('(2 +');
      engine.press('3');
      expect(engine.getSnapshot().expression).assertEqual('(2 +');
      engine.pressParenthesis(false);
      expect(engine.getSnapshot().expression).assertEqual('(2 + 3)');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('5');
      expect(engine.getSnapshot().expression).assertEqual('(2 + 3)=');
    });

    it('evaluates multiplication before addition', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('×');
      engine.press('4');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('14');
    });

    it('parentheses override precedence', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.pressParenthesis(false);
      engine.press('×');
      engine.press('4');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('20');
    });

    it('evaluates nested parentheses', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.pressParenthesis(false);
      engine.press('×');
      engine.pressParenthesis(true);
      engine.press('4');
      engine.press('−');
      engine.press('1');
      engine.pressParenthesis(false);
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('15');
    });

    it('calculates y-root of x', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('7');
      engine.pressScientific('ʸ√x');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('3');
    });

    it('calculates log base y', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('8');
      engine.pressScientific('logᵧ');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('3');
    });

    it('keeps the pending operand when opening a parenthesis after an operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('3');
      engine.press('+');
      engine.pressParenthesis(true);
      engine.press('4');
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('7');
    });

    it('multiplies the previous value when a parenthesis follows an operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('6');
      engine.press('×');
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('1');
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('18');
    });

    it('does not lose the operator expression when typing parentheses directly', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.press('−');
      engine.pressParenthesis(true);
      expect(engine.getSnapshot().expression).assertEqual('5 − (');
      engine.press('8');
      expect(engine.getSnapshot().expression).assertEqual('5 − (');
      engine.pressParenthesis(false);
      expect(engine.getSnapshot().display).assertEqual('8');
      expect(engine.getSnapshot().expression).assertEqual('5 − (8)');
    });
    it('eliminates IEEE754 tail for 0.1+0.2', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('0');
      engine.press('.');
      engine.press('1');
      engine.press('+');
      engine.press('0');
      engine.press('.');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.3');
    });

    it('eliminates tail in chained operations 1/3*3', 0, () => {
      // 引擎在运算间用格式化字符串存储中间值，1/3 的尾数会残留
      // 完整解决需改为保留内部高精度数字，此处仅验证 format() 不放大误差
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('3');
      engine.press('=');
      const display = engine.getSnapshot().display;
      expect(display.startsWith('0.3333333')).assertTrue();
      // 10位精度下 1/3*3 ≈ 0.9999999999，可接受误差
      engine.press('×');
      engine.press('3');
      engine.press('=');
      const result = Number(engine.getSnapshot().display);
      expect(Math.abs(result - 1)).assertLess(0.001);
    });

    it('keeps 1/3 at reasonable precision', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('3');
      engine.press('=');
      const display = engine.getSnapshot().display;
      expect(display.startsWith('0.33333333')).assertTrue();
    });

    it('eliminates tail in multiplication 1.1*1.1', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('.');
      engine.press('1');
      engine.press('×');
      engine.press('1');
      engine.press('.');
      engine.press('1');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1.21');
    });

    it('handles three decimal additions without tail', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('0');
      engine.press('.');
      engine.press('1');
      engine.press('+');
      engine.press('0');
      engine.press('.');
      engine.press('2');
      engine.press('+');
      engine.press('0');
      engine.press('.');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.6');
    });

    it('evaluates power before multiplication in expressions', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('×');
      engine.press('3');
      engine.pressScientific('xʸ');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('18');
    });

    it('evaluates mod at the same precedence as multiplication', 0, () => {
      // Windows Calculator 的 NPrecedenceOfOp 将 MOD 与 × ÷ 归为同级
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('×');
      engine.press('6');
      engine.pressScientific('mod');
      engine.press('4');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0');
    });

    it('applies unary functions to the current operand in expressions', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('3');
      engine.pressScientific('x²');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('9');

      const reciprocal = new CalculatorEngine();
      reciprocal.pressParenthesis(true);
      reciprocal.press('1');
      reciprocal.press('2');
      reciprocal.pressScientific('1/x');
      reciprocal.press('=');
      expect(reciprocal.getSnapshot().display).assertEqual('0.0833333333333333');
    });

    it('reports an error for unbalanced leftover tokens', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('×');
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('ERR_DIV_BY_ZERO');
    });

    it('records an intermediate history entry per chained operator in standard mode', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('×');
      engine.press('2');
      engine.press('×');
      engine.press('3');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('6');
      expect(snapshot.history.length).assertEqual(2);
      expect(snapshot.history[0].expression).assertEqual('2 × 3=');
      expect(snapshot.history[0].result).assertEqual('6');
      expect(snapshot.history[1].expression).assertEqual('1 × 2=');
      expect(snapshot.history[1].result).assertEqual('2');
      expect(snapshot.expression).assertEqual('2 × 3=');
    });

    it('shows the intermediate result when chaining in standard mode', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('×');
      engine.press('2');
      engine.press('×');
      const snapshot = engine.getSnapshot();
      expect(snapshot.expression).assertEqual('2 ×');
      expect(snapshot.display).assertEqual('2');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('1 × 2=');
    });

    it('keeps one running expression in scientific mode until equals', 0, () => {
      const engine = new CalculatorEngine(false);
      engine.press('1');
      engine.press('×');
      engine.press('2');
      engine.press('×');
      let snapshot = engine.getSnapshot();
      expect(snapshot.expression).assertEqual('1 × 2 ×');
      expect(snapshot.history.length).assertEqual(0);
      engine.press('3');
      engine.press('=');
      snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('6');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('1 × 2 × 3=');
      expect(snapshot.history[0].result).assertEqual('6');
    });

    it('replaces the operator when two operators are pressed in a row', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.press('+');
      engine.press('×');
      engine.press('2');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('10');
      expect(snapshot.history[0].expression).assertEqual('5 × 2=');
      expect(snapshot.history[0].result).assertEqual('10');
    });

    it('keeps chaining with scientific binary operators', 0, () => {
      const engine = new CalculatorEngine(false);
      engine.press('2');
      engine.pressScientific('xʸ');
      engine.press('3');
      engine.press('×');
      engine.press('2');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('16');
      expect(snapshot.history[0].expression).assertEqual('2 xʸ 3 × 2=');
      expect(snapshot.history[0].result).assertEqual('16');
    });

    it('treats pi as the current operand for chaining', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressScientific('π');
      engine.press('×');
      engine.press('2');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('6.28318530717959');
    });

    it('records a unary calculation when equals is pressed', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('0.5');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('sin(30)=');
      expect(snapshot.history[0].result).assertEqual('0.5');
      expect(snapshot.expression).assertEqual('sin(30)=');
    });

    it('discards the running unary expression when C is pressed', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.press('C');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('0');
      expect(snapshot.expression).assertEqual('');
      expect(snapshot.history.length).assertEqual(0);
    });

    it('does not commit unary history when C follows a binary operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.press('+');
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.press('C');
      expect(engine.getSnapshot().history.length).assertEqual(0);
    });

    it('keeps the unary expression in binary history', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.press('+');
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.press('=');
      expect(engine.getSnapshot().history[0].expression).assertEqual('5 + sin(30)=');
      expect(engine.getSnapshot().history[0].result).assertEqual('5.5');
    });

    it('nests consecutive unary expressions in history', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.pressScientific('x²');
      engine.press('=');
      expect(engine.getSnapshot().history[0].expression).assertEqual('x²(sin(30))=');
      expect(engine.getSnapshot().history[0].result).assertEqual('0.25');
    });

    it('does not duplicate history when C follows equals', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      engine.press('=');
      engine.press('C');
      expect(engine.getSnapshot().history.length).assertEqual(1);
    });

    it('shows the unary formula in the expression line', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('6');
      engine.pressScientific('sin');
      const snapshot = engine.getSnapshot();
      expect(snapshot.expression).assertEqual('sin(6)');
      expect(snapshot.display).assertEqual('0.104528463267653');
      engine.pressScientific('x²');
      expect(engine.getSnapshot().expression).assertEqual('x²(sin(6))');
    });

    it('shows the unary formula after a pending operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('5');
      engine.press('+');
      engine.press('3');
      engine.press('0');
      engine.pressScientific('sin');
      expect(engine.getSnapshot().expression).assertEqual('5 + sin(30)');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.expression).assertEqual('5 + sin(30)=');
      expect(snapshot.history[0].expression).assertEqual('5 + sin(30)=');
      expect(snapshot.history[0].result).assertEqual('5.5');
    });

    it('commits a unary sub-expression when a new number starts', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('9');
      engine.pressScientific('√x');
      engine.press('5');
      expect(engine.getSnapshot().expression).assertEqual('√(9)');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('5');
      expect(snapshot.history.length).assertEqual(2);
      expect(snapshot.history[0].expression).assertEqual('5=');
      expect(snapshot.history[0].result).assertEqual('5');
      expect(snapshot.history[1].expression).assertEqual('√(9)');
      expect(snapshot.history[1].result).assertEqual('3');
    });

    it('commits a unary sub-expression on CE without an equals sign', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('9');
      engine.pressScientific('√x');
      engine.press('CE');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('0');
      expect(snapshot.expression).assertEqual('√(9)');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('√(9)');
      expect(snapshot.history[0].result).assertEqual('3');
    });

    it('repeats the last operation on consecutive equals', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('=');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('8');
      expect(snapshot.history.length).assertEqual(2);
      expect(snapshot.history[0].expression).assertEqual('5 + 3=');
      expect(snapshot.history[0].result).assertEqual('8');
      expect(snapshot.history[1].expression).assertEqual('2 + 3=');
      expect(snapshot.history[1].result).assertEqual('5');
    });

    it('repeats the last operation on the current display after new input', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('=');
      engine.press('7');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('10');
      expect(snapshot.history[0].expression).assertEqual('7 + 3=');
      expect(snapshot.history[0].result).assertEqual('10');
    });

    it('clears the repeat operation when C is pressed', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('=');
      engine.press('C');
      engine.press('7');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('7');
      expect(engine.getSnapshot().history[0].expression).assertEqual('7=');
    });

    it('uses the left operand when equals follows an operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('4');
      expect(snapshot.history[0].expression).assertEqual('2 + 2=');
    });

    it('commits the computed result when chaining in standard mode', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('4');
      engine.pressScientific('√x');
      engine.press('+');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('4');
      expect(snapshot.expression).assertEqual('4 +');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('2 + √(4)=');
      expect(snapshot.history[0].result).assertEqual('4');
    });

    it('keeps the unary operand in the running expression in scientific mode', 0, () => {
      const engine = new CalculatorEngine(false);
      engine.press('2');
      engine.press('+');
      engine.press('4');
      engine.pressScientific('√x');
      engine.press('+');
      const snapshot = engine.getSnapshot();
      expect(snapshot.expression).assertEqual('2 + √(4) +');
      expect(snapshot.history.length).assertEqual(0);
    });

    it('replaces a unary operand with the next typed number', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('4');
      engine.pressScientific('√x');
      engine.press('5');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('7');
      expect(snapshot.history.length).assertEqual(1);
      expect(snapshot.history[0].expression).assertEqual('2 + 5=');
      expect(snapshot.history[0].result).assertEqual('7');
    });

    it('restores a history item and continues with an operator', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.press('=');
      engine.restoreHistoryItem(0);
      expect(engine.getSnapshot().expression).assertEqual('2 + 3=');
      engine.press('+');
      engine.press('1');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('6');
      expect(snapshot.expression).assertEqual('5 + 1=');
      expect(snapshot.history[0].expression).assertEqual('5 + 1=');
      expect(snapshot.history[1].expression).assertEqual('2 + 3=');
    });

    it('applies percent of the left operand for addition and subtraction', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('0');
      engine.press('0');
      engine.press('+');
      engine.press('1');
      engine.press('0');
      engine.press('%');
      expect(engine.getSnapshot().display).assertEqual('20');
      expect(engine.getSnapshot().expression).assertEqual('200 + 20');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('220');
      expect(snapshot.history[0].expression).assertEqual('200 + 20=');
      expect(snapshot.history[0].result).assertEqual('220');
    });

    it('divides by 100 for percent in multiplication', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('0');
      engine.press('0');
      engine.press('×');
      engine.press('1');
      engine.press('0');
      engine.press('%');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('20');
      expect(snapshot.history[0].expression).assertEqual('200 × 0.1=');
      expect(snapshot.history[0].result).assertEqual('20');
    });

    it('uses scientific notation instead of collapsing tiny results to zero', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('1');
      for (let i = 0; i < 11; i++) engine.press('0');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1e-11');
    });

    it('switches values below 1e-6 to scientific notation', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('1');
      for (let i = 0; i < 7; i++) engine.press('0');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1e-7');
    });

    it('switches huge results to scientific notation', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      for (let i = 0; i < 14; i++) engine.press('0');
      engine.press('×');
      engine.press('1');
      engine.press('0');
      engine.press('0');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1e+16');
    });

    it('keeps 15 significant digits for repeating decimals', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('2');
      engine.press('2');
      engine.press('÷');
      engine.press('7');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('3.14285714285714');
    });

    it('preserves exact integers up to 2^53-1', 0, () => {
      const engine = new CalculatorEngine();
      for (const digit of ['9', '0', '0', '7', '1', '9', '9', '2', '5', '4', '7', '4', '0', '9', '9', '1']) {
        engine.press(digit);
      }
      expect(engine.getSnapshot().display).assertEqual('9007199254740991');
    });

    it('shows full precision when F-E notation is enabled', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressScientific('π');
      engine.toggleScientificNotation();
      expect(engine.getSnapshot().display).assertEqual('3.14159265358979e+0');
    });

    it('keeps chained division exact (1/3*3 returns 1)', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.333333333333333');
      engine.press('×');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1');
    });

    it('keeps inline chaining exact (1/3*3 without equals)', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('1');
      engine.press('÷');
      engine.press('3');
      engine.press('×');
      engine.press('3');
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1');
    });

    it('multiplies decimal operands exactly', 0, () => {
      const engine = new CalculatorEngine();
      for (const key of ['1', '.', '0', '0', '5', '×', '1', '0', '0', '=']) engine.press(key);
      expect(engine.getSnapshot().display).assertEqual('100.5');
    });

    it('adds decimal operands exactly', 0, () => {
      const engine = new CalculatorEngine();
      for (const key of ['2', '.', '6', '7', '5', '+', '0', '.', '0', '0', '5', '=']) engine.press(key);
      expect(engine.getSnapshot().display).assertEqual('2.68');
    });

    it('limits manual input to 16 significant digits', 0, () => {
      const engine = new CalculatorEngine();
      for (const digit of '1234567890123456') engine.press(digit);
      expect(engine.getSnapshot().display).assertEqual('1234567890123456');
      engine.press('7');
      expect(engine.getSnapshot().display).assertEqual('1234567890123456');
    });

    it('limits expression-mode input to 16 significant digits', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      for (const digit of '12345678901234567') engine.press(digit);
      expect(engine.getSnapshot().display).assertEqual('1234567890123456');
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('1.23456789012346e+15');
    });

    it('allows leading fractional zeros but caps the input buffer', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('.');
      for (let i = 0; i < 20; i++) engine.press('0');
      engine.press('1');
      expect(engine.getSnapshot().display).assertEqual('0.000000000000000000001');
    });

    it('caps a long leading-zero input buffer at 64 characters', 0, () => {
      const engine = new CalculatorEngine();
      engine.press('.');
      for (let i = 0; i < 62; i++) engine.press('0');
      expect(engine.getSnapshot().display.length).assertEqual(64);
      engine.press('0');
      expect(engine.getSnapshot().display.length).assertEqual(64);
    });

    it('evaluates parenthesised decimals exactly', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      for (const key of ['0', '.', '1', '+', '0', '.', '2']) engine.press(key);
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().display).assertEqual('0.3');
      expect(engine.getSnapshot().history[0].expression).assertEqual('(0.1 + 0.2)=');
      expect(engine.getSnapshot().history[0].result).assertEqual('0.3');
      expect(engine.getSnapshot().expression).assertEqual('(0.1 + 0.2)=');
    });

    it('applies unary functions to a closed parenthesis group', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.pressParenthesis(false);
      engine.pressScientific('√x');
      expect(engine.getSnapshot().expression).assertEqual('√(2 + 3)');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.history[0].expression).assertEqual('√(2 + 3)=');
      expect(snapshot.history[0].result).assertEqual('2.23606797749979');
    });

    it('keeps unary notation inside a parenthesis group', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('2');
      engine.press('+');
      engine.press('3');
      engine.pressScientific('√x');
      expect(engine.getSnapshot().expression).assertEqual('(2 + √(3)');
      engine.pressParenthesis(false);
      engine.press('=');
      expect(engine.getSnapshot().history[0].expression).assertEqual('(2 + √(3))=');
    });

    it('inserts implicit multiplication after a closed group', 0, () => {
      const engine = new CalculatorEngine();
      engine.pressParenthesis(true);
      engine.press('8');
      engine.pressParenthesis(false);
      engine.press('2');
      engine.press('=');
      const snapshot = engine.getSnapshot();
      expect(snapshot.display).assertEqual('16');
      expect(snapshot.history[0].expression).assertEqual('(8) × 2=');
      expect(snapshot.history[0].result).assertEqual('16');
    });
  });
}
