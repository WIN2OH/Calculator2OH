/**
 * 反三角、双曲与反双曲函数的解析式分析。
 *
 * 覆盖 asin/acos/atan/asec/acsc/acot、sinh/cosh/tanh/sech/csch/coth、
 * asinh/acosh/atanh/asech/acsch/acoth（裸 x）；定义域、值域、零点、极值、
 * 拐点、渐近线、奇偶性与单调区间均按原版条目给出精确文本。
 * 带参数的形式（x+c、kx 等）仍回退数值分析。
 */

import { ExprNode, FunctionNode } from './Ast';
import { Rational } from './Rational';
import { AffineParameter, parseAffine } from './AffineParameter';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisPoint,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

class InverseDefinition {
  domain: IntervalSet = IntervalSet.all();
  range: IntervalSet = IntervalSet.all();
  parity: string = PARITY_NEITHER;
  domainText: string = 'x ∈ ℝ';
  rangeText: string = '';
  xText: string[] = [];
  yText: string[] = [];
  minText: string[] = [];
  maxText: string[] = [];
  inflectionText: string[] = [];
  verticalText: string[] = [];
  horizontalText: string[] = [];
  rows: AnalysisGridRow[] = [];
  yValue: number | null = null;
  verticalValues: number[] = [];
  horizontalValues: number[] = [];
}

function row(interval: string, direction: string): AnalysisGridRow {
  return new AnalysisGridRow(interval, direction);
}

/** 平移所需的数值形状（文本仍由 InverseDefinition 提供） */
class InverseNumeric {
  zeros: number[] = [];
  minima: AnalysisPoint[] = [];
  maxima: AnalysisPoint[] = [];
  inflections: AnalysisPoint[] = [];
  monotone: MonotoneIntervalData[] = [];
}

function point(x: number, y: number): AnalysisPoint {
  return new AnalysisPoint(x, y);
}

function interval(low: number, high: number, direction: string): MonotoneIntervalData {
  return new MonotoneIntervalData(low, high, direction);
}

function numericDefinition(name: string): InverseNumeric | null {
  const n: InverseNumeric = new InverseNumeric();
  if (name === 'asin') {
    n.zeros = [0];
    n.minima = [point(-1, -Math.PI / 2)];
    n.maxima = [point(1, Math.PI / 2)];
    n.inflections = [point(0, 0)];
    n.monotone = [interval(-1, 1, MONOTONE_INCREASING)];
    return n;
  }
  if (name === 'acos') {
    n.zeros = [1];
    n.minima = [point(1, 0)];
    n.maxima = [point(-1, Math.PI)];
    n.inflections = [point(0, Math.PI / 2)];
    n.monotone = [interval(-1, 1, MONOTONE_DECREASING)];
    return n;
  }
  if (name === 'atan') {
    n.zeros = [0];
    n.inflections = [point(0, 0)];
    n.monotone = [interval(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_INCREASING)];
    return n;
  }
  if (name === 'acot') {
    n.inflections = [point(0, Math.PI / 2)];
    n.monotone = [interval(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_DECREASING)];
    return n;
  }
  if (name === 'asec') {
    n.zeros = [1];
    n.minima = [point(1, 0)];
    n.maxima = [point(-1, Math.PI)];
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, -1, MONOTONE_INCREASING),
      interval(1, Number.POSITIVE_INFINITY, MONOTONE_INCREASING),
    ];
    return n;
  }
  if (name === 'acsc') {
    n.minima = [point(1, Math.PI / 2)];
    n.maxima = [point(-1, -Math.PI / 2)];
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, -1, MONOTONE_DECREASING),
      interval(1, Number.POSITIVE_INFINITY, MONOTONE_DECREASING),
    ];
    return n;
  }
  if (name === 'sinh' || name === 'tanh' || name === 'asinh') {
    n.zeros = [0];
    n.inflections = [point(0, 0)];
    n.monotone = [interval(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_INCREASING)];
    return n;
  }
  if (name === 'cosh') {
    n.minima = [point(0, 1)];
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, 0, MONOTONE_DECREASING),
      interval(0, Number.POSITIVE_INFINITY, MONOTONE_INCREASING),
    ];
    return n;
  }
  if (name === 'coth' || name === 'csch' || name === 'acsch') {
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, 0, MONOTONE_DECREASING),
      interval(0, Number.POSITIVE_INFINITY, MONOTONE_DECREASING),
    ];
    return n;
  }
  if (name === 'sech') {
    n.maxima = [point(0, 1)];
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, 0, MONOTONE_INCREASING),
      interval(0, Number.POSITIVE_INFINITY, MONOTONE_DECREASING),
    ];
    return n;
  }
  if (name === 'acosh') {
    n.zeros = [1];
    n.minima = [point(1, 0)];
    n.monotone = [interval(1, Number.POSITIVE_INFINITY, MONOTONE_INCREASING)];
    return n;
  }
  if (name === 'atanh') {
    n.zeros = [0];
    n.inflections = [point(0, 0)];
    n.monotone = [interval(-1, 1, MONOTONE_INCREASING)];
    return n;
  }
  if (name === 'acoth') {
    n.monotone = [
      interval(Number.NEGATIVE_INFINITY, -1, MONOTONE_DECREASING),
      interval(1, Number.POSITIVE_INFINITY, MONOTONE_DECREASING),
    ];
    return n;
  }
  if (name === 'asech') {
    n.zeros = [1];
    n.minima = [point(1, 0)];
    n.monotone = [interval(0, 1, MONOTONE_DECREASING)];
    return n;
  }
  return null;
}

