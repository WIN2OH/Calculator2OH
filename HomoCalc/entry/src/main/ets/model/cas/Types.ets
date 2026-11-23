/**
 * CAS 分析结果的公共类型。
 *
 * 字段映射自 Windows Calculator 的 Graphing::IGraphFunctionAnalysisData 与
 * CalculatorApp::KeyGraphFeaturesItem；UI 只消费 GraphAnalysisResult，
 * 不感知底层是符号引擎、数值采样还是未来的原生实现。
 *
 * 对应计划：docs/cas-port-plan.md（§4.3 公共接口、附录 A 字段映射）。
 */

import { IntervalSet } from './IntervalSet';

/** 无错误 */
export const ANALYSIS_ERROR_NONE: string = '';
/** 解析失败，无法执行分析 */
export const ANALYSIS_ERROR_COULD_NOT_PERFORM: string = 'could_not_perform';
/** 该类型函数不支持分析 */
export const ANALYSIS_ERROR_NOT_SUPPORTED: string = 'not_supported';
/** 仅 f(x) 形式可分析（含 y 的隐式方程等） */
export const ANALYSIS_ERROR_VARIABLE_NOT_X: string = 'variable_not_x';
/** 超出节点/时间预算 */
export const ANALYSIS_ERROR_TOO_COMPLEX: string = 'too_complex';

/** 与上游 KeyGraphFeaturesFlag 对齐的特性位掩码 */
export const FEATURE_DOMAIN: number = 1;
export const FEATURE_RANGE: number = 2;
export const FEATURE_PARITY: number = 4;
export const FEATURE_PERIODICITY: number = 8;
export const FEATURE_ZEROS: number = 16;
export const FEATURE_Y_INTERCEPT: number = 32;
export const FEATURE_MINIMA: number = 64;
export const FEATURE_MAXIMA: number = 128;
export const FEATURE_INFLECTIONS: number = 256;
export const FEATURE_VERTICAL_ASYMPTOTES: number = 512;
export const FEATURE_HORIZONTAL_ASYMPTOTES: number = 1024;
export const FEATURE_OBLIQUE_ASYMPTOTES: number = 2048;
export const FEATURE_MONOTONE: number = 4096;
export const FEATURE_ALL: number = 8191;

/** 分析请求选项（预算与角度单位） */
export class AnalysisOptions {
  /** rad | deg | grad，与绘图键盘的角度单位保持一致 */
  trigUnit: string = 'rad';
  /** AST 节点数预算；超过后对应特征标记为 too complex */
  maxNodes: number = 20000;
  /** 墙钟预算（毫秒） */
  maxMillis: number = 800;
}

/** 单调区间行（区间 + 上升/下降/恒定），对应原版 GridDisplayItems */
export class AnalysisGridRow {
  interval: string;
  direction: string;

  constructor(interval: string, direction: string) {
    this.interval = interval;
    this.direction = direction;
  }
}

/** 分析面板条目，对应原版 KeyGraphFeaturesItem */
export class AnalysisItem {
  title: string;
  /** 文本结果行（截距、极值点、渐近线等）；与 gridRows 二选一 */
  values: string[];
  /** 单调区间行 */
  gridRows: AnalysisGridRow[];

  constructor(title: string, values: string[], gridRows: AnalysisGridRow[]) {
    this.title = title;
    this.values = values;
    this.gridRows = gridRows;
  }
}

/** 奇偶性代码（对应上游 FunctionParityType） */
export const PARITY_UNKNOWN: string = 'unknown';
export const PARITY_ODD: string = 'odd';
export const PARITY_EVEN: string = 'even';
export const PARITY_NEITHER: string = 'neither';
export const PARITY_ERROR: string = 'error';

/** 单调方向代码（对应上游 FunctionMonotonicityType） */
export const MONOTONE_INCREASING: string = 'increasing';
export const MONOTONE_DECREASING: string = 'decreasing';
export const MONOTONE_CONSTANT: string = 'constant';

/** 单调性条目状态 */
export const MONOTONE_STATUS_OK: string = 'ok';
export const MONOTONE_STATUS_UNKNOWN: string = 'unknown';
export const MONOTONE_STATUS_ERROR: string = 'error';

/** 分析点 (x, y) */
export class AnalysisPoint {
  x: number;
  y: number;

  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

/** 斜渐近线 y = slope * x + intercept */
export class ObliqueAsymptoteLine {
  slope: number;
  intercept: number;

  constructor(slope: number, intercept: number) {
    this.slope = slope;
    this.intercept = intercept;
  }
}

/** 单调区间（数值端点；方向为 MONOTONE_* 代码） */
export class MonotoneIntervalData {
  low: number;
  high: number;
  direction: string;

  constructor(low: number, high: number, direction: string) {
    this.low = low;
    this.high = high;
    this.direction = direction;
  }
}

/** 文本覆盖：非空/非 null 时替代数值字段的默认排版（用于符号/周期型结果） */
export class AnalysisTextOverrides {
  domain: string = '';
  range: string = '';
  xIntercepts: string[] | null = null;
  yIntercepts: string[] | null = null;
  minima: string[] | null = null;
  maxima: string[] | null = null;
  inflections: string[] | null = null;
  verticalAsymptotes: string[] | null = null;
  horizontalAsymptotes: string[] | null = null;
  obliqueAsymptotes: string[] | null = null;
  /** 方向使用 MONOTONE_* 代码，由页面层本地化 */
  monotoneRows: AnalysisGridRow[] | null = null;
  /** 非空时在奇偶性之后插入周期性条目 */
  periodicity: string = '';
}

/**
 * 一次分析的原始（未本地化）结果。
 * Provider 只输出语义数据与数学文本，页面层负责标题、文案与排版。
 */
export class GraphAnalysisData {
  /** ANALYSIS_ERROR_* 稳定键；无错误时为空串 */
  error: string = ANALYSIS_ERROR_NONE;
  /** 定义域；null 表示无法确定 */
  domain: IntervalSet | null = null;
  /** 值域；null 表示无法确定 */
  range: IntervalSet | null = null;
  /** x 轴截距（零点） */
  xIntercepts: number[] = [];
  /** y 轴截距；null 表示无定义 */
  yIntercept: number | null = null;
  minima: AnalysisPoint[] = [];
  maxima: AnalysisPoint[] = [];
  inflections: AnalysisPoint[] = [];
  /** 垂直渐近线 x = value */
  verticalAsymptotes: number[] = [];
  /** 水平渐近线 y = value；null 表示该特征未计算/无法确定 */
  horizontalAsymptotes: number[] | null = null;
  /** 斜渐近线；null 表示该特征未计算/无法确定 */
  obliqueAsymptotes: ObliqueAsymptoteLine[] | null = null;
  /** PARITY_* 代码 */
  parity: string = PARITY_UNKNOWN;
  /** 单调区间 */
  monotone: MonotoneIntervalData[] = [];
  /** MONOTONE_STATUS_*：有区间时为 ok */
  monotoneStatus: string = MONOTONE_STATUS_OK;
  /** KeyGraphFeaturesFlag 位掩码 */
  tooComplex: number = 0;
  /** 符号/周期型结果的文本覆盖；null 表示完全按数值字段排版 */
  overrides: AnalysisTextOverrides | null = null;
}

