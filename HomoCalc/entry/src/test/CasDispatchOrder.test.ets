import { describe, it, expect } from '@ohos/hypium';
import { CasParser } from '../main/ets/model/cas/Parser';
import { simplify } from '../main/ets/model/cas/Simplifier';
import { ExprNode } from '../main/ets/model/cas/Ast';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  PARITY_ODD,
  ANALYSIS_ERROR_NOT_SUPPORTED,
  ANALYSIS_ERROR_VARIABLE_NOT_X,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';
import { analyzeSimpleTrig } from '../main/ets/model/cas/TrigAnalysis';
import { analyzeTrigPower } from '../main/ets/model/cas/TrigPowerAnalysis';
import { analyzeExponential } from '../main/ets/model/cas/ExponentialAnalysis';
import { analyzeExponentialTrig } from '../main/ets/model/cas/ExponentialTrigAnalysis';
import { analyzeElementary } from '../main/ets/model/cas/ElementaryAnalysis';
import { analyzeInverse } from '../main/ets/model/cas/InverseAnalysis';
import { analyzeQuadraticRadical } from '../main/ets/model/cas/RadicalAnalysis';
import { analyzeHigherRadical } from '../main/ets/model/cas/HigherRadicalAnalysis';
import { analyzeQuadraticLogExp } from '../main/ets/model/cas/LogExpAnalysis';
import { analyzeHighDegreeLogExp } from '../main/ets/model/cas/HighDegreeLogExpAnalysis';
import { analyzeCompositeLogExp } from '../main/ets/model/cas/CompositeLogExpAnalysis';

/**
 * 分析器分派顺序与族覆盖的锁定测试（OCP 改良阶段 0）。
 *
 * `SymbolicAnalysisProvider.analyze()` 目前用一条固定的 if 链把表达式分给 10 个族。
 * 这个顺序是隐式契约：重排会悄悄改变面板文本。本套件做两件事：
 *   1. 对每个族给出「唯一命中」的样例，断言其它族不命中——将来把 if 链改成规则表时，
 *      可以立刻发现某条规则变宽/变窄或漏登记；
 *   2. 锁定代表性表达式的可见输出（周期、定义域文本、值域文本、截距），
 *      覆盖三角函数、初等函数、反函数、根式、对数复合、有理函数兜底与错误门禁。
 *
 * 注意：解析后必须先 simplify，与 provider 内部的节点形态保持一致。
 */

class DispatchCase {
  expression: string;
  owner: string;

  constructor(expression: string, owner: string) {
    this.expression = expression;
    this.owner = owner;
  }
}

class SignatureCase {
  expression: string;
  owner: string;
  periodicity: string;
  domainText: string;
  rangeText: string;
  firstInterceptText: string;

  constructor(expression: string, owner: string, periodicity: string, domainText: string,
    rangeText: string, firstInterceptText: string) {
    this.expression = expression;
    this.owner = owner;
    this.periodicity = periodicity;
    this.domainText = domainText;
    this.rangeText = rangeText;
    this.firstInterceptText = firstInterceptText;
  }
}

/** 与 provider 一致：先解析再化简；化简失败时用原 AST。 */
function parseSimplified(expression: string): ExprNode | null {
  const parser = new CasParser();
  let node: ExprNode | null = parser.parse(expression);
  if (node === null) {
    return null;
  }
  try {
    return simplify(node);
  } catch (error) {
    return node;
  }
}

/**
 * 返回命中的族名，顺序与 provider 的分派顺序一致。
 * 例子只应命中一个族；命中多个说明两条规则的范围重叠，需要显式决定优先级。
 */