function definition(name: string): InverseDefinition | null {
  const d: InverseDefinition = new InverseDefinition();
  if (name === 'asin') {
    d.domain = IntervalSet.closed(-1, 1);
    d.range = IntervalSet.closed(-Math.PI / 2, Math.PI / 2);
    d.parity = PARITY_ODD;
    d.domainText = 'x ∈ [-1, 1]';
    d.rangeText = 'y ∈ [-π/2, π/2]';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.minText = ['(-1, −π/2)'];
    d.maxText = ['(1, π/2)'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-1, 1)', MONOTONE_INCREASING)];
    d.yValue = 0;
    return d;
  }
  if (name === 'acos') {
    d.domain = IntervalSet.closed(-1, 1);
    d.range = IntervalSet.closed(0, Math.PI);
    d.domainText = 'x ∈ [-1, 1]';
    d.rangeText = 'y ∈ [0, π]';
    d.xText = ['x = 1'];
    d.yText = ['y = π/2'];
    d.minText = ['(1, 0)'];
    d.maxText = ['(-1, π)'];
    d.inflectionText = ['(0, π/2)'];
    d.rows = [row('(-1, 1)', MONOTONE_DECREASING)];
    d.yValue = Math.PI / 2;
    return d;
  }
  if (name === 'atan') {
    d.range = IntervalSet.open(-Math.PI / 2, Math.PI / 2);
    d.parity = PARITY_ODD;
    d.rangeText = 'y ∈ (-π/2, π/2)';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-∞, ∞)', MONOTONE_INCREASING)];
    d.horizontalText = ['y = −π/2', 'y = π/2'];
    d.horizontalValues = [-Math.PI / 2, Math.PI / 2];
    d.yValue = 0;
    return d;
  }
  if (name === 'acot') {
    d.range = IntervalSet.open(0, Math.PI);
    d.rangeText = 'y ∈ (0, π)';
    d.domainText = 'x ∈ ℝ';
    d.yText = ['y = π/2'];
    d.inflectionText = ['(0, π/2)'];
    d.rows = [row('(-∞, ∞)', MONOTONE_DECREASING)];
    d.horizontalText = ['y = 0', 'y = π'];
    d.horizontalValues = [0, Math.PI];
    d.yValue = Math.PI / 2;
    return d;
  }
  if (name === 'asec' || name === 'acsc') {
    d.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, true),
      new Interval(1, Number.POSITIVE_INFINITY, true, false),
    ]);
    d.domainText = 'x ∈ (-∞, -1] ∪ [1, ∞)';
    d.parity = name === 'acsc' ? PARITY_ODD : PARITY_NEITHER;
    d.horizontalText = name === 'asec' ? ['y = π/2'] : ['y = 0'];
    d.horizontalValues = name === 'asec' ? [Math.PI / 2] : [0];
    d.rows = [
      row('(-∞, -1)', name === 'asec' ? MONOTONE_INCREASING : MONOTONE_DECREASING),
      row('(1, ∞)', name === 'asec' ? MONOTONE_INCREASING : MONOTONE_DECREASING),
    ];
    if (name === 'asec') {
      d.range = new IntervalSet([
        new Interval(0, Math.PI / 2, true, false),
        new Interval(Math.PI / 2, Math.PI, false, true),
      ]);
      d.rangeText = 'y ∈ [0, π/2) ∪ (π/2, π]';
      d.xText = ['x = 1'];
      d.minText = ['(1, 0)'];
      d.maxText = ['(-1, π)'];
    } else {
      d.range = new IntervalSet([
        new Interval(-Math.PI / 2, 0, true, false),
        new Interval(0, Math.PI / 2, false, true),
      ]);
      d.rangeText = 'y ∈ [-π/2, 0) ∪ (0, π/2]';
      d.minText = ['(1, π/2)'];
      d.maxText = ['(-1, −π/2)'];
    }
    return d;
  }
  if (name === 'sinh') {
    d.parity = PARITY_ODD;
    d.domainText = 'x ∈ ℝ';
    d.rangeText = 'y ∈ ℝ';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-∞, ∞)', MONOTONE_INCREASING)];
    d.yValue = 0;
    return d;
  }
  if (name === 'cosh') {
    d.range = new IntervalSet([new Interval(1, Number.POSITIVE_INFINITY, true, false)]);
    d.parity = PARITY_EVEN;
    d.domainText = 'x ∈ ℝ';
    d.rangeText = 'y ≥ 1';
    d.yText = ['y = 1'];
    d.minText = ['(0, 1)'];
    d.rows = [
      row('(-∞, 0)', MONOTONE_DECREASING),
      row('(0, ∞)', MONOTONE_INCREASING),
    ];
    d.yValue = 1;
    return d;
  }
  if (name === 'tanh') {
    d.range = IntervalSet.open(-1, 1);
    d.parity = PARITY_ODD;
    d.domainText = 'x ∈ ℝ';
    d.rangeText = 'y ∈ (-1, 1)';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-∞, ∞)', MONOTONE_INCREASING)];
    d.horizontalText = ['y = −1', 'y = 1'];
    d.horizontalValues = [-1, 1];
    d.yValue = 0;
    return d;
  }
  if (name === 'coth') {
    d.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, false),
      new Interval(1, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.parity = PARITY_ODD;
    d.domainText = 'x ≠ 0';
    d.rangeText = 'y ∈ (-∞, -1) ∪ (1, ∞)';
    d.rows = [
      row('(-∞, 0)', MONOTONE_DECREASING),
      row('(0, ∞)', MONOTONE_DECREASING),
    ];
    d.verticalText = ['x = 0'];
    d.verticalValues = [0];
    d.horizontalText = ['y = −1', 'y = 1'];
    d.horizontalValues = [-1, 1];
    return d;
  }
  if (name === 'sech') {
    d.range = new IntervalSet([new Interval(0, 1, false, true)]);
    d.parity = PARITY_EVEN;
    d.domainText = 'x ∈ ℝ';
    d.rangeText = 'y ∈ (0, 1]';
    d.yText = ['y = 1'];
    d.maxText = ['(0, 1)'];
    d.rows = [
      row('(-∞, 0)', MONOTONE_INCREASING),
      row('(0, ∞)', MONOTONE_DECREASING),
    ];
    d.horizontalText = ['y = 0'];
    d.horizontalValues = [0];
    d.yValue = 1;
    return d;
  }
  if (name === 'csch') {
    d.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.parity = PARITY_ODD;
    d.domainText = 'x ≠ 0';
    d.rangeText = 'y ∈ (-∞, 0) ∪ (0, ∞)';
    d.rows = [
      row('(-∞, 0)', MONOTONE_DECREASING),
      row('(0, ∞)', MONOTONE_DECREASING),
    ];
    d.verticalText = ['x = 0'];
    d.verticalValues = [0];
    d.horizontalText = ['y = 0'];
    d.horizontalValues = [0];
    return d;
  }
  if (name === 'asinh') {
    d.parity = PARITY_ODD;
    d.domainText = 'x ∈ ℝ';
    d.rangeText = 'y ∈ ℝ';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-∞, ∞)', MONOTONE_INCREASING)];
    d.yValue = 0;
    return d;
  }
  if (name === 'acosh') {
    d.domain = new IntervalSet([new Interval(1, Number.POSITIVE_INFINITY, true, false)]);
    d.range = new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, true, false)]);
    d.domainText = 'x ≥ 1';
    d.rangeText = 'y ≥ 0';
    d.xText = ['x = 1'];
    d.minText = ['(1, 0)'];
    d.rows = [row('(1, ∞)', MONOTONE_INCREASING)];
    return d;
  }
  if (name === 'atanh') {
    d.domain = IntervalSet.open(-1, 1);
    d.parity = PARITY_ODD;
    d.domainText = '-1 < x < 1';
    d.rangeText = 'y ∈ ℝ';
    d.xText = ['x = 0'];
    d.yText = ['y = 0'];
    d.inflectionText = ['(0, 0)'];
    d.rows = [row('(-1, 1)', MONOTONE_INCREASING)];
    d.verticalText = ['x = −1', 'x = 1'];
    d.verticalValues = [-1, 1];
    d.yValue = 0;
    return d;
  }
  if (name === 'acoth') {
    d.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, -1, false, false),
      new Interval(1, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.parity = PARITY_ODD;
    d.domainText = 'x ∈ (-∞, -1) ∪ (1, ∞)';
    d.rangeText = 'y ∈ (-∞, 0) ∪ (0, ∞)';
    d.rows = [
      row('(-∞, -1)', MONOTONE_DECREASING),
      row('(1, ∞)', MONOTONE_DECREASING),
    ];
    d.verticalText = ['x = −1', 'x = 1'];
    d.verticalValues = [-1, 1];
    d.horizontalText = ['y = 0'];
    d.horizontalValues = [0];
    return d;
  }
  if (name === 'asech') {
    d.domain = new IntervalSet([new Interval(0, 1, false, true)]);
    d.range = new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, true, false)]);
    d.domainText = 'x ∈ (0, 1]';
    d.rangeText = 'y ≥ 0';
    d.xText = ['x = 1'];
    d.minText = ['(1, 0)'];
    d.rows = [row('(0, 1)', MONOTONE_DECREASING)];
    d.verticalText = ['x = 0'];
    d.verticalValues = [0];
    return d;
  }
  if (name === 'acsch') {
    d.domain = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.range = new IntervalSet([
      new Interval(Number.NEGATIVE_INFINITY, 0, false, false),
      new Interval(0, Number.POSITIVE_INFINITY, false, false),
    ]);
    d.parity = PARITY_ODD;
    d.domainText = 'x ≠ 0';
    d.rangeText = 'y ∈ (-∞, 0) ∪ (0, ∞)';
    d.rows = [
      row('(-∞, 0)', MONOTONE_DECREASING),
      row('(0, ∞)', MONOTONE_DECREASING),
    ];
    d.verticalText = ['x = 0'];
    d.verticalValues = [0];
    d.horizontalText = ['y = 0'];
    d.horizontalValues = [0];
    return d;
  }
  return null;
}

