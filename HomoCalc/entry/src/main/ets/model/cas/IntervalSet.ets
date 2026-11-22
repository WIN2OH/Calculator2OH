/**
 * 实数区间与区间并集（CAS 的定义域/值域/单调区间基础）。
 *
 * - Interval 表示一个非空区间；端点可为 ±Infinity，开闭独立；
 *   仅当 low == high 且双闭时表示单点。
 * - IntervalSet 表示若干不相交区间的并集，构造时自动排序、合并，
 *   提供并/交/补运算。对应计划 docs/cas-port-plan.md M0-4。
 */

/** 端点文本：无穷用数学符号，其余按 JS 默认数字文本 */
function formatBound(value: number): string {
  if (value === Number.NEGATIVE_INFINITY) {
    return '−∞';
  }
  if (value === Number.POSITIVE_INFINITY) {
    return '∞';
  }
  return value.toString();
}

function cloneInterval(source: Interval): Interval {
  return new Interval(source.low, source.high, source.lowClosed, source.highClosed);
}

/** 尝试加入区间；空区间（开开且相等等）直接忽略 */
function tryPush(target: Interval[], low: number, high: number, lowClosed: boolean, highClosed: boolean): void {
  if (isNaN(low) || isNaN(high)) {
    return;
  }
  if (low < high || (low === high && lowClosed && highClosed)) {
    target.push(new Interval(low, high, lowClosed, highClosed));
  }
}

/** 排序并合并重叠/相接区间 */
function normalize(input: Interval[]): Interval[] {
  const sorted: Interval[] = input.slice();
  sorted.sort((left: Interval, right: Interval) => {
    if (left.low !== right.low) {
      return left.low < right.low ? -1 : 1;
    }
    if (left.high !== right.high) {
      return left.high < right.high ? -1 : 1;
    }
    return 0;
  });
  const result: Interval[] = [];
  for (let i = 0; i < sorted.length; i++) {
    const current: Interval = sorted[i];
    if (result.length === 0) {
      result.push(cloneInterval(current));
      continue;
    }
    const last: Interval = result[result.length - 1];
    const touches: boolean = current.low < last.high ||
      (current.low === last.high && (last.highClosed || current.lowClosed));
    if (!touches) {
      result.push(cloneInterval(current));
      continue;
    }
    if (current.high > last.high) {
      last.high = current.high;
      last.highClosed = current.highClosed;
    } else if (current.high === last.high) {
      last.highClosed = last.highClosed || current.highClosed;
    }
  }
  return result;
}

export class Interval {
  low: number;
  high: number;
  lowClosed: boolean;
  highClosed: boolean;

  constructor(low: number, high: number, lowClosed: boolean, highClosed: boolean) {
    if (isNaN(low) || isNaN(high)) {
      throw new Error('Interval: bounds must not be NaN');
    }
    if (!(low < high || (low === high && lowClosed && highClosed))) {
      throw new Error('Interval: empty or inverted bounds');
    }
    this.low = low;
    this.high = high;
    this.lowClosed = lowClosed;
    this.highClosed = highClosed;
  }

  contains(value: number): boolean {
    if (isNaN(value)) {
      return false;
    }
    if (value < this.low || value > this.high) {
      return false;
    }
    if (value === this.low && !this.lowClosed) {
      return false;
    }
    if (value === this.high && !this.highClosed) {
      return false;
    }
    return true;
  }

  isPoint(): boolean {
    return this.low === this.high;
  }

  toString(): string {
    const leftBracket: string = this.lowClosed ? '[' : '(';
    const rightBracket: string = this.highClosed ? ']' : ')';
    return leftBracket + formatBound(this.low) + ', ' + formatBound(this.high) + rightBracket;
  }
}

export class IntervalSet {
  private intervals: Interval[];

  constructor(intervals: Interval[]) {
    this.intervals = normalize(intervals);
  }

