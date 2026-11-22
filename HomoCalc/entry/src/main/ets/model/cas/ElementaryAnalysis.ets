/**
 * 初等函数解析式分析（sqrt / ln / log / exp / abs，裸 x 形式）。
 *
 * 给出精确的定义域、值域、零点、极值、渐近线、奇偶性与单调区间；
 * 更一般的参数形式仍回退数值分析。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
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

function bareFunction(node: ExprNode): FunctionNode | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  if (!(node.argument instanceof VariableNode) || node.argument.name !== 'x') {
    return null;
  }
  return node;
}

function positiveHalfLine(closedAtZero: boolean): IntervalSet {
  return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, closedAtZero, false)]);
}

/** 裸初等函数分析；不匹配返回 null */
export function analyzeElementary(node: ExprNode): GraphAnalysisData | null {
  const functionNode: FunctionNode | null = bareFunction(node);
  if (functionNode === null) {
    return null;
  }
  const name: string = functionNode.name;
  if (name !== 'sqrt' && name !== 'ln' && name !== 'log' && name !== 'exp' && name !== 'abs') {
    return null;
  }

  const data: GraphAnalysisData = new GraphAnalysisData();
  const overrides: AnalysisTextOverrides = new AnalysisTextOverrides();
  data.overrides = overrides;
  data.monotoneStatus = MONOTONE_STATUS_OK;

  if (name === 'sqrt') {
    data.domain = positiveHalfLine(true);
    data.range = positiveHalfLine(true);
    data.xIntercepts = [0];
    data.yIntercept = 0;
    data.minima = [new AnalysisPoint(0, 0)];
    data.parity = PARITY_NEITHER;
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(0, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'ln' || name === 'log') {
    data.domain = positiveHalfLine(false);
    data.range = IntervalSet.all();
    data.xIntercepts = [1];
    data.verticalAsymptotes = [0];
    data.parity = PARITY_NEITHER;
    overrides.yIntercepts = [];
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(0, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  if (name === 'exp') {
    data.domain = IntervalSet.all();
    data.range = positiveHalfLine(false);
    data.yIntercept = 1;
    data.horizontalAsymptotes = [0];
    data.parity = PARITY_NEITHER;
    overrides.xIntercepts = [];
    const rows: MonotoneIntervalData[] = [];
    rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_INCREASING));
    data.monotone = rows;
    return data;
  }

  // abs
  data.domain = IntervalSet.all();
  data.range = positiveHalfLine(true);
  data.xIntercepts = [0];
  data.yIntercept = 0;
  data.minima = [new AnalysisPoint(0, 0)];
  data.parity = PARITY_EVEN;
  const rows: MonotoneIntervalData[] = [];
  rows.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, 0, MONOTONE_DECREASING));
  rows.push(new MonotoneIntervalData(0, Number.POSITIVE_INFINITY, MONOTONE_INCREASING));
  data.monotone = rows;
  return data;
}