function shiftDomain(domain: IntervalSet, shift: number): IntervalSet {
  const intervals: Interval[] = domain.getIntervals();
  const shifted: Interval[] = [];
  for (let i = 0; i < intervals.length; i++) {
    const intervalValue: Interval = intervals[i];
    shifted.push(new Interval(intervalValue.low - shift, intervalValue.high - shift,
      intervalValue.lowClosed, intervalValue.highClosed));
  }
  return new IntervalSet(shifted);
}

function shiftPoints(points: AnalysisPoint[], shift: number): AnalysisPoint[] {
  const result: AnalysisPoint[] = [];
  for (let i = 0; i < points.length; i++) {
    result.push(new AnalysisPoint(points[i].x - shift, points[i].y));
  }
  return result;
}

function shiftRows(rows: MonotoneIntervalData[], shift: number): MonotoneIntervalData[] {
  const result: MonotoneIntervalData[] = [];
  for (let i = 0; i < rows.length; i++) {
    result.push(new MonotoneIntervalData(rows[i].low - shift, rows[i].high - shift,
      rows[i].direction));
  }
  return result;
}

/** 在自变量取 value 时求原函数值；定义域外返回 NaN */
function evaluateBase(name: string, value: number): number {
  if (name === 'asin') {
    return Math.abs(value) <= 1 ? Math.asin(value) : NaN;
  }
  if (name === 'acos') {
    return Math.abs(value) <= 1 ? Math.acos(value) : NaN;
  }
  if (name === 'atan') {
    return Math.atan(value);
  }
  if (name === 'acot') {
    return Math.PI / 2 - Math.atan(value);
  }
  if (name === 'asec') {
    return Math.abs(value) >= 1 ? Math.acos(1 / value) : NaN;
  }
  if (name === 'acsc') {
    return Math.abs(value) >= 1 ? Math.asin(1 / value) : NaN;
  }
  if (name === 'sinh') return Math.sinh(value);
  if (name === 'cosh') return Math.cosh(value);
  if (name === 'tanh') return Math.tanh(value);
  if (name === 'coth') return value === 0 ? NaN : 1 / Math.tanh(value);
  if (name === 'sech') return 1 / Math.cosh(value);
  if (name === 'csch') return value === 0 ? NaN : 1 / Math.sinh(value);
  if (name === 'asinh') return Math.asinh(value);
  if (name === 'acosh') return value >= 1 ? Math.acosh(value) : NaN;
  if (name === 'atanh') return Math.abs(value) < 1 ? Math.atanh(value) : NaN;
  if (name === 'acoth') return Math.abs(value) > 1 ? Math.atanh(1 / value) : NaN;
  if (name === 'asech') return value > 0 && value <= 1 ? Math.acosh(1 / value) : NaN;
  if (name === 'acsch') return value === 0 ? NaN : Math.asinh(1 / value);
  return NaN;
}

