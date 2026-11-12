export interface DateDiffResult {
  years: number;
  months: number;
  weeks: number;
  days: number;
  totalDays: number;
  sameDates: boolean;
  display: string;
}

export interface DateOffsetResult {
  yearOffset: number;
  monthOffset: number;
  dayOffset: number;
  isAdd: boolean;
  resultDate: Date | null;
  display: string;
  outOfBound: boolean;
}

function startOfDay(date: Date): Date {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

function daysInMonth(year: number, month: number): number {
  return new Date(year, month + 1, 0).getDate();
}

function clampDay(year: number, month: number, day: number): number {
  return Math.min(day, daysInMonth(year, month));
}

// Add years then months then days using calendar arithmetic.
// Adding years: keep month, clamp day to target year-month length (Feb 29 -> Feb 28 in non-leap).
// Adding months: clamp day similarly.
function addYearsMonthsDays(start: Date, years: number, months: number, days: number): Date {
  const y0 = start.getFullYear();
  const m0 = start.getMonth();
  const d0 = start.getDate();
  const afterYears = new Date(y0 + years, m0, clampDay(y0 + years, m0, d0));
  const y1 = afterYears.getFullYear();
  const m1 = afterYears.getMonth() + months;
  const targetYear = y1 + Math.floor(m1 / 12);
  const targetMonth = ((m1 % 12) + 12) % 12;
  const afterMonths = new Date(targetYear, targetMonth, clampDay(targetYear, targetMonth, afterYears.getDate()));
  return new Date(afterMonths.getFullYear(), afterMonths.getMonth(), afterMonths.getDate() + days);
}

// Subtract in smaller-units-first order: days -> months -> years (per source comment).
function subtractDaysMonthsYears(start: Date, years: number, months: number, days: number): Date {
  const afterDays = new Date(start.getFullYear(), start.getMonth(), start.getDate() - days);
  const y1 = afterDays.getFullYear();
  const m1 = afterDays.getMonth() - months;
  const targetYear = y1 + Math.floor(m1 / 12);
  const targetMonth = ((m1 % 12) + 12) % 12;
  const afterMonths = new Date(targetYear, targetMonth, clampDay(targetYear, targetMonth, afterDays.getDate()));
  const y2 = afterMonths.getFullYear() - years;
  const m2 = afterMonths.getMonth();
  return new Date(y2, m2, clampDay(y2, m2, afterMonths.getDate()));
}

export class DateCalcEngine {
  // Difference mode state
  private fromDate: Date = startOfDay(new Date());
  private toDate: Date = startOfDay(new Date());

  // Offset mode state
  private offsetFromDate: Date = startOfDay(new Date());
  private yearOffsetValue: number = 0;
  private monthOffsetValue: number = 0;
  private dayOffsetValue: number = 0;
  private isAddValue: boolean = true;

  getDiffResult(): DateDiffResult {
    const a = startOfDay(this.fromDate);
    const b = startOfDay(this.toDate);
    const sameDates = a.getTime() === b.getTime();
    const startDate = a <= b ? a : b;
    const endDate = a <= b ? b : a;

    let years = 0;
    let cursor = new Date(startDate.getTime());
    // years
    while (true) {
      const candidate = addYearsMonthsDays(cursor, 1, 0, 0);
      if (candidate <= endDate) {
        cursor = candidate;
        years += 1;
      } else {
        break;
      }
    }
    // months
    let months = 0;
    while (true) {
      const candidate = addYearsMonthsDays(cursor, 0, 1, 0);
      if (candidate <= endDate) {
        cursor = candidate;
        months += 1;
      } else {
        break;
      }
    }
    // remaining days
    const msPerDay = 86400000;
    let remainingDays = Math.round((endDate.getTime() - cursor.getTime()) / msPerDay);
    const weeks = Math.floor(remainingDays / 7);
    const days = remainingDays - weeks * 7;

    const totalDays = Math.round((endDate.getTime() - startDate.getTime()) / msPerDay);

    const parts: string[] = [];
    if (years > 0) parts.push(`${years} 年`);
    if (months > 0) parts.push(`${months} 月`);
    if (weeks > 0) parts.push(`${weeks} 周`);
    if (days > 0) parts.push(`${days} 天`);
    const display = sameDates ? '相同日期' : (parts.length > 0 ? parts.join(', ') : '0 天');

    return { years, months, weeks, days, totalDays, sameDates, display };
  }

  getOffsetResult(): DateOffsetResult {
    const start = startOfDay(this.offsetFromDate);
    let result: Date;
    if (this.isAddValue) {
      result = addYearsMonthsDays(start, this.yearOffsetValue, this.monthOffsetValue, this.dayOffsetValue);
    } else {
      result = subtractDaysMonthsYears(start, this.yearOffsetValue, this.monthOffsetValue, this.dayOffsetValue);
    }
    const year = result.getFullYear();
    const outOfBound = year < 1 || year > 9999;
    const display = outOfBound ? '日期越界' : this.formatLongDate(result);
    return {
      yearOffset: this.yearOffsetValue,
      monthOffset: this.monthOffsetValue,
      dayOffset: this.dayOffsetValue,
      isAdd: this.isAddValue,
      resultDate: outOfBound ? null : result,
      display,
      outOfBound,
    };
  }

  setFromDate(date: Date): void {
    this.fromDate = startOfDay(date);
  }

  setToDate(date: Date): void {
    this.toDate = startOfDay(date);
  }

  setOffsetFromDate(date: Date): void {
    this.offsetFromDate = startOfDay(date);
  }

  setYearOffset(value: number): void {
    this.yearOffsetValue = Math.max(0, Math.min(999, value));
  }

  setMonthOffset(value: number): void {
    this.monthOffsetValue = Math.max(0, Math.min(999, value));
  }

  setDayOffset(value: number): void {
    this.dayOffsetValue = Math.max(0, Math.min(999, value));
  }

  setAddDirection(isAdd: boolean): void {
    this.isAddValue = isAdd;
  }

  formatLongDate(date: Date): string {
    const y = date.getFullYear();
    const m = date.getMonth() + 1;
    const d = date.getDate();
    const weekDays = ['日', '一', '二', '三', '四', '五', '六'];
    const weekday = weekDays[date.getDay()];
    return `${y}年${m}月${d}日 星期${weekday}`;
  }

  // Calendar-accurate difference between two dates (years/months/weeks/days).
  // Exposed for direct testing without mutating engine state.
  diffBetween(from: Date, to: Date): DateDiffResult {
    this.fromDate = startOfDay(from);
    this.toDate = startOfDay(to);
    return this.getDiffResult();
  }
}
