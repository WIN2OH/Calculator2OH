import { DateModeController } from '../../model/modes/DateModeController';
import { DateCalcView } from '../DateCalcView';

/**
 * 日期计算模式面板（阶段 3C-2）：持有差值/偏移结果的渲染镜像。
 * 日期与偏移量由控制器（引擎）保存，切走再切回按快照恢复。
 */
@Component
export struct DatePane {
  controller: DateModeController = new DateModeController();

  @State dateCalcType: string = 'diff';
  @State dateFrom: Date = new Date();
  @State dateTo: Date = new Date();
  @State dateOffsetFrom: Date = new Date();
  @State dateYearOffset: number = 0;
  @State dateMonthOffset: number = 0;
  @State dateDayOffset: number = 0;
  @State dateIsAdd: boolean = true;
  @State dateDiffYears: number = 0;
  @State dateDiffMonths: number = 0;
  @State dateDiffWeeks: number = 0;
  @State dateDiffDays: number = 0;
  @State dateDiffTotalDays: number = 0;
  @State dateDiffSame: boolean = false;
  @State dateOffsetResultY: number = 0;
  @State dateOffsetResultM: number = 0;
  @State dateOffsetResultD: number = 0;
  @State dateOffsetOutOfBound: boolean = false;

  aboutToAppear(): void {
    this.syncFromController();
  }

  private syncFromController(): void {
    const diff = this.controller.getDiffResult();
    this.dateDiffYears = diff.years;
    this.dateDiffMonths = diff.months;
    this.dateDiffWeeks = diff.weeks;
    this.dateDiffDays = diff.days;
    this.dateDiffTotalDays = diff.totalDays;
    this.dateDiffSame = diff.sameDates;
    const offset = this.controller.getOffsetResult();
    this.dateOffsetOutOfBound = offset.outOfBound;
    if (offset.resultDate !== null) {
      this.dateOffsetResultY = offset.resultDate.getFullYear();
      this.dateOffsetResultM = offset.resultDate.getMonth() + 1;
      this.dateOffsetResultD = offset.resultDate.getDate();
    }
  }

  build() {
    DateCalcView({
      dateCalcType: this.dateCalcType,
      dateFrom: this.dateFrom,
      dateTo: this.dateTo,
      dateOffsetFrom: this.dateOffsetFrom,
      dateYearOffset: this.dateYearOffset,
      dateMonthOffset: this.dateMonthOffset,
      dateDayOffset: this.dateDayOffset,
      dateIsAdd: this.dateIsAdd,
      dateDiffYears: this.dateDiffYears,
      dateDiffMonths: this.dateDiffMonths,
      dateDiffWeeks: this.dateDiffWeeks,
      dateDiffDays: this.dateDiffDays,
      dateDiffSame: this.dateDiffSame,
      dateDiffTotalDays: this.dateDiffTotalDays,
      dateOffsetResultY: this.dateOffsetResultY,
      dateOffsetResultM: this.dateOffsetResultM,
      dateOffsetResultD: this.dateOffsetResultD,
      dateOffsetOutOfBound: this.dateOffsetOutOfBound,
      onSetCalcType: (type: string) => {
        if (this.dateCalcType !== type) {
          this.dateCalcType = type;
          this.syncFromController();
        }
      },
      onSetFrom: (d: Date) => {
        this.controller.setFromDate(d);
        this.dateFrom = d;
        this.syncFromController();
      },
      onSetTo: (d: Date) => {
        this.controller.setToDate(d);
        this.dateTo = d;
        this.syncFromController();
      },
      onSetOffsetFrom: (d: Date) => {
        this.controller.setOffsetFromDate(d);
        this.dateOffsetFrom = d;
        this.syncFromController();
      },
      onSetYearOffset: (v: number) => { this.controller.setYearOffset(v); this.syncFromController(); },
      onSetMonthOffset: (v: number) => { this.controller.setMonthOffset(v); this.syncFromController(); },
      onSetDayOffset: (v: number) => { this.controller.setDayOffset(v); this.syncFromController(); },
      onSetAdd: (isAdd: boolean) => {
        this.controller.setAddDirection(isAdd);
        this.dateIsAdd = isAdd;
        this.syncFromController();
      }
    }).layoutWeight(1)
  }
}