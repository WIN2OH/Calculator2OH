/**
 * 绘图页的方程数据模型与调色板。
 *
 * `EquationItem` 是 @Observed 数据类（ArkUI 字段级刷新），同时实现 model 层的
 * `PlottableEquation`，让 GraphRenderer 不必依赖页面层。
 */

import { Token } from '../../model/FunctionPlotterEngine';
import { EquationKind, PlottableEquation } from '../../model/graph/PlottableEquation';

/** 方程颜色调色板（取自 Windows App.xaml EquationBrush，浅色主题） */
export const EQUATION_COLORS: string[] = [
  '#0063B1', // 蓝
  '#00B7C3', // 青
  '#6600CC', // 紫
  '#107C10', // 绿
  '#00CC6A', // 浅绿
  '#008055', // 深青绿
  '#58595B', // 灰
  '#E81123', // 红
  '#E3008C', // 品红
  '#B31564', // 深粉
  '#FFB900', // 琥珀
  '#F7630C', // 橙
  '#8E562E', // 棕
  '#000000'  // 黑
];

export const EQUATION_LINE_STYLES: string[] = ['solid', 'dash', 'dot'];

export const MAX_EQUATIONS = 20;

/** 单条方程数据模型（@Observed 以支持列表内字段级刷新） */
@Observed
export class EquationItem implements PlottableEquation {
  id: number;
  text: string;
  caret: number;
  colorIndex: number;
  lineStyle: string = 'solid';
  visible: boolean;
  valid: boolean;
  tokens: Token[];
  /** 方程种类：解析时确定，渲染与追踪按它派发（不再用 NaN 哨兵推断） */
  kind: EquationKind = EquationKind.Curve;
  isInequality: boolean;
  inequalityOp: string;
  leftTokens: Token[];
  rightTokens: Token[];
  isEquality: boolean;
  eqLeftTokens: Token[];
  eqRightTokens: Token[];
  /** x = 常数 时为该常数，否则 NaN */
  verticalX: number;
  /** y = 常数 时为该常数，否则 NaN */
  horizontalY: number;
  /** 在列表中的序号（1 起），显示在 f 图标右下角 */
  index: number;
  /** 程序化编辑后待恢复的光标位置（-1 表示无）；恢复期间选中事件以此为准 */
  pendingCaret: number = -1;
  /** 该行输入框控制器：程序化修改 text 后恢复光标位置 */
  controller: TextInputController = new TextInputController();

  constructor(id: number, text: string, colorIndex: number, index: number) {
    this.id = id;
    this.text = text;
    this.caret = text.length;
    this.colorIndex = colorIndex;
    this.visible = true;
    this.valid = false;
    this.tokens = [];
    this.isInequality = false;
    this.inequalityOp = '';
    this.leftTokens = [];
    this.rightTokens = [];
    this.isEquality = false;
    this.eqLeftTokens = [];
    this.eqRightTokens = [];
    this.verticalX = NaN;
    this.horizontalY = NaN;
    this.index = index;
  }

  color(): string {
    return EQUATION_COLORS[this.colorIndex % EQUATION_COLORS.length];
  }
}
