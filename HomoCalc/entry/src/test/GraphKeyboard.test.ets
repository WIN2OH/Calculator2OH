import { describe, it, expect } from '@ohos/hypium';
import {
  funcLabel,
  funcToken,
  ineqLabel,
  keyboardDisplayLabel,
  keyboardTokenFor,
  tokenFor,
  trigLabel,
} from '../main/ets/model/graph/GraphKeyboardModel';

/** 绘图键盘标签 / token 映射（阶段 2 第二批） */
export default function graphKeyboardTest() {
  describe('GraphKeyboard', () => {
    it('selects trig rows from 2nd and hyp flags', 0, () => {
      expect(trigLabel(0, false, false)).assertEqual('sin');
      expect(trigLabel(5, false, false)).assertEqual('cot');
      expect(trigLabel(0, true, false)).assertEqual('sin⁻¹');
      expect(trigLabel(0, false, true)).assertEqual('sinh');
      expect(trigLabel(5, true, true)).assertEqual('coth⁻¹');
    });

    it('maps inequality and function menus', 0, () => {
      expect(ineqLabel(0)).assertEqual('<');
      expect(ineqLabel(3)).assertEqual('≥');
      expect(ineqLabel(4)).assertEqual('>');
      expect(funcLabel(0)).assertEqual('|x|');
      expect(funcLabel(2)).assertEqual('⌈x⌉');
      expect(funcToken('|x|')).assertEqual('abs(');
      expect(funcToken('⌊x⌋')).assertEqual('floor(');
      expect(funcToken('⌈x⌉')).assertEqual('ceil(');
    });

    it('maps display labels to engine tokens', 0, () => {
      expect(tokenFor('x²')).assertEqual('^2');
      expect(tokenFor('√')).assertEqual('sqrt(');
      expect(tokenFor('×')).assertEqual('*');
      expect(tokenFor('÷')).assertEqual('/');
      expect(tokenFor('7')).assertEqual('7');
    });

    it('switches labels and tokens when 2nd is active', 0, () => {
      expect(keyboardDisplayLabel('x²', false)).assertEqual('x²');
      expect(keyboardDisplayLabel('x²', true)).assertEqual('x³');
      expect(keyboardDisplayLabel('ln', true)).assertEqual('eˣ');
      expect(keyboardDisplayLabel('7', true)).assertEqual('7');

      expect(keyboardTokenFor('x²', false)).assertEqual('^2');
      expect(keyboardTokenFor('x²', true)).assertEqual('^3');
      expect(keyboardTokenFor('√', true)).assertEqual('^(1/3)');
      expect(keyboardTokenFor('ln', true)).assertEqual('exp(');
      expect(keyboardTokenFor('7', true)).assertEqual('7');
    });
  });
}