function matchingFamilies(node: ExprNode): string[] {
  const hits: string[] = [];
  if (analyzeSimpleTrig(node) !== null) {
    hits.push('Trig');
  }
  if (analyzeTrigPower(node) !== null) {
    hits.push('Pow');
  }
  if (analyzeExponential(node) !== null) {
    hits.push('Exp');
  }
  if (analyzeExponentialTrig(node) !== null) {
    hits.push('ExpTrig');
  }
  if (analyzeElementary(node) !== null) {
    hits.push('Elem');
  }
  if (analyzeInverse(node) !== null) {
    hits.push('Inv');
  }
  if (analyzeQuadraticRadical(node) !== null) {
    hits.push('Rad');
  }
  if (analyzeHigherRadical(node) !== null) {
    hits.push('HRad');
  }
  if (analyzeQuadraticLogExp(node) !== null) {
    hits.push('QLog');
  }
  if (analyzeHighDegreeLogExp(node) !== null) {
    hits.push('HLog');
  }
  if (analyzeCompositeLogExp(node, 'rad') !== null) {
    hits.push('CLog');
  }
  return hits;
}

function closeTo(value: number, expected: number, tolerance: number): boolean {
  return Math.abs(value - expected) <= tolerance;
}

/** 按族名调用对应分析器；与 matchingFamilies 的分支保持一一对应。 */
function analyzeByOwner(owner: string, node: ExprNode): GraphAnalysisData | null {
  if (owner === 'Trig') {
    return analyzeSimpleTrig(node);
  }
  if (owner === 'Pow') {
    return analyzeTrigPower(node);
  }
  if (owner === 'Exp') {
    return analyzeExponential(node);
  }
  if (owner === 'ExpTrig') {
    return analyzeExponentialTrig(node);
  }
  if (owner === 'Elem') {
    return analyzeElementary(node);
  }
  if (owner === 'Inv') {
    return analyzeInverse(node);
  }
  if (owner === 'Rad') {
    return analyzeQuadraticRadical(node);
  }
  if (owner === 'HRad') {
    return analyzeHigherRadical(node);
  }
  if (owner === 'QLog') {
    return analyzeQuadraticLogExp(node);
  }
  if (owner === 'HLog') {
    return analyzeHighDegreeLogExp(node);
  }
  if (owner === 'CLog') {
    return analyzeCompositeLogExp(node, 'rad');
  }
  return null;
}

/**
 * 结果的稳定投影（不含对象身份），用于比较「provider 返回」与「族直接返回」是否一致。
 * 覆盖 GraphAnalysisData 的全部语义字段，任何字段漂移都会让投影不同。
 */
function project(data: GraphAnalysisData): string {
  const parts: string[] = [];
  parts.push('err=' + data.error);
  parts.push('dom=' + (data.domain === null ? 'null' : String(data.domain.intervalCount())));
  parts.push('range=' + (data.range === null ? 'null' : String(data.range.intervalCount())));
  parts.push('x=' + data.xIntercepts.join(','));
  parts.push('y=' + (data.yIntercept === null ? 'null' : String(data.yIntercept)));
  parts.push('min=' + String(data.minima.length));
  parts.push('max=' + String(data.maxima.length));
  parts.push('inf=' + String(data.inflections.length));
  parts.push('va=' + data.verticalAsymptotes.join(','));
  parts.push('ha=' + (data.horizontalAsymptotes === null ? 'null' : data.horizontalAsymptotes.join(',')));
  parts.push('obl=' + (data.obliqueAsymptotes === null ? 'null' : String(data.obliqueAsymptotes.length)));
  parts.push('par=' + data.parity);
  parts.push('mono=' + String(data.monotone.length));
  parts.push('mstat=' + data.monotoneStatus);
  parts.push('tc=' + String(data.tooComplex));
  const overrides: AnalysisTextOverrides | null = data.overrides;
  if (overrides === null) {
    parts.push('ov=null');
  } else {
    const ov: AnalysisTextOverrides = overrides;
    const overrideParts: string[] = [
      ov.periodicity,
      ov.domain,
      ov.range,
      ov.xIntercepts === null ? 'null' : ov.xIntercepts.join('|'),
      ov.yIntercepts === null ? 'null' : ov.yIntercepts.join('|'),
      ov.minima === null ? 'null' : ov.minima.join('|'),
      ov.maxima === null ? 'null' : ov.maxima.join('|'),
      ov.inflections === null ? 'null' : ov.inflections.join('|'),
      ov.verticalAsymptotes === null ? 'null' : ov.verticalAsymptotes.join('|'),
      ov.horizontalAsymptotes === null ? 'null' : ov.horizontalAsymptotes.join('|'),
      ov.obliqueAsymptotes === null ? 'null' : ov.obliqueAsymptotes.join('|'),
      ov.monotoneRows === null ? 'null' : String(ov.monotoneRows.length),
    ];
    parts.push('ov=' + overrideParts.join('~'));
  }
  return parts.join(';');
}

