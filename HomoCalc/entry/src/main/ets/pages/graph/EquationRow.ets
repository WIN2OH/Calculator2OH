/**
 * 单条方程输入行（颜色开关 + 输入框 + 分析/样式/删除按钮）。
 *
 * 从 GraphingView 迁出（阶段 2）：只依赖 EquationItem 与渲染器的线型工具，
 * 通过回调与页面通信。
 */

import { TIPS_NO_ARROW } from '../../utils/Tips';
import { deviceInfo } from '@kit.BasicServicesKit';
import { EQUATION_COLORS, EQUATION_LINE_STYLES, EquationItem } from './EquationModel';
import { equationLineDash } from '../../model/graph/GraphRenderer';

@Component
export struct EquationRow {
  @ObjectLink item: EquationItem;
  @Prop isActive: boolean = false;
  /** 是否为列表末行：原版仅末行的空行（预留新方程行）置灰去编号 */
  @Prop isLast: boolean = false;
  /** 触摸/无鼠标设备：方程行操作按钮常驻，不依赖 hover */
  @Prop persistentActions: boolean = false;
  /** 外部触摸画布时递增，通知当前行退出编辑态 */
  @Prop @Watch('onForceExitEditing') exitEditingToken: number = 0;
  @State iconHovered: boolean = false;
  @State rowHovered: boolean = false;
  @State isEditing: boolean = false;
  @State showStylePopup: boolean = false;
  @State showStyleChoices: boolean = false;
  @State styleButtonWidth: number = 0;
  onStyleChanged: () => void = () => {};
  onEdited: (id: number) => void = (_id: number) => {};
  onCaretChange: (id: number, caret: number) => void = (_id: number, _caret: number) => {};
  onToggleVisible: (id: number) => void = (_id: number) => {};
  onAnalyze: (id: number) => void = (_id: number) => {};
  onRowFocus: (id: number) => void = (_id: number) => {};
  onRowBlur: (id: number) => void = (_id: number) => {};
  onDelete: (id: number) => void = (_id: number) => {};

  /** 预留新方程行：末行且内容为空，图标置灰去编号 */
  private isReservedRow(): boolean {
    return this.item.text.length === 0 && this.isLast;
  }

  private showRowActions(): boolean {
    if (this.isReservedRow()) return false;
    if (deviceInfo.deviceType === '2in1') {
      if (this.persistentActions) return !this.isEditing;
      return this.rowHovered || this.showStylePopup;
    }
    return !this.isEditing;
  }

  private onForceExitEditing(): void {
    this.isEditing = false;
    this.showStylePopup = false;
    this.showStyleChoices = false;
  }

  private enterEditing(): void {
    if (this.isEditing) return;
    this.isEditing = true;
    this.showStylePopup = false;
    this.onRowFocus(this.item.id);
  }

  private clearExpression(): void {
    this.item.text = '';
    this.item.caret = 0;
    this.item.pendingCaret = -1;
    this.onEdited(this.item.id);
    this.item.controller.caretPosition(0);
  }

  private lineStyleLabel(style: string): Resource {
    if (style === 'dash') return $r('app.string.graph_style_dash');
    if (style === 'dot') return $r('app.string.graph_style_dot');
    return $r('app.string.graph_style_solid');
  }

  @Builder
  linePreview(style: string) {
    Line()
      .width('100%')
      .height(8)
      .startPoint([0, 4])
      .endPoint([180, 4])
      .stroke($r('app.color.primary_text'))
      .strokeWidth(2)
      .strokeDashArray(equationLineDash(style, 2))
  }

  @Builder
  lineStyleMenu() {
    Column({ space: 2 }) {
      ForEach(EQUATION_LINE_STYLES, (style: string) => {
        Stack({ alignContent: Alignment.Start }) {
          this.linePreview(style);
          if (this.item.lineStyle === style) {
            Rect()
              .width(3)
              .height(18)
              .borderRadius(2)
              .fill($r('app.color.accent_color'))
              .margin({ left: -11 })
          }
        }
        .id('equationLineStyle_' + style)
        .width('100%')
        .height(36)
        .padding({ left: 12, right: 12 })
        .borderRadius(6)
        .backgroundColor(this.item.lineStyle === style ? $r('app.color.active_bar_item_background') : Color.Transparent)
        .onClick(() => {
          this.item.lineStyle = style;
          this.showStyleChoices = false;
          this.onStyleChanged();
        })
        .accessibilityText(this.lineStyleLabel(style))
        .accessibilitySelected(this.item.lineStyle === style)
      }, (style: string) => style)
    }
    .width(this.styleButtonWidth > 0 ? this.styleButtonWidth : 256)
    .padding(6)
  }

