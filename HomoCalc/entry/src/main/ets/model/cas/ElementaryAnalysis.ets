/**
 * 初等函数解析式分析（sqrt / ln / log / exp / abs）。
 *
 * 支持参数形式 x、x + c（c 为有理常数），给出精确的定义域、值域、零点、
 * 极值、渐近线、奇偶性与单调区间；更一般的参数形式仍回退数值分析。
 */

import { ExprNode, FunctionNode } from './Ast';
import { AffineParameter, parseAffine } from './AffineParameter';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisPoint,
  AnalysisTextOverrides,
  GraphAnalysisData,
  MonotoneIntervalData,
  PARITY_EVEN,
  PARITY_NEITHER,
  MONOTONE_INCREASING,
  MONOTONE_DECREASING,
  MONOTONE_STATUS_OK,
} from './Types';

function positiveHalfLine(closedAtZero: boolean): IntervalSet {
  return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, closedAtZero, false)]);
}

/** sqrt/ln/log/exp/abs 的参数形式分析；不匹配返回 null */
export function analyzeElementary(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  const name: string = node.name;
  if (name !== 'sqrt' && name !== 'ln' && name !== 'log' && name !== 'exp' && name !== 'abs') {
    return null;
  }
  const parameter: AffineParameter | null = parseAffine(node.argument);
  if (parameter === null) {
    return null;
  }
  const slope: number = parameter.slope.toNumber();
  const offset: number = parameter.offset.toNumber();
  if (slope === 0 || !isFinite(slope) || !isFinite(offset)) {
    return null;
  }
  const boundary: number = offset === 0 ? 0 : -offset / slope;
  const increasing: boolean = slope > 0;

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  if (name === 'sqrt') {
    data.domain = new IntervalSet(increasing
      ? [new Interval(boundary, Number.POSITIVE_INFINITY, true, false)]
      : [new Interval(Number.NEGATIVE_INFINITY, boundary, false, true)]);
    data.range = positiveHalfLine(true);
    data.xIntercepts = [boundary];
    data.minima = [new AnalysisPoint(boundary, 0)];
    data.parity = PARITY_NEITHER;
    if (offset >= 0) {
      data.yIntercept = Math.sqrt(offset);
    } else {
      overrides.yIntercepts = [];
    }
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(increasing ? boundary : Number.NEGATIVE_INFINITY,
      increasing ? Number.POSITIVE_INFINITY : boundary,
      increasing ? MONOTONE_INCREASING : MONOTONE_DECREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'ln' || name === 'log') {
    data.domain = new IntervalSet(increasing
      ? [new Interval(boundary, Number.POSITIVE_INFINITY, false, false)]
      : [new Interval(Number.NEGATIVE_INFINITY, boundary, false, false)]);
    data.range = IntervalSet.all();
    data.xIntercepts = [(1 - offset) / slope];
    data.verticalAsymptotes = [boundary];
    data.parity = PARITY_NEITHER;
    if (offset > 0) {
      data.yIntercept = name === 'log' ? Math.log10(offset) : Math.log(offset);
    } else {
      overrides.yIntercepts = [];
    }
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(increasing ? boundary : Number.NEGATIVE_INFINITY,
      increasing ? Number.POSITIVE_INFINITY : boundary,
      increasing ? MONOTONE_INCREASING : MONOTONE_DECREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'exp') {
    data.domain = IntervalSet.all();
    data.range = positiveHalfLine(false);
    data.yIntercept = Math.exp(offset);
    data.horizontalAsymptotes = [0];
    data.parity = PARITY_NEITHER;
    overrides.xIntercepts = [];
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      increasing ? MONOTONE_INCREASING : MONOTONE_DECREASING));
    data.monotone = rows;
    return data;
  }

  // abs
  data.domain = IntervalSet.all();
  data.range = positiveHalfLine(true);
  data.xIntercepts = [boundary];
  data.yIntercept = Math.abs(offset);
  data.minima = [new AnalysisPoint(boundary, 0)];
  data.parity = parameter.offset.isZero() ? PARITY_EVEN : PARITY_NEITHER;
  const rows: MonotoneIntervalData[] = [];
  rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, boundary, MONOTONE_DECREASING));
  rows.push(new MonotoneIntervalData(boundary, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
  data.monotone = rows;
  return data;
}
