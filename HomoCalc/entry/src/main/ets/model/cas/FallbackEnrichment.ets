/**
 * 数值兜底的符号增强。
 *
 * 数值采样（NumericAnalysisProvider）给不出精确文本时，这里用仍可证明的部分覆盖它：
 *   - 外层定义域不可满足时给出 ∅（如 ln(cos(x) − 1)）；
 *   - 定义域约束（DomainAnalysis）；
 *   - exp / 常数底指数的值域（e^(x^2) → [1, ∞)、e^(−x^2) → (0, 1]）；
 *   - sqrt/abs/ln/log 整体形态的零点；
 *   - 结构奇偶性；
 *   - 极限引擎能证明的水平渐近线；
 *   - 周期族文本；
 *   - 复合表达式的极值/单调性（CompositeAnalysis，受墙钟预算约束）。
 *
 * 任一子步骤失败只跳过该子步骤，保留数值结果——面板不能因为增强失败而变空。
 */

import { ExprNode, FunctionNode } from './Ast';
import { Polynomial } from './Polynomial';
import { RationalFunction } from './RationalFunction';
import { RealRootResult, findRealRoots } from './PolynomialRoots';
import { analyzeDomainDetailed, DomainAnalysisResult } from './DomainAnalysis';
import { composeCompositeRange, composeExponentialRange, composeInverseTrigRange, innerRangeOf, InverseTrigRange } from './CompositeRangeAnalysis';
import { analyzeCompositeTrigFamilies, CompositeTrigFamiliesResult } from './CompositeTrigFamilies';
import { analyzeScaledTrig } from './TrigTransformAnalysis';
import { analyzeAbsTrig } from './AbsTrigAnalysis';
import { analyzeTrigCombination } from './TrigCombinationAnalysis';
import { Interval, IntervalSet } from './IntervalSet';
import { analyzeParity } from './ParityAnalysis';
import { detectTrigPeriodicity } from './PeriodicityAnalysis';
import { analyzeComposite, CompositeAnalysisResult } from './CompositeAnalysis';
import { exactZeroTextsFor } from './QuadraticRoots';
import { limitAtInfinity, LimitValue, LIMIT_FINITE, LIMIT_UNKNOWN } from './Limit';
import { pushUniqueValue, sortRoots } from './AnalysisMath';
import {
  AnalysisOptions,
  AnalysisTextOverrides,
  GraphAnalysisData,
  FEATURE_MAXIMA,
  FEATURE_MINIMA,
  FEATURE_MONOTONE,
} from './Types';

/** 非有理表达式：只发布极限引擎能证明的水平渐近线；未知时不覆盖 null */
function applyLimitHorizontalAsymptotes(node: ExprNode, data: GraphAnalysisData): void {
  const left: LimitValue = limitAtInfinity(node, false);
  const right: LimitValue = limitAtInfinity(node, true);
  if (left.kind !== LIMIT_FINITE && right.kind !== LIMIT_FINITE) {
    if (left.kind === LIMIT_UNKNOWN || right.kind === LIMIT_UNKNOWN) {
      return;
    }
    data.horizontalAsymptotes = [];
    return;
  }
  const horizontal: number[] = [];
  if (left.kind === LIMIT_FINITE) {
    pushUniqueValue(horizontal, left.value);
  }
  if (right.kind === LIMIT_FINITE) {
    pushUniqueValue(horizontal, right.value);
  }
  data.horizontalAsymptotes = horizontal;
}

/** ln/log 的定义域 (0, ∞)、sqrt 的 [0, ∞)、asin/acos 的 [-1, 1]；其它外层返回 null */
function outerDomainOf(name: string): IntervalSet | null {
  if (name === 'ln' || name === 'log') {
    return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, false, false)]);
  }
  if (name === 'sqrt') {
    return new IntervalSet([new Interval(0, Number.POSITIVE_INFINITY, true, false)]);
  }
  if (name === 'asin' || name === 'acos') {
    return IntervalSet.closed(-1, 1);
  }
  return null;
}

/**
 * 复合外层定义域为空：ln(cos(x) − 1) 这类内层取值完全落在 (0, ∞) 之外，
 * 函数处处无定义。旧行为是数值采样的 null（面板显示「无法确定」），
 * 这里给出可证明的 ∅。返回 true 表示已经处理完毕。
 */