/** x + c（c ≠ 0）的平移结果；文本由数值字段排版，值域沿用原精确文本 */
function buildShifted(name: string, d: InverseDefinition, shift: number): GraphAnalysisData | null {
  const numeric: InverseNumeric | null = numericDefinition(name);
  if (numeric === null) {
    return null;
  }
  const data: GraphAnalysisData = new GraphAnalysisData();
  data.domain = shiftDomain(d.domain, shift);
  data.range = d.range;
  data.parity = PARITY_NEITHER;
  data.xIntercepts = [];
  for (let i = 0; i < numeric.zeros.length; i++) {
    data.xIntercepts.push(numeric.zeros[i] - shift);
  }
  data.minima = shiftPoints(numeric.minima, shift);
  data.maxima = shiftPoints(numeric.maxima, shift);
  data.inflections = shiftPoints(numeric.inflections, shift);
  data.verticalAsymptotes = [];
  for (let i = 0; i < d.verticalValues.length; i++) {
    data.verticalAsymptotes.push(d.verticalValues[i] - shift);
  }
  data.horizontalAsymptotes = d.horizontalValues;
  data.obliqueAsymptotes = [];
  data.monotone = shiftRows(numeric.monotone, shift);
  data.monotoneStatus = MONOTONE_STATUS_OK;

  const y: number = evaluateBase(name, shift);
  if (d.domain.contains(shift) && isFinite(y)) {
    data.yIntercept = y;
  }

  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  overrides.range = d.rangeText;
  if (data.xIntercepts.length === 0) overrides.xIntercepts = [];
  if (data.yIntercept === null) overrides.yIntercepts = [];
  if (data.minima.length === 0) overrides.minima = [];
  if (data.maxima.length === 0) overrides.maxima = [];
  if (data.inflections.length === 0) overrides.inflections = [];
  if (data.verticalAsymptotes.length === 0) overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = d.horizontalText;
  overrides.obliqueAsymptotes = [];
  data.overrides = overrides;
  return data;
}