export default function casDispatchOrderTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasDispatchOrder', () => {
    it('assigns each expression to exactly one family and dispatches to it', 0, () => {
      const cases: DispatchCase[] = [
        new DispatchCase('sin(x)', 'Trig'),
        new DispatchCase('cos(2*x)', 'Trig'),
        new DispatchCase('tan(x)', 'Trig'),
        new DispatchCase('sec(x)', 'Trig'),
        new DispatchCase('sin(x+1)', 'Trig'),
        new DispatchCase('sin(sqrt(2)*x)', 'Trig'),
        new DispatchCase('sin(x+e)', 'Trig'),
        new DispatchCase('tan(e*x)', 'Trig'),
        new DispatchCase('(sin(x))^2', 'Pow'),
        new DispatchCase('2^x', 'Exp'),
        new DispatchCase('e^x*sin(x)', 'ExpTrig'),
        new DispatchCase('-e^x', 'Exp'),
        new DispatchCase('2*e^x', 'Exp'),
        new DispatchCase('cos(2*x)^3', 'Pow'),
        new DispatchCase('sqrt(x)', 'Elem'),
        new DispatchCase('ln(x)', 'Elem'),
        new DispatchCase('abs(x)', 'Elem'),
        new DispatchCase('exp(x)', 'Elem'),
        new DispatchCase('sqrt(2*x+1)', 'Elem'),
        new DispatchCase('asin(x)', 'Inv'),
        new DispatchCase('atan(x+1)', 'Inv'),
        new DispatchCase('sinh(x)', 'Inv'),
        new DispatchCase('sqrt(x^2+1)', 'Rad'),
        new DispatchCase('sqrt(x^2-1)', 'Rad'),
        new DispatchCase('sqrt(x^3+1)', 'HRad'),
        new DispatchCase('sqrt(x^4+1)', 'HRad'),
        new DispatchCase('ln(x^2+1)', 'QLog'),
        new DispatchCase('log(x^2-1)', 'QLog'),
        new DispatchCase('exp(x^2)', 'QLog'),
        new DispatchCase('ln(x^3+1)', 'HLog'),
        new DispatchCase('ln(sin(x))', 'CLog'),
        new DispatchCase('log(cos(2*x)+1)', 'CLog'),
        // 不命中任何族：走 provider 的有理函数路径或数值兜底
        new DispatchCase('1/x', ''),
        new DispatchCase('x^2', ''),
        new DispatchCase('(x^2-1)/(x-2)', ''),
        new DispatchCase('x^3', ''),
      ];
      const failures: string[] = [];
      const options = new AnalysisOptions();
      for (let i = 0; i < cases.length; i++) {
        const node: ExprNode | null = parseSimplified(cases[i].expression);
        if (node === null) {
          failures.push(cases[i].expression + ': parse failed');
          continue;
        }
        const actual: string = matchingFamilies(node).join(',');
        if (actual !== cases[i].owner) {
          failures.push(cases[i].expression + ': want [' + cases[i].owner + '] got [' + actual + ']');
          continue;
        }
        if (cases[i].owner.length === 0) {
          continue;
        }
        // provider 必须把表达式交给同一个族：结果投影逐字段一致（漏登记/被前序规则吞掉都会不同）
        const direct: GraphAnalysisData | null = analyzeByOwner(cases[i].owner, node);
        if (direct === null) {
          failures.push(cases[i].expression + ': owner ' + cases[i].owner + ' returned null');
          continue;
        }
        const viaProvider: GraphAnalysisData = provider.analyze(cases[i].expression, options);
        const directText: string = project(direct);
        const providerText: string = project(viaProvider);
        if (directText !== providerText) {
          failures.push(cases[i].expression + ': provider drifted from ' + cases[i].owner +
            '\n  owner    = ' + directText + '\n  provider = ' + providerText);
        }
      }
      // 失败时把所有偏差一次报出来，避免逐个跑用例定位
      expect(failures.join('\n')).assertEqual('');
    });

    it('pins representative panel texts for trig, inverse and composite families', 0, () => {
      const cases: SignatureCase[] = [
        new SignatureCase('sin(x)', 'Trig', '2π', 'x ∈ ℝ', 'y ∈ [-1, 1]', 'x = πn₁, n₁ ∈ ℤ'),
        new SignatureCase('sin(sqrt(2)*x)', 'Trig', 'π√2', 'x ∈ ℝ', 'y ∈ [-1, 1]',
          'x = π√2n₁/2, n₁ ∈ ℤ'),
        new SignatureCase('sin(x+e)', 'Trig', '2π', 'x ∈ ℝ', 'y ∈ [-1, 1]',
          'x = πn₁ − e, n₁ ∈ ℤ'),
        new SignatureCase('tan(x)', 'Trig', 'π', 'x ≠ π/2 + πn₁, n₁ ∈ ℤ', 'y ∈ ℝ', 'x = πn₁, n₁ ∈ ℤ'),
        new SignatureCase('(sin(x))^2', 'Pow', 'π', 'x ∈ ℝ', 'y ∈ [0, 1]', 'x = πn₁, n₁ ∈ ℤ'),
        new SignatureCase('sec(x)', 'Trig', '2π', 'x ≠ π/2 + πn₁, n₁ ∈ ℤ', 'y ∈ (-∞, -1] ∪ [1, ∞)', ''),
        new SignatureCase('e^x*sin(x)', 'ExpTrig', '', 'x ∈ ℝ', 'y ∈ ℝ', 'x = πn₁, n₁ ∈ ℤ'),
        new SignatureCase('asin(x)', 'Inv', '', 'x ∈ [-1, 1]', 'y ∈ [-π/2, π/2]', 'x = 0'),
        new SignatureCase('sinh(x)', 'Inv', '', 'x ∈ ℝ', 'y ∈ ℝ', 'x = 0'),
        new SignatureCase('ln(sin(x))', 'CLog', '2π',
          '2πn₁ < x < 2πn₁ + π, n₁ ∈ ℤ', '(-∞, 0]', 'x = π/2 + 2πn₁, n₁ ∈ ℤ'),
        new SignatureCase('log(cos(2*x)+1)', 'CLog', 'π',
          'x ≠ π(2n₁ + 1)/2, n₁ ∈ ℤ', '(-∞, log 2]', 'x = π(2n₁ + 1)/4, n₁ ∈ ℤ'),
      ];
      const options = new AnalysisOptions();
      const failures: string[] = [];
      for (let i = 0; i < cases.length; i++) {
        const data: GraphAnalysisData = provider.analyze(cases[i].expression, options);
        const overrides = data.overrides;
        const actualPeriodicity: string = overrides === null ? '' : overrides.periodicity;
        const actualDomain: string = overrides === null ? '' : overrides.domain;
        const actualRange: string = overrides === null ? '' : overrides.range;
        const intercepts = overrides === null ? null : overrides.xIntercepts;
        const actualIntercept: string =
          intercepts === null || intercepts.length === 0 ? '' : intercepts[0];
        const prefix: string = cases[i].expression + ' (' + cases[i].owner + ')';
        if (data.error.length > 0) {
          failures.push(prefix + ': unexpected error ' + data.error);
          continue;
        }
        if (actualPeriodicity !== cases[i].periodicity) {
          failures.push(prefix + ': periodicity want [' + cases[i].periodicity + '] got [' + actualPeriodicity + ']');
        }
        if (actualDomain !== cases[i].domainText) {
          failures.push(prefix + ': domain want [' + cases[i].domainText + '] got [' + actualDomain + ']');
        }
        if (actualRange !== cases[i].rangeText) {
          failures.push(prefix + ': range want [' + cases[i].rangeText + '] got [' + actualRange + ']');
        }
        if (actualIntercept !== cases[i].firstInterceptText) {
          failures.push(prefix + ': intercept want [' + cases[i].firstInterceptText + '] got [' + actualIntercept + ']');
        }
      }
      expect(failures.join('\n')).assertEqual('');
    });

    it('treats elementary, radical and log-exp samples as disjoint branches', 0, () => {
      // sqrt(x) 是初等分支；sqrt(x^2+1) 是二次根式分支——两者不能互相吞掉
      const sqrtLinear: GraphAnalysisData = provider.analyze('sqrt(x)', new AnalysisOptions());
      expect(sqrtLinear.domain === null ? -1 : sqrtLinear.domain.contains(0)).assertTrue();
      expect(sqrtLinear.domain === null ? true : sqrtLinear.domain.contains(-1)).assertFalse();
      expect(sqrtLinear.xIntercepts.length).assertEqual(1);
      expect(closeTo(sqrtLinear.xIntercepts[0], 0, 1e-12)).assertTrue();

      const sqrtQuadratic: GraphAnalysisData = provider.analyze('sqrt(x^2+1)', new AnalysisOptions());
      expect(closeTo(sqrtQuadratic.yIntercept === null ? 0 : sqrtQuadratic.yIntercept, 1, 1e-12)).assertTrue();
      expect(sqrtQuadratic.monotone.length).assertEqual(2);

      const lnCubic: GraphAnalysisData = provider.analyze('ln(x^3+1)', new AnalysisOptions());
      expect(lnCubic.xIntercepts.length).assertEqual(1);
      expect(closeTo(lnCubic.xIntercepts[0], 0, 1e-12)).assertTrue();
      expect(lnCubic.verticalAsymptotes.length).assertEqual(1);
      expect(closeTo(lnCubic.verticalAsymptotes[0], -1, 1e-12)).assertTrue();
    });

    it('falls through to the rational path when no rule matches', 0, () => {
      const data: GraphAnalysisData = provider.analyze('1/x', new AnalysisOptions());
      expect(data.domain === null ? -1 : data.domain.intervalCount()).assertEqual(2);
      expect(data.verticalAsymptotes.length).assertEqual(1);
      expect(closeTo(data.verticalAsymptotes[0], 0, 1e-12)).assertTrue();
      expect(data.horizontalAsymptotes === null ? -1 : data.horizontalAsymptotes.length).assertEqual(1);
      expect(data.parity).assertEqual(PARITY_ODD);
    });

    it('skips the trig rule outside radian mode', 0, () => {
      const options = new AnalysisOptions();
      options.trigUnit = 'deg';
      const data: GraphAnalysisData = provider.analyze('sin(x)', options);
      expect(data.error).assertEqual('');
      // 角度制下不进入三角族，因此不应出现周期族文本
      expect(data.overrides === null ? '' : data.overrides.periodicity).assertEqual('');
    });

    it('rejects inequalities, implicit equations and non-x variables before dispatch', 0, () => {
      const options = new AnalysisOptions();
      const inequality: GraphAnalysisData = provider.analyze('sin(x) < 1', options);
      expect(inequality.error).assertEqual(ANALYSIS_ERROR_NOT_SUPPORTED);

      const implicit: GraphAnalysisData = provider.analyze('x = 1', options);
      expect(implicit.error).assertEqual(ANALYSIS_ERROR_NOT_SUPPORTED);

      const otherVariable: GraphAnalysisData = provider.analyze('y^2', options);
      expect(otherVariable.error).assertEqual(ANALYSIS_ERROR_VARIABLE_NOT_X);
    });
  });
}
