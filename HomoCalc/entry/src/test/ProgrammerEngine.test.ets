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
  });
}
