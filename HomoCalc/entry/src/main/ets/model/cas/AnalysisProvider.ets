/**
 * 函数分析 provider 抽象：UI 只依赖该接口，引擎可替换。
 *
 * 当前实现：NumericAnalysisProvider（数值采样，行为与旧版面板一致）。
 * 后续实现：符号分析 provider（M1+），返回同样的 GraphAnalysisData。
 */

import { AnalysisOptions, GraphAnalysisData } from './Types';

export interface FunctionAnalysisProvider {
  /**
   * 分析 y=f(x) 表达式。
   * 解析失败时返回 error 字段为 ANALYSIS_ERROR_* 的空结果，不抛异常。
   */
  analyze(expression: string, options: AnalysisOptions): GraphAnalysisData;
}
