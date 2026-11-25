/**
 * 符号分析 provider：门禁 → 规则管道 → 有理函数 → 数值兜底。
 *
 * 每条职责都有独立归属：
 *   - 门禁：不等式/隐式方程/非 x 变量/AST 与墙钟预算；
 *   - 规则管道：AnalysisPipeline（顺序即优先级，10 个分析族）；
 *   - 有理函数：RationalAnalysis（需要表达式原文与数值底稿，故在管道之后）；
 *   - 数值兜底：NumericAnalysisProvider + FallbackEnrichment。
 *
 * 新增一族可分析形态时**不要修改本文件**：新建分析器并在 AnalysisPipeline 注册。
 * 面板文本仍由 pages/AnalysisPresenter 组装，本层只输出语义数据。
 */

import { CasParser } from './Parser';
import { ExprNode, BinaryNode, UnaryNode, FunctionNode, VariableNode, NumberNode } from './Ast';
import { Rational } from './Rational';
import { simplify } from './Simplifier';
import { AnalysisPipeline, createDefaultAnalysisPipeline } from './AnalysisPipeline';
import { rewriteEulerPowers } from './ExponentialAnalysis';
import { analyzeRationalExpression } from './RationalAnalysis';
import { enrichFallbackAnalysis } from './FallbackEnrichment';
import { FunctionAnalysisProvider } from './AnalysisProvider';
import { NumericAnalysisProvider } from './NumericAnalysisProvider';
import { IntervalSet } from './IntervalSet';
import {
  AnalysisOptions,
  GraphAnalysisData,
  MonotoneIntervalData,
  ANALYSIS_ERROR_TOO_COMPLEX,
  ANALYSIS_ERROR_NOT_SUPPORTED,
  ANALYSIS_ERROR_VARIABLE_NOT_X,
  FEATURE_ALL,
  PARITY_EVEN,
  MONOTONE_CONSTANT,
  MONOTONE_STATUS_OK,
} from './Types';

/** AST 节点数（预算检查） */
function nodeCount(node: ExprNode): number {
  if (node instanceof UnaryNode) {
    return 1 + nodeCount(node.operand);
  }
  if (node instanceof BinaryNode) {
    return 1 + nodeCount(node.left) + nodeCount(node.right);
  }
  if (node instanceof FunctionNode) {
    return 1 + nodeCount(node.argument);
  }
  return 1;
}

/** 分析器只接受 x 作为自变量；含 y/z 等变量时返回 true */
function containsNonXVariable(node: ExprNode): boolean {
  if (node instanceof VariableNode) {
    return node.name !== 'x';
  }
  if (node instanceof UnaryNode) {
    return containsNonXVariable(node.operand);
  }
  if (node instanceof BinaryNode) {
    return containsNonXVariable(node.left) || containsNonXVariable(node.right);
  }
  if (node instanceof FunctionNode) {
    return containsNonXVariable(node.argument);
  }
  return false;
}

function hasInequalityOperator(expression: string): boolean {
  return expression.indexOf('<') >= 0 || expression.indexOf('>') >= 0
    || expression.indexOf('≤') >= 0 || expression.indexOf('≥') >= 0;
}

export class SymbolicAnalysisProvider implements FunctionAnalysisProvider {
  private numericProvider: NumericAnalysisProvider = new NumericAnalysisProvider();
  private pipeline: AnalysisPipeline = createDefaultAnalysisPipeline();

  analyze(expression: string, options: AnalysisOptions): GraphAnalysisData {
    const startedAt: number = Date.now();
    const trimmed: string = expression.trim();
    if (hasInequalityOperator(trimmed)) {
      return this.unsupported();
    }
    const parser = new CasParser();
    let node: ExprNode | null = parser.parse(expression);
    if (node === null && trimmed.indexOf('=') >= 0) {
      return this.unsupported();
    }
    if (node !== null && containsNonXVariable(node)) {
      const variableError: GraphAnalysisData = new GraphAnalysisData();
      variableError.error = ANALYSIS_ERROR_VARIABLE_NOT_X;
      return variableError;
    }
    const budget: GraphAnalysisData | null = this.budgetError(node, options, startedAt);
    if (budget !== null) {
      return budget;
    }
    if (node !== null) {
      try {
        node = simplify(node);
      } catch (error) {
        // 化简失败时用原 AST
      }
      // e^u → exp(u)：让手写形式与 exp 写法共用同一套精确分支
      node = rewriteEulerPowers(node);
    }
    const postSimplifyBudget: GraphAnalysisData | null = this.budgetError(node, options, startedAt);
    if (postSimplifyBudget !== null) {
      return postSimplifyBudget;
    }
    if (node instanceof NumberNode) {
      if (!node.value.isZero()) {
        return this.constantAnalysis(node.value);
      }
      // 零函数的零点是全体实数，交给数值路径保持旧行为
      return this.numericProvider.analyze(expression, options);
    }
    if (node !== null) {
      const piped: GraphAnalysisData | null = this.pipeline.run(node, options);
      if (piped !== null) {
        return piped;
      }
      const rational: GraphAnalysisData | null =
        analyzeRationalExpression(node, expression, options, this.numericProvider);
      if (rational !== null) {
        return rational;
      }
    }
    const fallback: GraphAnalysisData = this.numericProvider.analyze(expression, options);
    return enrichFallbackAnalysis(node, fallback, options, startedAt);
  }

  /** 化简后为常数：定义域 ℝ、值域单点、恒为偶函数且单调性为恒定 */
  private constantAnalysis(value: Rational): GraphAnalysisData {
    const data: GraphAnalysisData = new GraphAnalysisData();
    const number: number = value.toNumber();
    data.domain = IntervalSet.all();
    data.range = IntervalSet.point(number);
    data.yIntercept = number;
    data.parity = PARITY_EVEN;
    const monotone: MonotoneIntervalData[] = [];
    monotone.push(new MonotoneIntervalData(Number.NEGATIVE_INFINITY, Number.POSITIVE_INFINITY,
      MONOTONE_CONSTANT));
    data.monotone = monotone;
    data.monotoneStatus = MONOTONE_STATUS_OK;
    return data;
  }

  private unsupported(): GraphAnalysisData {
    const unsupported: GraphAnalysisData = new GraphAnalysisData();
    unsupported.error = ANALYSIS_ERROR_NOT_SUPPORTED;
    return unsupported;
  }

  /** AST 节点或墙钟超预算时返回 too_complex 结果；否则返回 null */
  private budgetError(node: ExprNode | null, options: AnalysisOptions,
    startedAt: number): GraphAnalysisData | null {
    if (node === null) {
      return null;
    }
    if (nodeCount(node) <= options.maxNodes && Date.now() - startedAt <= options.maxMillis) {
      return null;
    }
    const tooComplex: GraphAnalysisData = new GraphAnalysisData();
    tooComplex.error = ANALYSIS_ERROR_TOO_COMPLEX;
    tooComplex.tooComplex = FEATURE_ALL;
    return tooComplex;
  }
}
