/**
 * 函数分析结果 → 面板条目。
 *
 * Provider 只输出语义数据（区间、点、奇偶性/单调性代码），本模块负责：
 *   - 数学文本格式化（数值、区间、点）；
 *   - 通过资源表取标题与空结果/状态文案；
 *   - 按原版 KeyGraphFeaturesPanel 的条目顺序组装 AnalysisItem。
 */

import resourceManager from '@ohos.resourceManager';
import { resStr } from '../utils/ResourceText';
import {
  AnalysisItem,
  AnalysisGridRow,
  GraphAnalysisData,
  AnalysisPoint,
  ObliqueAsymptoteLine,
  ANALYSIS_ERROR_COULD_NOT_PERFORM,
  ANALYSIS_ERROR_NOT_SUPPORTED,
  ANALYSIS_ERROR_VARIABLE_NOT_X,
  ANALYSIS_ERROR_TOO_COMPLEX,
  FEATURE_DOMAIN,
  FEATURE_RANGE,
  FEATURE_PARITY,
  FEATURE_PERIODICITY,
  FEATURE_ZEROS,
  FEATURE_Y_INTERCEPT,
  FEATURE_MINIMA,
  FEATURE_MAXIMA,
  FEATURE_INFLECTIONS,
  FEATURE_VERTICAL_ASYMPTOTES,
  FEATURE_HORIZONTAL_ASYMPTOTES,
  FEATURE_OBLIQUE_ASYMPTOTES,
  FEATURE_MONOTONE,
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  PARITY_ERROR,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_UNKNOWN,
} from '../model/cas/Types';
import { Interval, IntervalSet } from '../model/cas/IntervalSet';
import { formatApproximate } from '../model/cas/Format';

function text(mgr: resourceManager.ResourceManager, res: Resource): string {
  try {
    return resStr(mgr, res);
  } catch (error) {
    return '';
  }
}

/** 错误代码 → 本地化提示；未知代码回退“无法分析” */
export function presentAnalysisError(mgr: resourceManager.ResourceManager, errorCode: string): string {
  if (errorCode === ANALYSIS_ERROR_COULD_NOT_PERFORM) {
    return text(mgr, $r('app.string.graph_analysis_error_could_not_perform'));
  }
  if (errorCode === ANALYSIS_ERROR_NOT_SUPPORTED) {
    return text(mgr, $r('app.string.graph_analysis_error_not_supported'));
  }
  if (errorCode === ANALYSIS_ERROR_TOO_COMPLEX) {
    return text(mgr, $r('app.string.graph_analysis_error_too_complex'));
  }
  if (errorCode === ANALYSIS_ERROR_VARIABLE_NOT_X) {
    return text(mgr, $r('app.string.graph_analysis_error_variable_not_x'));
  }
  return text(mgr, $r('app.string.graph_analysis_error_could_not_perform'));
}

/** 位掩码 → 本地化特性名列表；无降级时返回空串 */
export function presentTooComplexNotice(mgr: resourceManager.ResourceManager, bits: number): string {
  if (bits === 0) {
    return '';
  }
  const names: string[] = [];
  if ((bits & FEATURE_DOMAIN) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_domain')));
  }
  if ((bits & FEATURE_RANGE) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_range')));
  }
  if ((bits & FEATURE_PARITY) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_parity')));
  }
  if ((bits & FEATURE_PERIODICITY) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_periodicity')));
  }
  if ((bits & FEATURE_ZEROS) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_x_intercept')));
  }
  if ((bits & FEATURE_Y_INTERCEPT) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_y_intercept')));
  }
  if ((bits & FEATURE_MINIMA) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_minimum')));
  }
  if ((bits & FEATURE_MAXIMA) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_maximum')));
  }
  if ((bits & FEATURE_INFLECTIONS) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_inflection')));
  }
  if ((bits & FEATURE_VERTICAL_ASYMPTOTES) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_vertical_asymptote')));
  }
  if ((bits & FEATURE_HORIZONTAL_ASYMPTOTES) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_horizontal_asymptote')));
  }
  if ((bits & FEATURE_OBLIQUE_ASYMPTOTES) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_oblique_asymptote')));
  }
  if ((bits & FEATURE_MONOTONE) !== 0) {
    names.push(text(mgr, $r('app.string.graph_analysis_monotonicity')));
  }
  return names.join(', ');
}