/** k·x + c（k ≠ 1）的缩放/平移结果；文本由数值字段排版，值域沿用原精确文本 */
function buildAffine(name: string, d: InverseDefinition, parameter: AffineParameter): GraphAnalysisData | null {
  const numeric: InverseNumeric | null = numericDefinition(name);
  const slope: number = parameter.slope.toNumber();
  const offset: number = parameter.offset.toNumber();
  if (numeric === null || slope === 0 || !isFinite(slope) || !isFinite(offset)) {
    return null;
  }
  const data: GraphAnalysisData = new GraphAnalysisData();
  const domainIntervals: Interval[] = [];
  const baseIntervals: Interval[] = d.domain.getIntervals();
  for (let i = 0; i < baseIntervals.length; i++) {
    const intervalValue: Interval = baseIntervals[i];
    const first: number = (intervalValue.low - offset) / slope;
    const second: number = (intervalValue.high - offset) / slope;
    if (slope > 0) {
      domainIntervals.push(new Interval(first, second,
        intervalValue.lowClosed, intervalValue.highClosed));
    } else {
      domainIntervals.push(new Interval(second, first,
        intervalValue.highClosed, intervalValue.lowClosed));
    }
  }
  data.domain = new IntervalSet(domainIntervals);
  data.range = d.range;
  data.parity = parameter.offset.isZero() ? d.parity : PARITY_NEITHER;
  data.xIntercepts = [];
  for (let i = 0; i < numeric.zeros.length; i++) {
    data.xIntercepts.push((numeric.zeros[i] - offset) / slope);
  }
  data.minima = affinePoints(numeric.minima, slope, offset);
  data.maxima = affinePoints(numeric.maxima, slope, offset);
  data.inflections = affinePoints(numeric.inflections, slope, offset);
  data.verticalAsymptotes = [];
  for (let i = 0; i < d.verticalValues.length; i++) {
    data.verticalAsymptotes.push((d.verticalValues[i] - offset) / slope);
  }
  data.horizontalAsymptotes = d.horizontalValues;
  data.obliqueAsymptotes = [];
  data.monotone = affineRows(numeric.monotone, slope, offset);
  data.monotoneStatus = MONOTONE_STATUS_OK;

  const y: number = evaluateBase(name, offset);
  if (d.domain.contains(offset) && isFinite(y)) {
    data.yIntercept = y;
  }

  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  overrides.range = d.rangeText;
  if (data.xIntercepts.length === 0) overrides.xIntercepts = [];
  if (data.yIntercept === null) overrides.yIntercepts = [];
  if (data.minima.length === 0) overrides.minima = [];
  if (data.maxima.length === 0) overrides.maxima = [];
  if (data.inflections.length === 0) overrides.inflections = [];
  if (data.verticalAsymptotes.length === 0) overrides.verticalAsymptotes = [];
  overrides.horizontalAsymptotes = d.horizontalText;
  overrides.obliqueAsymptotes = [];
  data.overrides = overrides;
  return data;
}

