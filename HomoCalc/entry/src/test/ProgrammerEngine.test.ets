import { describe, it, expect } from '@ohos/hypium';
import { ProgrammerEngine } from '../main/ets/model/ProgrammerEngine';

export default function programmerEngineTest() {
  describe('ProgrammerEngine', () => {
    it('parentheses override precedence', 0, () => {
      const engine = new ProgrammerEngine();
      engine.pressParenthesis(true);
      engine.inputDigit('2');
      engine.pressOperator('+');
      engine.inputDigit('3');
      engine.pressParenthesis(false);
      engine.pressOperator('×');
      engine.inputDigit('4');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('20');
    });

    it('evaluates nested parentheses', 0, () => {
      const engine = new ProgrammerEngine();
      engine.pressParenthesis(true);
      engine.pressParenthesis(true);
      engine.inputDigit('2');
      engine.pressOperator('+');
      engine.inputDigit('3');
      engine.pressParenthesis(false);
      engine.pressOperator('×');
      engine.pressParenthesis(true);
      engine.inputDigit('4');
      engine.pressOperator('−');
      engine.inputDigit('1');
      engine.pressParenthesis(false);
      engine.pressParenthesis(false);
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('15');
    });

    it('evaluates bitwise operation inside parentheses', 0, () => {
      const engine = new ProgrammerEngine();
      engine.pressParenthesis(true);
      engine.inputDigit('6');
      engine.pressOperator('Or');
      engine.inputDigit('3');
      engine.pressParenthesis(false);
      engine.pressOperator('And');
      engine.inputDigit('7');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('7');
    });

    it('parses hex digits inside parentheses', 0, () => {
      const engine = new ProgrammerEngine();
      engine.pressEquals();
      engine.setRadix(16);
      engine.pressParenthesis(true);
      engine.inputDigit('A');
      engine.pressOperator('+');
      engine.inputDigit('B');
      engine.pressParenthesis(false);
      engine.pressOperator('×');
      engine.inputDigit('2');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('2A');
    });

    it('keeps bitwise operations working without parentheses', 0, () => {
      const engine = new ProgrammerEngine();
      engine.inputDigit('6');
      engine.pressOperator('And');
      engine.inputDigit('3');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('2');
    });

    it('divides values beyond 2^53 exactly', 0, () => {
      const engine = new ProgrammerEngine();
      // 2^53 + 1 = 9007199254740993，无法用 double 精确表示
      for (const digit of ['9', '0', '0', '7', '1', '9', '9', '2', '5', '4', '7', '4', '0', '9', '9', '3']) {
        engine.inputDigit(digit);
      }
      engine.pressOperator('÷');
      engine.inputDigit('3');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('3002399751580331');
    });

    it('divides 2^62 exactly', 0, () => {
      const engine = new ProgrammerEngine();
      // 4611686018427387904 ÷ 3 舍去余数得 1537228672809129301
      for (const digit of ['4', '6', '1', '1', '6', '8', '6', '0', '1', '8', '4', '2', '7', '3', '8', '7', '9', '0', '4']) {
        engine.inputDigit(digit);
      }
      engine.pressOperator('÷');
      engine.inputDigit('3');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('1537228672809129301');
    });

    it('truncates division toward zero', 0, () => {
      const engine = new ProgrammerEngine();
      // 0 − 7 = 在 64 位补码下为 -7，除以 2 应向零截断为 -3
      engine.pressOperator('−');
      engine.inputDigit('7');
      engine.pressEquals();
      engine.pressOperator('÷');
      engine.inputDigit('2');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('-3');
    });

    it('returns zero when dividing by zero', 0, () => {
      const engine = new ProgrammerEngine();
      engine.inputDigit('9');
      engine.pressOperator('÷');
      engine.inputDigit('0');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('0');
    });

    it('divides large operands inside parentheses', 0, () => {
      const engine = new ProgrammerEngine();
      engine.pressParenthesis(true);
      for (const digit of ['9', '0', '0', '7', '1', '9', '9', '2', '5', '4', '7', '4', '0', '9', '9', '3']) {
        engine.inputDigit(digit);
      }
      engine.pressParenthesis(false);
      engine.pressOperator('÷');
      engine.inputDigit('3');
      engine.pressEquals();
      expect(engine.getSnapshot().display).assertEqual('3002399751580331');
    });
  });
}
