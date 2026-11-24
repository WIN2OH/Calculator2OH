import { DateCalcEngine, DateDiffResult, DateOffsetResult } from '../DateCalcEngine';

/**
 * 日期计算模式控制器：持有 DateCalcEngine。
 * 差值与加减偏移的规则在引擎里，这里只提供模式语义的入口
 * （日期选择、偏移量设置、方向切换），Index 只投影两个结果快照。
 */
export class DateModeController {
  private engine: DateCalcEngine = new DateCalcEngine();

  setFromDate(date: Date): void {
    this.engine.setFromDate(date);
  }

  setToDate(date: Date): void {
    this.engine.setToDate(date);
  }

  setOffsetFromDate(date: Date): void {
    this.engine.setOffsetFromDate(date);
  }

  setYearOffset(value: number): void {
    this.engine.setYearOffset(value);
  }

  setMonthOffset(value: number): void {
    this.engine.setMonthOffset(value);
  }

  setDayOffset(value: number): void {
    this.engine.setDayOffset(value);
  }

  setAddDirection(isAdd: boolean): void {
    this.engine.setAddDirection(isAdd);
  }

  getDiffResult(): DateDiffResult {
    return this.engine.getDiffResult();
  }

  getOffsetResult(): DateOffsetResult {
    return this.engine.getOffsetResult();
  }
}