function affinePoints(points: AnalysisPoint[], slope: number, offset: number): AnalysisPoint[] {
  const result: AnalysisPoint[] = [];
  for (let i = 0; i < points.length; i++) {
    result.push(new AnalysisPoint((points[i].x - offset) / slope, points[i].y));
  }
  return result;
}

function flipDirection(direction: string): string {
  if (direction === MONOTONE_INCREASING) {
    return MONOTONE_DECREASING;
  }
  if (direction === MONOTONE_DECREASING) {
    return MONOTONE_INCREASING;
  }
  return direction;
}

function affineRows(rows: MonotoneIntervalData[], slope: number, offset: number): MonotoneIntervalData[] {
  const result: MonotoneIntervalData[] = [];
  for (let i = 0; i < rows.length; i++) {
    const first: number = (rows[i].low - offset) / slope;
    const second: number = (rows[i].high - offset) / slope;
    if (slope > 0) {
      result.push(new MonotoneIntervalData(first, second, rows[i].direction));
    } else {
      result.push(new MonotoneIntervalData(second, first, flipDirection(rows[i].direction)));
    }
  }
  result.sort((left: MonotoneIntervalData, right: MonotoneIntervalData) => left.low - right.low);
  return result;
}

/** 反三角/双曲/反双曲的解析分析；支持裸 x、x + c 与 k·x + c */
export function analyzeInverse(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const parameter: AffineParameter | null = parseAffine(node.argument);
  if (parameter === null) {
    return null;
  }
  const d: InverseDefinition | null = definition(node.name);
  if (d === null) {
    return null;
  }
  if (parameter.slope.compare(Rational.one()) !== 0) {
    return buildAffine(node.name, d, parameter);
  }
  if (!parameter.offset.isZero()) {
    return buildShifted(node.name, d, parameter.offset.toNumber());
  }
  const data: GraphAnalysisData = new GraphAnalysisData();
  data.domain = d.domain;
  data.range = d.range;
  data.parity = d.parity;
  data.xIntercepts = [];
  data.yIntercept = d.yValue;
  data.minima = [];
  data.maxima = [];
  data.inflections = [];
  data.verticalAsymptotes = d.verticalValues;
  data.horizontalAsymptotes = d.horizontalText.length > 0 ? d.horizontalValues : [];
  data.obliqueAsymptotes = [];
  data.monotoneStatus = MONOTONE_STATUS_OK;

  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  overrides.domain = d.domainText;
  overrides.range = d.rangeText;
  overrides.xIntercepts = d.xText;
  overrides.yIntercepts = d.yText;
  overrides.minima = d.minText;
  overrides.maxima = d.maxText;
  overrides.inflections = d.inflectionText;
  overrides.verticalAsymptotes = d.verticalText;
  overrides.horizontalAsymptotes = d.horizontalText;
  overrides.obliqueAsymptotes = [];
  overrides.monotoneRows = d.rows;
  data.overrides = overrides;
  return data;
}
