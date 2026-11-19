import { describe, it, expect } from '@ohos/hypium';
import { DateCalcEngine } from '../main/ets/model/DateCalcEngine';

export default function dateCalcEngineTest() {
  describe('DateCalcEngine', () => {
    it('computes difference in days', 0, () => {
      const engine = new DateCalcEngine();
      const result = engine.diffBetween(new Date(2024, 0, 1), new Date(2024, 0, 31));
      expect(result.totalDays).assertEqual(30);
      expect(result.sameDates).assertFalse();
    });

    it('reports same dates', 0, () => {
      const engine = new DateCalcEngine();
      const result = engine.diffBetween(new Date(2024, 0, 1), new Date(2024, 0, 1));
      expect(result.sameDates).assertTrue();
    });

    it('computes difference across months', 0, () => {
      const engine = new DateCalcEngine();
      const result = engine.diffBetween(new Date(2024, 0, 1), new Date(2024, 1, 1));
      expect(result.months).assertEqual(1);
      expect(result.days).assertEqual(0);
      expect(result.totalDays).assertEqual(31);
    });

    it('computes difference across a year', 0, () => {
      const engine = new DateCalcEngine();
      const result = engine.diffBetween(new Date(2023, 0, 1), new Date(2024, 0, 1));
      expect(result.years).assertEqual(1);
      expect(result.totalDays).assertEqual(365);
    });

    it('handles reversed date order', 0, () => {
      const engine = new DateCalcEngine();
      const result = engine.diffBetween(new Date(2024, 5, 15), new Date(2024, 0, 1));
      expect(result.totalDays).assertEqual(166);
    });

    it('adds days to a date', 0, () => {
      const engine = new DateCalcEngine();
      engine.setOffsetFromDate(new Date(2024, 0, 1));
      engine.setDayOffset(30);
      engine.setAddDirection(true);
      const result = engine.getOffsetResult();
      expect(result.resultDate !== null).assertTrue();
      expect(result.resultDate!.getFullYear()).assertEqual(2024);
      expect(result.resultDate!.getMonth()).assertEqual(0);
      expect(result.resultDate!.getDate()).assertEqual(31);
    });

    it('adds a month with month-end clamping', 0, () => {
      const engine = new DateCalcEngine();
      engine.setOffsetFromDate(new Date(2024, 0, 31));
      engine.setMonthOffset(1);
      engine.setAddDirection(true);
      const result = engine.getOffsetResult();
      expect(result.resultDate !== null).assertTrue();
      expect(result.resultDate!.getFullYear()).assertEqual(2024);
      expect(result.resultDate!.getMonth()).assertEqual(1);
      expect(result.resultDate!.getDate()).assertEqual(29);
    });

    it('subtracts days from a date', 0, () => {
      const engine = new DateCalcEngine();
      engine.setOffsetFromDate(new Date(2024, 0, 31));
      engine.setDayOffset(1);
      engine.setAddDirection(false);
      const result = engine.getOffsetResult();
      expect(result.resultDate !== null).assertTrue();
      expect(result.resultDate!.getFullYear()).assertEqual(2024);
      expect(result.resultDate!.getMonth()).assertEqual(0);
      expect(result.resultDate!.getDate()).assertEqual(30);
    });

    it('subtracts a year from leap day', 0, () => {
      const engine = new DateCalcEngine();
      engine.setOffsetFromDate(new Date(2024, 1, 29));
      engine.setYearOffset(1);
      engine.setAddDirection(false);
      const result = engine.getOffsetResult();
      expect(result.resultDate !== null).assertTrue();
      expect(result.resultDate!.getFullYear()).assertEqual(2023);
      expect(result.resultDate!.getMonth()).assertEqual(1);
      expect(result.resultDate!.getDate()).assertEqual(28);
    });
  });
}