/** 采样值 → 6 位有效数字；小于 5e-5 的网格噪声吸附为 0（沿用旧面板行为） */
function formatNumber(value: number): string {
  if (!isFinite(value)) {
    return '';
  }
  if (Math.abs(value) < 0.00005) {
    return '0';
  }
  return formatApproximate(value);
}

function formatPoint(point: AnalysisPoint): string {
  return '(' + formatNumber(point.x) + ', ' + formatNumber(point.y) + ')';
}

function formatInterval(interval: Interval): string {
  if (interval.isPoint()) {
    return '{' + formatNumber(interval.low) + '}';
  }
  const lowText: string = interval.low === Number.NEGATIVE_INFINITY
    ? '−∞' : formatNumber(interval.low);
  const highText: string = interval.high === Number.POSITIVE_INFINITY
    ? '∞' : formatNumber(interval.high);
  const left: string = interval.lowClosed ? '[' : '(';
  const right: string = interval.highClosed ? ']' : ')';
  return left + lowText + ', ' + highText + right;
}

function formatIntervalSet(set: IntervalSet): string {
  const intervals: Interval[] = set.getIntervals();
  if (intervals.length === 0) {
    return '∅';
  }
  const parts: string[] = [];
  for (let i = 0; i < intervals.length; i++) {
    parts.push(formatInterval(intervals[i]));
  }
  return parts.join(' ∪ ');
}

/** 单条半直线 → 不等式文本；其它形状返回 null */
function formatHalfLine(variable: string, intervals: Interval[]): string | null {
  if (intervals.length !== 1) {
    return null;
  }
  const interval: Interval = intervals[0];
  if (interval.low === Number.NEGATIVE_INFINITY && interval.high !== Number.POSITIVE_INFINITY) {
    return variable + (interval.highClosed ? ' ≤ ' : ' < ') + formatNumber(interval.high);
  }
  if (interval.high === Number.POSITIVE_INFINITY && interval.low !== Number.NEGATIVE_INFINITY) {
    return variable + (interval.lowClosed ? ' ≥ ' : ' > ') + formatNumber(interval.low);
  }
  return null;
}

/** 定义域文本：全体实数、有限点排除（x ≠ …）、半直线不等式或区间并集 */
function formatDomain(set: IntervalSet): string {
  if (set.isAll()) {
    return 'x ∈ ℝ';
  }
  const halfLine: string | null = formatHalfLine('x', set.getIntervals());
  if (halfLine !== null) {
    return halfLine;
  }
  const excluded = set.complement();
  const intervals: Interval[] = excluded.getIntervals();
  let onlyPoints: boolean = intervals.length > 0;
  for (let i = 0; i < intervals.length; i++) {
    if (!intervals[i].isPoint()) {
      onlyPoints = false;
      break;
    }
  }
  if (onlyPoints) {
    const parts: string[] = [];
    for (let i = 0; i < intervals.length; i++) {
      parts.push(formatNumber(intervals[i].low));
    }
    return 'x ≠ ' + parts.join(', ');
  }
  return 'x ∈ ' + formatIntervalSet(set);
}

/** 值域文本：全体实数、有限点排除（y ≠ …）、半直线不等式或区间并集 */
function formatRange(set: IntervalSet): string {
  if (set.isAll()) {
    return 'y ∈ ℝ';
  }
  const halfLine: string | null = formatHalfLine('y', set.getIntervals());
  if (halfLine !== null) {
    return halfLine;
  }
  const excluded = set.complement();
  const intervals: Interval[] = excluded.getIntervals();
  let onlyPoints: boolean = intervals.length > 0;
  for (let i = 0; i < intervals.length; i++) {
    if (!intervals[i].isPoint()) {
      onlyPoints = false;
      break;
    }
  }
  if (onlyPoints) {
    const parts: string[] = [];
    for (let i = 0; i < intervals.length; i++) {
      parts.push(formatNumber(intervals[i].low));
    }
    return 'y ≠ ' + parts.join(', ');
  }
  return 'y ∈ ' + formatIntervalSet(set);
}

/** 单调区间沿用旧面板写法：始终圆括号，无穷写 ±∞ */
function formatMonotoneInterval(low: number, high: number): string {
  const lowText: string = low === Number.NEGATIVE_INFINITY ? '−∞' : formatNumber(low);
  const highText: string = high === Number.POSITIVE_INFINITY ? '∞' : formatNumber(high);
  return '(' + lowText + ', ' + highText + ')';
}

