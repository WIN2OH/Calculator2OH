import { describe, it, expect } from '@ohos/hypium';
import { UnitConverterEngine } from '../main/ets/model/UnitConverterEngine';

export default function unitConverterEngineTest() {
  describe('UnitConverterEngine', () => {
    it('converts length units', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('ft');
      engine.clearInput();
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('3.280839895');
    });

    it('converts kilometers to miles', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('km');
      engine.selectToUnit('mi');
      engine.clearInput();
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('0.6213711922');
    });

    it('converts temperature with affine offset', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('temperature');
      engine.selectFromUnit('c');
      engine.selectToUnit('f');
      engine.clearInput();
      engine.pressDigit('1');
      engine.pressDigit('0');
      engine.pressDigit('0');
      expect(engine.getSnapshot().output).assertEqual('212');
    });

    it('converts celsius to kelvin', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('temperature');
      engine.selectFromUnit('c');
      engine.selectToUnit('k');
      engine.clearInput();
      engine.pressDigit('0');
      expect(engine.getSnapshot().output).assertEqual('273.15');
    });

    it('converts weight kilograms to pounds', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('weight');
      engine.selectFromUnit('kg');
      engine.selectToUnit('lb');
      engine.clearInput();
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('2.2046226218');
    });

    it('handles decimal input', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('cm');
      engine.clearInput();
      engine.pressDigit('1');
      engine.pressDigit('.');
      engine.pressDigit('5');
      expect(engine.getSnapshot().output).assertEqual('150');
    });

    it('backspace removes last digit', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('cm');
      engine.clearInput();
      engine.pressDigit('1');
      engine.pressDigit('2');
      engine.backspace();
      expect(engine.getSnapshot().input).assertEqual('1');
      expect(engine.getSnapshot().output).assertEqual('100');
    });

    it('handles negative conversion and restores zero on backspace', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('temperature');
      engine.selectFromUnit('c');
      engine.selectToUnit('f');
      engine.pressDigit('1');
      engine.pressDigit('0');
      engine.negate();
      expect(engine.getSnapshot().input).assertEqual('-10');
      expect(engine.getSnapshot().output).assertEqual('14');
      engine.backspace();
      expect(engine.getSnapshot().input).assertEqual('-1');
      engine.backspace();
      expect(engine.getSnapshot().input).assertEqual('0');
      expect(engine.getSnapshot().output).assertEqual('32');
    });

    it('convertDirect computes length conversion', 0, () => {
      const engine = new UnitConverterEngine();
      const result = engine.convertDirect(1, 'km', 'm', 'length');
      expect(result).assertEqual(1000);
    });

    it('convertDirect computes temperature conversion', 0, () => {
      const engine = new UnitConverterEngine();
      const result = engine.convertDirect(100, 'c', 'f', 'temperature');
      expect(Math.round(result)).assertEqual(212);
    });

    it('keeps the active bottom value when the top unit changes', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('ft');
      engine.selectToUnit('cm');
      engine.clearInput();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('1');
      expect(engine.getSnapshot().input).assertEqual('0.032808399');
      // 底部为源：换上方单位只重算上方，底部数值不变
      engine.selectFromUnit('m');
      expect(engine.getSnapshot().output).assertEqual('1');
      expect(engine.getSnapshot().input).assertEqual('0.01');
    });

    it('keeps the active bottom value when the bottom unit changes', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('cm');
      engine.clearInput();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      expect(engine.getSnapshot().input).assertEqual('0.01');
      engine.selectToUnit('mm');
      expect(engine.getSnapshot().output).assertEqual('1');
      expect(engine.getSnapshot().input).assertEqual('0.001');
    });

    it('keeps the active top value when a unit changes', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('ft');
      engine.clearInput();
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('3.280839895');
      engine.selectToUnit('cm');
      expect(engine.getSnapshot().input).assertEqual('1');
      expect(engine.getSnapshot().output).assertEqual('100');
      engine.selectFromUnit('km');
      expect(engine.getSnapshot().input).assertEqual('1');
      expect(engine.getSnapshot().output).assertEqual('100000');
    });

    it('derives suggestions from the active side', 0, () => {
      const engine = new UnitConverterEngine();
      engine.selectCategory('length');
      engine.selectFromUnit('m');
      engine.selectToUnit('ft');
      engine.clearInput();
      engine.pressDigit('1');
      const fromSide = engine.getSnapshot().suggested.find((item) => item.key === 'cm');
      expect(fromSide !== undefined && fromSide.value === '100').assertTrue();
      engine.clearInput();
      engine.setActiveSide('to');
      engine.pressDigit('1');
      expect(engine.getSnapshot().output).assertEqual('1');
      const toSide = engine.getSnapshot().suggested.find((item) => item.key === 'cm');
      expect(toSide !== undefined && toSide.value === '30.48').assertTrue();
    });

    it('reports the active side in the snapshot', 0, () => {
      const engine = new UnitConverterEngine();
      expect(engine.getSnapshot().activeSide).assertEqual('from');
      engine.setActiveSide('to');
      expect(engine.getSnapshot().activeSide).assertEqual('to');
    });
  });
}