function applyEmptyOuterDomain(node: ExprNode, data: GraphAnalysisData): boolean {
  if (!(node instanceof FunctionNode)) {
    return false;
  }
  const outer: IntervalSet | null = outerDomainOf(node.name);
  if (outer === null) {
    return false;
  }
  const inner: IntervalSet | null = innerRangeOf(node.argument);
  if (inner === null || inner.isEmpty()) {
    return false;
  }
  if (!inner.intersect(outer).isEmpty()) {
    return false;
  }
  const empty: IntervalSet = IntervalSet.empty();
  data.domain = empty;
  data.range = empty;
  data.xIntercepts = [];
  data.minima = [];
  data.maxima = [];
  data.inflections = [];
  data.monotone = [];
  data.verticalAsymptotes = [];
  data.horizontalAsymptotes = [];
  data.obliqueAsymptotes = [];
  data.overrides = null;
  return true;
}

function polynomialOf(node: ExprNode): Polynomial | null {
  const rational: RationalFunction | null = RationalFunction.fromExpr(node);
  if (rational === null || !rational.denominator.isConstant()) {
    return null;
  }
  return rational.numerator;
}

/**
 * 根式/对数表达式的零点：sqrt(g)/abs(g) 解 g=0，ln(g)/log(g) 解 g=1。
 * 仅处理函数整体作为表达式的情况；更一般的复合表达式仍用数值结果。
 */
function applySimpleZeros(node: ExprNode, data: GraphAnalysisData): void {
  if (!(node instanceof FunctionNode)) {
    return;
  }
  const argument: Polynomial | null = polynomialOf(node.argument);
  if (argument === null) {
    return;
  }
  let target: Polynomial;
  if (node.name === 'sqrt' || node.name === 'abs') {
    target = argument;
  } else if (node.name === 'ln' || node.name === 'log') {
    target = argument.subtract(Polynomial.one());
  } else {
    return;
  }
  const roots: RealRootResult = findRealRoots(target);
  if (!roots.complete) {
    return;
  }
  const zeros: number[] = [];
  for (let i = 0; i < roots.roots.length; i++) {
    if (data.domain === null || data.domain.contains(roots.roots[i])) {
      zeros.push(roots.roots[i]);
    }
  }
  data.xIntercepts = sortRoots(zeros);
  // 二次内层的零点用求根公式精确排版（sqrt(x²−2) → x = −√2、√2）
  const exactTexts: string[] | null = exactZeroTextsFor(target, data.xIntercepts);
  if (exactTexts !== null) {
    if (data.overrides === null) {
      data.overrides = new AnalysisTextOverrides();
    }
    data.overrides.xIntercepts = exactTexts;
  }
}

/**
 * 对数值结果做符号增强并返回同一个对象。
 * `data.error` 非空或 `node` 为 null（解析失败）时原样返回。
 */