  static empty(): IntervalSet {
    return new IntervalSet([]);
  }

  /** 全集 (−∞, ∞) */
  static all(): IntervalSet {
    return new IntervalSet([new Interval(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY, false, false)]);
  }

  static point(value: number): IntervalSet {
    return new IntervalSet([new Interval(value, value, true, true)]);
  }

  static closed(low: number, high: number): IntervalSet {
    return new IntervalSet([new Interval(low, high, true, true)]);
  }

  static open(low: number, high: number): IntervalSet {
    return new IntervalSet([new Interval(low, high, false, false)]);
  }

  /** 返回内部区间的副本，供渲染/断言使用 */
  getIntervals(): Interval[] {
    return this.intervals.slice();
  }

  intervalCount(): number {
    return this.intervals.length;
  }

  isEmpty(): boolean {
    return this.intervals.length === 0;
  }

  isAll(): boolean {
    if (this.intervals.length !== 1) {
      return false;
    }
    const only: Interval = this.intervals[0];
    return only.low === Number.NEGATIVE_INFINITY
      && only.high === Number.POSITIVE_INFINITY
      && !only.lowClosed
      && !only.highClosed;
  }

  contains(value: number): boolean {
    for (let i = 0; i < this.intervals.length; i++) {
      if (this.intervals[i].contains(value)) {
        return true;
      }
    }
    return false;
  }

  union(other: IntervalSet): IntervalSet {
    return new IntervalSet(this.intervals.concat(other.intervals));
  }

  intersect(other: IntervalSet): IntervalSet {
    const left: Interval[] = this.intervals;
    const right: Interval[] = other.intervals;
    const result: Interval[] = [];
    let i: number = 0;
    let j: number = 0;
    while (i < left.length && j < right.length) {
      const a: Interval = left[i];
      const b: Interval = right[j];
      const low: number = a.low > b.low ? a.low : b.low;
      const lowClosed: boolean = a.low === b.low
        ? (a.lowClosed && b.lowClosed)
        : (a.low > b.low ? a.lowClosed : b.lowClosed);
      const high: number = a.high < b.high ? a.high : b.high;
      const highClosed: boolean = a.high === b.high
        ? (a.highClosed && b.highClosed)
        : (a.high < b.high ? a.highClosed : b.highClosed);
      tryPush(result, low, high, lowClosed, highClosed);
      if (a.high < b.high) {
        i++;
      } else if (b.high < a.high) {
        j++;
      } else {
        i++;
        j++;
      }
    }
    return new IntervalSet(result);
  }

  /** 相对实数集的补集 */
  complement(): IntervalSet {
    const result: Interval[] = [];
    let low: number = Number.NEGATIVE_INFINITY;
    let lowClosed: boolean = false;
    for (let i = 0; i < this.intervals.length; i++) {
      const current: Interval = this.intervals[i];
      tryPush(result, low, current.low, lowClosed, !current.lowClosed);
      low = current.high;
      lowClosed = !current.highClosed;
    }
    tryPush(result, low, Number.POSITIVE_INFINITY, lowClosed, false);
    return new IntervalSet(result);
  }

  equals(other: IntervalSet): boolean {
    if (this.intervals.length !== other.intervals.length) {
      return false;
    }
    for (let i = 0; i < this.intervals.length; i++) {
      const a: Interval = this.intervals[i];
      const b: Interval = other.intervals[i];
      if (a.low !== b.low || a.high !== b.high
        || a.lowClosed !== b.lowClosed || a.highClosed !== b.highClosed) {
        return false;
      }
    }
    return true;
  }

  toString(): string {
    if (this.intervals.length === 0) {
      return '∅';
    }
    if (this.isAll()) {
      return 'ℝ';
    }
    const parts: string[] = [];
    for (let i = 0; i < this.intervals.length; i++) {
      parts.push(this.intervals[i].toString());
    }
    return parts.join(' ∪ ');
  }
}