function formatOblique(line: ObliqueAsymptoteLine): string {
  if (Math.abs(line.slope) < 1e-12) {
    return 'y = ' + formatNumber(line.intercept);
  }
  const slopeText: string = formatNumber(line.slope) + 'x';
  if (Math.abs(line.intercept) < 1e-12) {
    return 'y = ' + slopeText;
  }
  if (line.intercept < 0) {
    return 'y = ' + slopeText + ' − ' + formatNumber(-line.intercept);
  }
  return 'y = ' + slopeText + ' + ' + formatNumber(line.intercept);
}

function buildItem(mgr: resourceManager.ResourceManager, titleRes: Resource,
  values: string[], noneRes: Resource): AnalysisItem {
  if (values.length > 0) {
    return new AnalysisItem(text(mgr, titleRes), values, []);
  }
  return new AnalysisItem(text(mgr, titleRes), [text(mgr, noneRes)], []);
}

function parityText(mgr: resourceManager.ResourceManager, parity: string): string {
  if (parity === PARITY_EVEN) {
    return text(mgr, $r('app.string.graph_analysis_parity_even'));
  }
  if (parity === PARITY_ODD) {
    return text(mgr, $r('app.string.graph_analysis_parity_odd'));
  }
  if (parity === PARITY_NEITHER) {
    return text(mgr, $r('app.string.graph_analysis_parity_neither'));
  }
  if (parity === PARITY_ERROR) {
    return text(mgr, $r('app.string.graph_analysis_parity_error'));
  }
  return text(mgr, $r('app.string.graph_analysis_parity_unknown'));
}

function directionText(mgr: resourceManager.ResourceManager, direction: string): string {
  if (direction === MONOTONE_INCREASING) {
    return text(mgr, $r('app.string.graph_analysis_monotonicity_increasing'));
  }
  if (direction === MONOTONE_DECREASING) {
    return text(mgr, $r('app.string.graph_analysis_monotonicity_decreasing'));
  }
  return text(mgr, $r('app.string.graph_analysis_monotonicity_constant'));
}

