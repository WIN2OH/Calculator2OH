/**
 * 分析规则：函数分析管道的扩展点（OCP）。
 *
 * 规则只负责一族形态：命中返回结果，不命中返回 null；规则之间互不调用。
 * 新增一族分析 = 新建分析器文件 + 在 AnalysisPipeline 注册表登记一行。
 */

import { ExprNode } from './Ast';
import { AnalysisOptions, GraphAnalysisData } from './Types';

/** 规则执行体：命中返回结果，不命中返回 null。 */
type AnalysisRunner = (node: ExprNode, options: AnalysisOptions) => GraphAnalysisData | null;

export class AnalysisRule {
  /** 稳定名字，用于注册顺序断言与诊断输出 */
  readonly name: string;
  private readonly runner: AnalysisRunner;

  constructor(name: string, runner: AnalysisRunner) {
    this.name = name;
    this.runner = runner;
  }

  analyze(node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null {
    return this.runner(node, options);
  }
}