  @Builder
  stylePanel() {
    Column({ space: 12 }) {
      Text($r('app.string.graph_line_options'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.primary_text'))
        .width('100%')
      Text($r('app.string.graph_line_color'))
        .fontSize(14)
        .fontColor($r('app.color.secondary_text'))
        .width('100%')
      Grid() {
        ForEach(EQUATION_COLORS, (color: string, index: number) => {
          GridItem() {
            Stack() {
              Circle()
                .width(26)
                .height(26)
                .fill(color)
            }
            .width(32)
            .height(32)
            .borderRadius(16)
            .borderWidth(this.item.colorIndex === index ? 2 : 0)
            .borderColor($r('app.color.primary_text'))
            .id('equationColor' + index.toString())
            .onClick(() => {
              this.item.colorIndex = index;
              this.onStyleChanged();
            })
            .accessibilityText($r('app.string.graph_color_number', index + 1))
            .accessibilitySelected(this.item.colorIndex === index)
          }
        }, (color: string) => color)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsTemplate('1fr 1fr')
      .columnsGap(4)
      .rowsGap(8)
      .height(72)
      .width('100%')
      Text($r('app.string.graph_line_style'))
        .fontSize(14)
        .fontColor($r('app.color.secondary_text'))
        .width('100%')
      Row({ space: 12 }) {
        Row() { this.linePreview(this.item.lineStyle); }
          .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.secondary_text')])
      }
      .id('equationLineStyle')
      .width('100%')
      .height(32)
      .padding({ left: 10, right: 10 })
      .borderRadius(4)
      .borderWidth(1)
      .borderColor($r('app.color.button_outline'))
      .enabled(!this.item.isInequality)
      .opacity(this.item.isInequality ? 0.4 : 1)
      .onAreaChange((_old: Area, area: Area) => { this.styleButtonWidth = area.width as number; })
      .onClick(() => { this.showStyleChoices = !this.showStyleChoices; })
      .bindPopup(this.showStyleChoices, {
        builder: this.lineStyleMenu(),
        placement: Placement.Bottom,
        popupColor: $r('app.color.card_background'),
        enableArrow: false,
        autoCancel: true,
        onStateChange: (event) => { this.showStyleChoices = event.isVisible; }
      })
      .accessibilityText(this.lineStyleLabel(this.item.lineStyle))
    }
    .width(288)
    .padding(16)
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack() {
      // 表达式输入框
      TextInput({ text: this.item.text, controller: this.item.controller, placeholder: $r('app.string.graph_expr_placeholder') })
        .id('equationInput' + this.item.id.toString())
        .fontSize(16)
        .fontColor($r('app.color.primary_text'))
        .placeholderColor($r('app.color.muted_text'))
        .placeholderFont({ size: 16 })
        .padding({ left: 40, right: this.isEditing ? 36 : this.showRowActions() ? 112 : 12 })
        .backgroundColor(
          !this.item.valid && this.item.text.length > 0 ? '#20FF0000' :
          this.isActive ? $r('app.color.key_background') : $r('app.color.function_background')
        )
        .borderRadius(6)
        .borderWidth(this.isActive ? 1 : 0)
        .borderColor(!this.item.valid && this.item.text.length > 0 ? Color.Red : this.isReservedRow() ? $r('app.color.divider_color') : this.item.color())
        .height(36)
        .layoutWeight(1)
        .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
        .onTextSelectionChange((_start: number, selectionEnd: number) => {
          // 程序化修改 text 会把光标重置到末尾；恢复期间以 pendingCaret 为准，
          // 避免选中事件把 caret 覆盖成末尾导致后续插入位置错误
          this.item.caret = this.item.pendingCaret >= 0 ? this.item.pendingCaret : selectionEnd;
          this.onCaretChange(this.item.id, this.item.caret);
        })
        .onChange((value: string) => {
          this.item.text = value;
          if (this.item.caret > value.length) this.item.caret = value.length;
          this.onEdited(this.item.id);
        })
        .onClick(() => { this.enterEditing(); })
        .onFocus(() => {
          if (deviceInfo.deviceType !== '2in1') this.enterEditing();
        })
        .onBlur(() => {
          this.isEditing = false;
          this.onRowBlur(this.item.id);
        })
        .accessibilityText($r('app.string.graph_a11y_expr_input'));
      // 颜色开关按钮：点击切换该曲线显示/隐藏；右下角显示序号。
      // 仅列表末行的空行（预留新方程行）图标置灰且不显示编号，对齐原版
      Stack() {
        if (this.iconHovered && !this.isReservedRow()) {
          // 图标表达点击后的操作：当前可见时隐藏，当前隐藏时显示。
          SymbolGlyph(this.item.visible ? $r('sys.symbol.eye_slash') : $r('sys.symbol.eye'))
            .fontSize(22)
            .fontColor([this.item.visible ? Color.White : $r('app.color.muted_text')])
        } else {
          Text('f')
            .fontSize(18)
            .fontStyle(FontStyle.Italic)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isReservedRow() || !this.item.visible ? $r('app.color.muted_text') : Color.White)
            .margin({ bottom: 6 })
          if (!this.isReservedRow()) {
            Text(this.item.index.toString())
              .fontSize(9)
              .fontWeight(FontWeight.Normal)
              .fontColor(this.item.visible ? Color.White : $r('app.color.muted_text'))
              .position({ x: '100%', y: '100%' })
              .markAnchor({ x: '100%', y: '100%' })
              .translate({ x: -4, y: -2 })
          }
        }
      }
      .id('equationVisibility' + this.item.id.toString())
      .width(36)
      .height(36)
      .borderRadius(6)
      .backgroundColor(this.isReservedRow() || !this.item.visible ? $r('app.color.divider_color') : this.item.color())
      .alignContent(Alignment.Center)
      .onHover((isHover: boolean) => { this.iconHovered = isHover; })
      .onClick(() => {
        if (!this.isReservedRow()) { this.onToggleVisible(this.item.id); }
      })
      .bindTips(this.item.visible ? $r('app.string.tooltip_hide_equation') : $r('app.string.tooltip_show_equation'), TIPS_NO_ARROW)
      .accessibilityText(this.isReservedRow() || !this.item.visible ? $r('app.string.graph_a11y_show_function') : $r('app.string.graph_a11y_hide_function'));
      Row({ space: 2 }) {
        if (!this.item.valid && this.item.text.length > 0 && !this.isEditing) {
          SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
            .fontSize(16)
            .fontColor(['#E81123'])
            .accessibilityText($r('app.string.graph_a11y_expr_invalid'))
        }
        if (this.showRowActions()) {
          // 分析功能下一阶段接入，本轮仅提供入口图标。
          Row() {
            SymbolGlyph($r('sys.symbol.bolt'))
              .fontSize(18)
              .fontColor([$r('app.color.secondary_text')])
          }
          .id('equationAnalyze' + this.item.id.toString())
          .width(32).height(32).justifyContent(FlexAlign.Center)
          .onClick(() => { this.onAnalyze(this.item.id); })
          .bindTips($r('app.string.graph_analyze_function'), TIPS_NO_ARROW)
          .accessibilityText($r('app.string.graph_analyze_function'))
          Row() {
            SymbolGlyph($r('sys.symbol.paintpalette'))
              .fontSize(18)
              .fontColor([this.showStylePopup ? Color.White : $r('app.color.secondary_text')])
          }
          .id('equationStyle' + this.item.id.toString())
          .width(32).height(32).justifyContent(FlexAlign.Center)
          .borderRadius(4)
          .backgroundColor(this.showStylePopup ? this.item.color() : Color.Transparent)
          .onClick(() => {
            this.showStylePopup = !this.showStylePopup;
          })
          .bindPopup(this.showStylePopup, {
            builder: this.stylePanel(),
            placement: Placement.Bottom,
            popupColor: $r('app.color.card_background'),
            enableArrow: false,
            autoCancel: true,
            onStateChange: (event) => {
              this.showStylePopup = event.isVisible;
              if (!event.isVisible) this.showStyleChoices = false;
            }
          })
          .bindTips($r('app.string.graph_line_options'), TIPS_NO_ARROW)
          .accessibilityText($r('app.string.graph_line_options'))
          Row() {
            SymbolGlyph($r('sys.symbol.trash'))
              .fontSize(18)
              .fontColor([$r('app.color.secondary_text')])
          }
          .id('equationDelete' + this.item.id.toString())
          .width(32).height(32).justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.onDelete(this.item.id);
          })
          .bindTips($r('app.string.tooltip_remove_equation'), TIPS_NO_ARROW)
          .accessibilityText($r('app.string.graph_a11y_delete_function'))
        } else if (this.isEditing && this.item.text.length > 0) {
          Row() {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(18)
              .fontColor([$r('app.color.muted_text')])
          }
          .id('equationClear' + this.item.id.toString())
          .width(32).height(32).justifyContent(FlexAlign.Center)
          .focusable(false)
          .onClick(() => {
            this.clearExpression();
          })
          .bindTips($r('app.string.graph_clear_expression'), TIPS_NO_ARROW)
          .accessibilityText($r('app.string.graph_clear_expression'))
        }
      }
      .width(this.showRowActions() ? 112 : this.isEditing ? 36 : 0)
      .height(36)
      .padding({ right: 4 })
      .position({ x: '100%', y: 0 })
      .markAnchor({ x: '100%', y: 0 })
      .translate({ x: -4, y: 0 })

    }
    .width('100%')
    .onHover((hovered: boolean) => { this.rowHovered = hovered; })
    .alignContent(Alignment.Start);
  }
}
