/**
 * 函数分析管道：有序规则表。
 *
 * 顺序即优先级。历史实现是一条线性 if 链，命中即返回；这里保持完全相同的顺序，
 * 由 `CasDispatchOrder.test.ets` 与 `CasAnalysisPipeline.test.ets` 锁定：
 *   trig → trig-power → exponential → exponential-trig → elementary → inverse →
 *   quadratic-radical → higher-radical → quadratic-log-exp → high-degree-log-exp →
 *   composite-log-exp
 *
 * 有理函数**不在**这张表里：它需要表达式原文与数值兜底结果，由 SymbolicAnalysisProvider
 * 在管道之后单独尝试（见 RationalAnalysis.ets）。
 *
 * 扩展方式：新增一族时新建分析器文件，并在此数组登记一行；不要修改 provider。
 */

import { ExprNode } from './Ast';
import { AnalysisOptions, GraphAnalysisData } from './Types';
import { AnalysisRule } from './AnalysisRule';
import { analyzeSimpleTrig } from './TrigAnalysis';
import { analyzeTrigPower } from './TrigPowerAnalysis';
import { analyzeExponential } from './ExponentialAnalysis';
import { analyzeExponentialTrig } from './ExponentialTrigAnalysis';
import { analyzeElementary } from './ElementaryAnalysis';
import { analyzeInverse } from './InverseAnalysis';
import { analyzeQuadraticRadical } from './RadicalAnalysis';
import { analyzeHigherRadical } from './HigherRadicalAnalysis';
import { analyzeQuadraticLogExp } from './LogExpAnalysis';
import { analyzeHighDegreeLogExp } from './HighDegreeLogExpAnalysis';
import { analyzeCompositeLogExp } from './CompositeLogExpAnalysis';

export class AnalysisPipeline {
  private readonly rules: AnalysisRule[];

  constructor(rules: AnalysisRule[]) {
    this.rules = rules;
  }

  /** 按注册顺序执行规则；全部不命中时返回 null，交给后续阶段（有理函数 / 数值兜底）。 */
  run(node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null {
    for (let i = 0; i < this.rules.length; i++) {
      const result: GraphAnalysisData | null = this.rules[i].analyze(node, options);
      if (result !== null) {
        return result;
      }
    }
    return null;
  }

  /** 注册顺序快照，供加载期断言与诊断 */
  ruleNames(): string[] {
    const names: string[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      names.push(this.rules[i].name);
    }
    return names;
  }
}

/**
 * 默认注册表。新增分析族时**只改这里**：新建 `analyzeXxx` 后加一个 AnalysisRule 条目。
 * 注意顺序：靠前的规则会先命中，三角规则仅在弧度制下生效。
 */
export function createDefaultAnalysisPipeline(): AnalysisPipeline {
  const rules: AnalysisRule[] = [
    new AnalysisRule('trig',
      (node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null =>
        options.trigUnit === 'rad' ? analyzeSimpleTrig(node) : null),
    new AnalysisRule('trig-power',
      (node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null =>
        options.trigUnit === 'rad' ? analyzeTrigPower(node) : null),
    new AnalysisRule('exponential',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeExponential(node)),
    new AnalysisRule('exponential-trig',
      (node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null =>
        options.trigUnit === 'rad' ? analyzeExponentialTrig(node) : null),
    new AnalysisRule('elementary',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeElementary(node)),
    new AnalysisRule('inverse',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeInverse(node)),
    new AnalysisRule('quadratic-radical',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeQuadraticRadical(node)),
    new AnalysisRule('higher-radical',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeHigherRadical(node)),
    new AnalysisRule('quadratic-log-exp',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeQuadraticLogExp(node)),
    new AnalysisRule('high-degree-log-exp',
      (node: ExprNode, _options: AnalysisOptions): GraphAnalysisData | null => analyzeHighDegreeLogExp(node)),
    new AnalysisRule('composite-log-exp',
      (node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null =>
        analyzeCompositeLogExp(node, options.trigUnit)),
  ];
  return new AnalysisPipeline(rules);
}
