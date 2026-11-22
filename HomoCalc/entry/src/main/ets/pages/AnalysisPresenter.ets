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
  PARITY_EVEN,
  PARITY_ODD,
  PARITY_NEITHER,
  PARITY_ERROR,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_UNKNOWN,
} from '../model/cas/Types';
import { Interval, IntervalSet } from '../model/cas/IntervalSet';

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
  if (errorCode === ANALYSIS_ERROR_VARIABLE_NOT_X) {
    return text(mgr, $r('app.string.graph_analysis_error_could_not_perform'));
  }
  return text(mgr, $r('app.string.graph_analysis_error_could_not_perform'));
}

/** 最多 4 位小数并去掉尾零（与旧面板一致） */
function formatNumber(value: number): string {
  if (!isFinite(value)) {
    return '';
  }
  if (Math.abs(value) < 0.00005) {
    return '0';
  }
  let fixed: string = value.toFixed(4);
  if (fixed.indexOf('.') >= 0) {
    fixed = fixed.replace(/0+$/, '').replace(/\.$/, '');
  }
  return fixed === '-0' ? '0' : fixed;
}

function formatPoint(point: AnalysisPoint): string {
  return '(' + formatNumber(point.x) + ', ' + formatNumber(point.y) + ')';
}

function formatInterval(interval: Interval): string {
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
  const parts: string[] = [];
  for (let i = 0; i < intervals.length; i++) {
    parts.push(formatInterval(intervals[i]));
  }
  return parts.join(' ∪ ');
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

  let domain: string;
  if (data.domain === null) {
    domain = text(mgr, $r('app.string.graph_analysis_domain_none'));
  } else if (data.domain.isAll()) {
    domain = 'x ∈ ℝ';
  } else {
    domain = 'x ∈ ' + formatIntervalSet(data.domain);
  }
  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_domain')), [domain], []));

  let range: string;
  if (data.range === null) {
    range = text(mgr, $r('app.string.graph_analysis_range_none'));
  } else if (data.range.isAll()) {
    range = 'y ∈ ℝ';
  } else {
    range = 'y ∈ ' + formatIntervalSet(data.range);
  }
  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_range')), [range], []));

  const xValues: string[] = [];
  for (let i = 0; i < data.xIntercepts.length; i++) {
    xValues.push('x = ' + formatNumber(data.xIntercepts[i]));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_x_intercept'), xValues,
    $r('app.string.graph_analysis_x_intercept_none')));

  const yValues: string[] = [];
  if (data.yIntercept !== null) {
    yValues.push('y = ' + formatNumber(data.yIntercept));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_y_intercept'), yValues,
    $r('app.string.graph_analysis_y_intercept_none')));

  const minValues: string[] = [];
  for (let i = 0; i < data.minima.length; i++) {
    minValues.push(formatPoint(data.minima[i]));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_minimum'), minValues,
    $r('app.string.graph_analysis_minimum_none')));

  const maxValues: string[] = [];
  for (let i = 0; i < data.maxima.length; i++) {
    maxValues.push(formatPoint(data.maxima[i]));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_maximum'), maxValues,
    $r('app.string.graph_analysis_maximum_none')));

  const inflectionValues: string[] = [];
  for (let i = 0; i < data.inflections.length; i++) {
    inflectionValues.push(formatPoint(data.inflections[i]));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_inflection'), inflectionValues,
    $r('app.string.graph_analysis_inflection_none')));

  const verticalValues: string[] = [];
  for (let i = 0; i < data.verticalAsymptotes.length; i++) {
    verticalValues.push('x = ' + formatNumber(data.verticalAsymptotes[i]));
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_vertical_asymptote'), verticalValues,
    $r('app.string.graph_analysis_vertical_asymptote_none')));

  const horizontalValues: string[] = [];
  if (data.horizontalAsymptotes !== null) {
    for (let i = 0; i < data.horizontalAsymptotes.length; i++) {
      horizontalValues.push('y = ' + formatNumber(data.horizontalAsymptotes[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_horizontal_asymptote'), horizontalValues,
    $r('app.string.graph_analysis_horizontal_asymptote_none')));

  const obliqueValues: string[] = [];
  if (data.obliqueAsymptotes !== null) {
    for (let i = 0; i < data.obliqueAsymptotes.length; i++) {
      obliqueValues.push(formatOblique(data.obliqueAsymptotes[i]));
    }
  }
  items.push(buildItem(mgr, $r('app.string.graph_analysis_oblique_asymptote'), obliqueValues,
    $r('app.string.graph_analysis_oblique_asymptote_none')));

  items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_parity')),
    [parityText(mgr, data.parity)], []));

  if (data.monotone.length > 0) {
    const rows: AnalysisGridRow[] = [];
    for (let i = 0; i < data.monotone.length; i++) {
      rows.push(new AnalysisGridRow(
        formatMonotoneInterval(data.monotone[i].low, data.monotone[i].high),
        directionText(mgr, data.monotone[i].direction)));
    }
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')), [], rows));
  } else if (data.monotoneStatus === MONOTONE_STATUS_UNKNOWN) {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')),
      [text(mgr, $r('app.string.graph_analysis_monotonicity_unknown'))], []));
  } else {
    items.push(new AnalysisItem(text(mgr, $r('app.string.graph_analysis_monotonicity')),
      [text(mgr, $r('app.string.graph_analysis_monotonicity_error'))], []));
  }

  return items;
}