export function enrichFallbackAnalysis(node: ExprNode | null, data: GraphAnalysisData,
  options: AnalysisOptions, startedAt: number): GraphAnalysisData {
  if (node === null || data.error.length > 0) {
    return data;
  }
  try {
    if (applyEmptyOuterDomain(node, data)) {
      return data;
    }
    // 三角外层线性变换（2·sin(x)、sin(x)+1 等）：继承周期族并映射 y 值，
    // 比 ±100 内的 8 个采样点精确；相切零点也能给出周期族。
    // 与三角族一致，只在弧度制下生效（families 文本按弧度书写）。
    if (options.trigUnit === 'rad') {
      const scaledTrig: GraphAnalysisData | null = analyzeScaledTrig(node);
      if (scaledTrig !== null) {
        if (scaledTrig.overrides !== null && scaledTrig.overrides.xIntercepts === null) {
          scaledTrig.xIntercepts = data.xIntercepts;
        }
        return scaledTrig;
      }
      // 绝对值三角（abs(sin(x)) 等）：负半周期折到正半轴，周期减半
      const absTrig: GraphAnalysisData | null = analyzeAbsTrig(node);
      if (absTrig !== null) {
        return absTrig;
      }
      // 同频正余弦叠加（sin(x)+cos(x) → √2·sin(x+π/4)）与乘积恒等式
      // （sin(x)·cos(x) → sin(2x)/2）：合振幅与合相位都是闭式，直接给出周期族
      const combined: GraphAnalysisData | null = analyzeTrigCombination(node);
      if (combined !== null) {
        // |常数项| < 振幅时零点不再落在 π 的分数上：保留数值采样结果
        if (combined.overrides !== null && combined.overrides.xIntercepts === null) {
          combined.xIntercepts = data.xIntercepts;
        }
        return combined;
      }
    }
    // 复合定义域：rad 制下支持 tan/sec/csc/cot 极点周期族（如 sin(tan(x))）
    const domainResult: DomainAnalysisResult | null =
      analyzeDomainDetailed(node, options.trigUnit === 'rad');
    if (domainResult !== null) {
      if (domainResult.familyText.length > 0) {
        if (data.overrides === null) {
          data.overrides = new AnalysisTextOverrides();
        }
        data.overrides.domain = domainResult.familyText;
        data.domain = null;
      } else if (domainResult.set !== null) {
        data.domain = domainResult.set;
      }
    }
    applySimpleZeros(node, data);
    // 复合值域：外层的精确值域作用在内层值域上（如 sin(tan(x)) → [-1, 1]）
    const composedRange: IntervalSet | null = composeCompositeRange(node);
    if (composedRange !== null) {
      data.range = composedRange;
    }
    // 反三角外层（atan/asin/acos）：按单调映射合成值域，π 分数端点给出精确文本
    // （atan(x^2) → [0, π/2)，asin(x^2) → [0, π/2]）
    const inverseRange: InverseTrigRange | null = composeInverseTrigRange(node);
    if (inverseRange !== null) {
      data.range = inverseRange.set;
      if (inverseRange.text.length > 0) {
        if (data.overrides === null) {
          data.overrides = new AnalysisTextOverrides();
        }
        data.overrides.range = inverseRange.text;
      }
    }
    // 指数形态（exp(u)、b^u 的非仿射指数如 e^(x^2)、e^(−x^2)）：定义域恒为 ℝ，
    // 值域由内层精确值域映射；零点不存在。单调/极值仍保留采样结果。
    const exponentialRange: IntervalSet | null = composeExponentialRange(node);
    if (exponentialRange !== null) {
      data.domain = IntervalSet.all();
      data.range = exponentialRange;
      if (data.overrides === null) {
        data.overrides = new AnalysisTextOverrides();
      }
      data.overrides.xIntercepts = [];
    }
    // 复合三角族：单调/截距/极值的 arctan 型族或继承族（替换采样噪声）
    if (options.trigUnit === 'rad') {
      const families: CompositeTrigFamiliesResult | null = analyzeCompositeTrigFamilies(node);
      if (families !== null) {
        if (data.overrides === null) {
          data.overrides = new AnalysisTextOverrides();
        }
        if (families.monotone !== null && families.monotone.length > 0) {
          data.overrides.monotoneRows = families.monotone;
        }
        if (families.zeros !== null) {
          data.overrides.xIntercepts = families.zeros;
        }
        if (families.minima !== null) {
          data.overrides.minima = families.minima;
        }
        if (families.maxima !== null) {
          data.overrides.maxima = families.maxima;
        }
      }
    }
    const parity: string | null = analyzeParity(node);
    if (parity !== null) {
      data.parity = parity;
    }
    applyLimitHorizontalAsymptotes(node, data);
    if (options.trigUnit === 'rad') {
      const periodicity: string | null = detectTrigPeriodicity(node);
      if (periodicity !== null) {
        if (data.overrides === null) {
          data.overrides = new AnalysisTextOverrides();
        }
        data.overrides.periodicity = periodicity;
      }
    }
    if (Date.now() - startedAt <= options.maxMillis) {
      const composite: CompositeAnalysisResult | null = analyzeComposite(node, options);
      if (composite !== null) {
        data.minima = composite.minima;
        data.maxima = composite.maxima;
        data.monotone = composite.monotone;
        data.monotoneStatus = composite.monotoneStatus;
        // 复合函数拐点：二阶导变号点（比数值 provider 的二阶差分更准）
        if (composite.inflectionsComputed) {
          data.inflections = composite.inflections;
          if (data.overrides !== null) {
            data.overrides.inflections = null;
          }
        }
      }
    } else {
      data.tooComplex |= FEATURE_MINIMA | FEATURE_MAXIMA | FEATURE_MONOTONE;
    }
  } catch (error) {
    // 定义域推导失败时保留数值结果
  }
  return data;
}
