/**
 * CAS 分析结果的公共类型。
 *
 * 字段映射自 Windows Calculator 的 Graphing::IGraphFunctionAnalysisData 与
 * CalculatorApp::KeyGraphFeaturesItem；UI 只消费 GraphAnalysisResult，
 * 不感知底层是符号引擎、数值采样还是未来的原生实现。
 *
 * 对应计划：docs/cas-port-plan.md（§4.3 公共接口、附录 A 字段映射）。
 */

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

/** 一次函数分析的完整结果 */
export class GraphAnalysisResult {
  /** ANALYSIS_ERROR_* 稳定键；无错误时为空串 */
  error: string;
  /** KeyGraphFeaturesFlag 位掩码；0 表示全部特征均已计算 */
  tooComplex: number;
  /** 按原版顺序排列的条目 */
  items: AnalysisItem[];

  constructor(error: string, tooComplex: number, items: AnalysisItem[]) {
    this.error = error;
    this.tooComplex = tooComplex;
    this.items = items;
  }
}
