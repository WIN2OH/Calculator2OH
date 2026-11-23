/**
 * 反三角、双曲与反双曲函数的解析式分析。
 *
 * 覆盖 asin/acos/atan/asec/acsc/acot、sinh/cosh/tanh/sech/csch/coth、
 * asinh/acosh/atanh/asech/acsch/acoth（裸 x）；定义域、值域、零点、极值、
 * 拐点、渐近线、奇偶性与单调区间均按原版条目给出精确文本。
 * 带参数的形式（x+c、kx 等）仍回退数值分析。
 */

import { ExprNode, FunctionNode, VariableNode } from './Ast';
import { Interval, IntervalSet } from './IntervalSet';
import {
  AnalysisGridRow,
  AnalysisTextOverrides,
  GraphAnalysisData,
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

/** 仅裸 x 走解析路径；带参数形式回退数值 provider */
export function analyzeInverse(node: ExprNode): GraphAnalysisData | null {
  if (!(node instanceof FunctionNode)) {
    return null;
  }
  if (!(node.argument instanceof VariableNode) || node.argument.name !== 'x') {
    return null;
  }
  const d: InverseDefinition | null = definition(node.name);
  if (d === null) {
    return null;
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