/** 原始分析数据 → 面板条目（顺序与文案对齐原版 KeyGraphFeaturesPanel） */
export function presentAnalysis(mgr: resourceManager.ResourceManager,
  data: GraphAnalysisData): AnalysisItem[] {
  const items: AnalysisItem[] = [];
  const overrides = data.overrides;

  let domain: string;
  if (overrides !== null && overrides.domain.length > 0) {
    domain = overrides.domain;
  } else if (data.domain === null) {
    domain = text(mgr, $r('app.string.graph_analysis_domain_none'));
  } else {
    domain = formatDomain(data.domain);
  }
  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_domain')), [domain], []));

  let range: string;
  if (overrides !== null && overrides.range.length > 0) {
    range = overrides.range;
  } else if (data.range === null) {
    range = text(mgr, $r('app.string.graph_analysis_range_none'));
  } else {
    range = formatRange(data.range);
  }
  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_range')), [range], []));

  const xValues: string[] = [];
  if (overrides !== null && overrides.xIntercepts !== null) {
    for (let i = 0; i < overrides.xIntercepts.length; i++) {
      xValues.push(overrides.xIntercepts[i]);
    }
  } else {
    for (let i = 0; i < data.xIntercepts.length; i++) {
      xValues.push('x = ' + formatNumber(data.xIntercepts[i]));
    }
  }
  if (xValues.length === 0 && overrides !== null) {
    xValues.push('∅');
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_x_intercept'), xValues,
    $r('app.string.graph_analysis_x_intercept_none')));

  const yValues: string[] = [];
  if (overrides !== null && overrides.yIntercepts !== null) {
    for (let i = 0; i < overrides.yIntercepts.length; i++) {
      yValues.push(overrides.yIntercepts[i]);
    }
  } else if (data.yIntercept !== null) {
    yValues.push('y = ' + formatNumber(data.yIntercept));
  }
  if (yValues.length === 0 && overrides !== null) {
    yValues.push('∅');
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_y_intercept'), yValues,
    $r('app.string.graph_analysis_y_intercept_none')));

  const minValues: string[] = [];
  if (overrides !== null && overrides.minima !== null) {
    for (let i = 0; i < overrides.minima.length; i++) {
      minValues.push(overrides.minima[i]);
    }
  } else {
    for (let i = 0; i < data.minima.length; i++) {
      minValues.push(formatPoint(data.minima[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_minimum'), minValues,
    $r('app.string.graph_analysis_minimum_none')));

  const maxValues: string[] = [];
  if (overrides !== null && overrides.maxima !== null) {
    for (let i = 0; i < overrides.maxima.length; i++) {
      maxValues.push(overrides.maxima[i]);
    }
  } else {
    for (let i = 0; i < data.maxima.length; i++) {
      maxValues.push(formatPoint(data.maxima[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_maximum'), maxValues,
    $r('app.string.graph_analysis_maximum_none')));

  const inflectionValues: string[] = [];
  if (overrides !== null && overrides.inflections !== null) {
    for (let i = 0; i < overrides.inflections.length; i++) {
      inflectionValues.push(overrides.inflections[i]);
    }
  } else {
    for (let i = 0; i < data.inflections.length; i++) {
      inflectionValues.push(formatPoint(data.inflections[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_inflection'), inflectionValues,
    $r('app.string.graph_analysis_inflection_none')));

  const verticalValues: string[] = [];
  if (overrides !== null && overrides.verticalAsymptotes !== null) {
    for (let i = 0; i < overrides.verticalAsymptotes.length; i++) {
      verticalValues.push(overrides.verticalAsymptotes[i]);
    }
  } else {
    for (let i = 0; i < data.verticalAsymptotes.length; i++) {
      verticalValues.push('x = ' + formatNumber(data.verticalAsymptotes[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_vertical_asymptote'), verticalValues,
    $r('app.string.graph_analysis_vertical_asymptote_none')));

  const horizontalValues: string[] = [];
  if (overrides !== null && overrides.horizontalAsymptotes !== null) {
    for (let i = 0; i < overrides.horizontalAsymptotes.length; i++) {
      horizontalValues.push(overrides.horizontalAsymptotes[i]);
    }
  } else if (data.horizontalAsymptotes !== null) {
    for (let i = 0; i < data.horizontalAsymptotes.length; i++) {
      horizontalValues.push('y = ' + formatNumber(data.horizontalAsymptotes[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_horizontal_asymptote'), horizontalValues,
    $r('app.string.graph_analysis_horizontal_asymptote_none')));

  const obliqueValues: string[] = [];
  if (overrides !== null && overrides.obliqueAsymptotes !== null) {
    for (let i = 0; i < overrides.obliqueAsymptotes.length; i++) {
      obliqueValues.push(overrides.obliqueAsymptotes[i]);
    }
  } else if (data.obliqueAsymptotes !== null) {
    for (let i = 0; i < data.obliqueAsymptotes.length; i++) {
      obliqueValues.push(formatOblique(data.obliqueAsymptotes[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_oblique_asymptote'), obliqueValues,
    $r('app.string.graph_analysis_oblique_asymptote_none')));

  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_parity')),
    [parityText(mgr, data.parity)], []));

  if (overrides !== null && overrides.periodicity.length > 0) {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_periodicity')),
      [overrides.periodicity], []));
  }

  let monotoneRows: AnalysisGridRow[] | null = null;
  if (overrides !== null && overrides.monotoneRows !== null && overrides.monotoneRows.length > 0) {
    const rows: AnalysisGridRow[] = [];
    for (let i = 0; i < overrides.monotoneRows.length; i++) {
      rows.push(new AnalysisGridRow(overrides.monotoneRows[i].interval,
        directionText(mgr, overrides.monotoneRows[i].direction)));
    }
    monotoneRows = rows;
  } else if (data.monotone.length > 0) {
    const rows: AnalysisGridRow[] = [];
    for (let i = 0; i < data.monotone.length; i++) {
      rows.push(new AnalysisGridRow(
        formatMonotoneInterval(data.monotone[i].low, data.monotone[i].high),
        directionText(mgr, data.monotone[i].direction)));
    }
    monotoneRows = rows;
  }
  if (monotoneRows !== null) {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')), [], monotoneRows));
  } else if (data.monotoneStatus === MONOTONE_STATUS_UNKNOWN) {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')),
      [text(mgr, $r('app.string.graph_analysis_monotonicity_unknown'))], []));
  } else {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')),
      [text(mgr, $r('app.string.graph_analysis_monotonicity_error'))], []));
  }

  return items;
}
