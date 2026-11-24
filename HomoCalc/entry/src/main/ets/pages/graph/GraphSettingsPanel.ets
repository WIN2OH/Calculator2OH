/**
 * 绘图选项设置面板（从 GraphingView 迁出，阶段 2 第三批）。
 *
 * 范围输入使用 `$$` 双向绑定，必须与对应的 @State 同处一个组件；因此本面板自己持有
 * 四个范围输入串、错误态与焦点字段，父组件只提供当前视口/线宽/角度制/主题，并接收
 * 已校验的新视口。视口在面板打开期间变化（缩放、重置）时通过 @Watch 回填。
 */

import { Viewport } from '../../model/graph/Viewport';

@Component
export struct GraphSettingsPanel {
  @Prop isDocked: boolean = false;
  @Prop @Watch('onViewportChanged') viewport: Viewport = new Viewport(-10, 10, -10, 10);
  @Prop lineWidth: number = 2;
  @Prop trigUnit: number = 1;
  @Prop matchAppTheme: boolean = false;
  onRangeChange: (viewport: Viewport) => void = (_viewport: Viewport) => {};
  onLineWidth: (width: number) => void = (_width: number) => {};
  onTrigUnit: (unit: number) => void = (_unit: number) => {};
  onMatchTheme: (match: boolean) => void = (_match: boolean) => {};
  onReset: () => void = () => {};

  @State setXMin: string = '-10';
  @State setXMax: string = '10';
  @State setYMin: string = '-10';
  @State setYMax: string = '10';
  @State setXMinError: boolean = false;
  @State setXMaxError: boolean = false;
  @State setYMinError: boolean = false;
  @State setYMaxError: boolean = false;
  @State focusedRangeField: number = -1;
  @State showLineWidthMenu: boolean = false;
  @State lineWidthButtonWidth: number = 0;

  aboutToAppear(): void {
    this.syncFromViewport();
  }

  private onViewportChanged(): void {
    this.syncFromViewport();
  }

  /** 非编辑状态下把当前视口回填到四个范围输入框（并清除错误态） */
  private syncFromViewport(): void {
    if (this.focusedRangeField !== -1) {
      return;
    }
    this.setXMin = this.formatSettingNumber(this.viewport.xMin);
    this.setXMax = this.formatSettingNumber(this.viewport.xMax);
    this.setYMin = this.formatSettingNumber(this.viewport.yMin);
    this.setYMax = this.formatSettingNumber(this.viewport.yMax);
    this.clearErrors();
  }

  private clearErrors(): void {
    this.setXMinError = false;
    this.setXMaxError = false;
    this.setYMinError = false;
    this.setYMaxError = false;
  }

  private formatSettingNumber(v: number): string {
    if (Number.isInteger(v)) return v.toString();
    return parseFloat(v.toFixed(6)).toString();
  }

  /** 范围字段标签（0=Xmin 1=Xmax 2=Ymin 3=Ymax） */
  private rangeLabel(which: number): Resource {
    switch (which) {
      case 0: return $r('app.string.graph_x_min');
      case 1: return $r('app.string.graph_x_max');
      case 2: return $r('app.string.graph_y_min');
      default: return $r('app.string.graph_y_max');
    }
  }

  private rangeError(which: number): boolean {
    switch (which) {
      case 0: return this.setXMinError;
      case 1: return this.setXMaxError;
      case 2: return this.setYMinError;
      default: return this.setYMaxError;
    }
  }

  private setRangeValue(which: number, v: string): void {
    switch (which) {
      case 0: this.setXMin = v; break;
      case 1: this.setXMax = v; break;
      case 2: this.setYMin = v; break;
      default: this.setYMax = v; break;
    }
    this.applyRangeSettings();
  }

  /** 应用网格范围：仅当四个值都合法且 min<max 时才把新视口交给父组件 */
  private applyRangeSettings(): void {
    const xMin = this.parseSetting(this.setXMin);
    const xMax = this.parseSetting(this.setXMax);
    const yMin = this.parseSetting(this.setYMin);
    const yMax = this.parseSetting(this.setYMax);

    this.setXMinError = isNaN(xMin);
    this.setXMaxError = isNaN(xMax);
    this.setYMinError = isNaN(yMin);
    this.setYMaxError = isNaN(yMax);

    if (this.setXMinError || this.setXMaxError || this.setYMinError || this.setYMaxError) {
      return;
    }
    if (xMin >= xMax || yMin >= yMax) {
      // 范围非法：标记为错误（对应 Windows 的 XError/YError）
      if (xMin >= xMax) { this.setXMinError = true; this.setXMaxError = true; }
      if (yMin >= yMax) { this.setYMinError = true; this.setYMaxError = true; }
      return;
    }

    this.onRangeChange(new Viewport(xMin, xMax, yMin, yMax));
  }

  private parseSetting(text: string): number {
    const trimmed = text.trim();
    if (trimmed.length === 0) return NaN;
    const v = Number(trimmed);
    return (isFinite(v) && !isNaN(v)) ? v : NaN;
  }

  /** 重置视图（父组件负责恢复默认视口，本地输入框同步复位） */
  private resetViewAndSettings(): void {
    this.onReset();
    this.setXMin = '-10';
    this.setXMax = '10';
    this.setYMin = '-10';
    this.setYMax = '10';
    this.clearErrors();
  }

  /** 线条粗细下拉菜单：整行线样 + 当前项强调描边，宽度与下拉按钮一致 */
  @Builder
  lineWidthMenu() {
    Column({ space: 2 }) {
      ForEach([1, 2, 3, 4], (w: number) => {
        Stack({ alignContent: Alignment.Start }) {
          Divider()
            .strokeWidth(w)
            .color(this.lineWidth === w ? $r('app.color.accent_color') : $r('app.color.primary_text'))
            .layoutWeight(1);
          if (this.lineWidth === w) {
            Rect()
              .width(3)
              .height(18)
              .borderRadius(2)
              .fill($r('app.color.accent_color'))
              .clip(true)
              .margin({ left: -11 })
          }
        }
        .width('100%')
        .height(36)
        .padding({ left: 12, right: 12 })
        .borderRadius(6)
        .backgroundColor(this.lineWidth === w ? $r('app.color.active_bar_item_background') : Color.Transparent)
        .borderWidth(0)
        .onClick(() => {
          this.onLineWidth(w);
          this.showLineWidthMenu = false;
        })
        .accessibilityText($r('app.string.graph_a11y_line_width', w));
      }, (w: number) => 'lw' + w.toString());
    }
    .width(this.lineWidthButtonWidth > 0 ? this.lineWidthButtonWidth : 220)
    .padding(6);
  }

  /** 网格范围输入字段：$$ 双向绑定必须内联在 TextInput 上 */
  @Builder
  rangeField(which: number) {
    Column({ space: 2 }) {
      Text(this.rangeLabel(which))
        .fontSize(12)
        .fontColor($r('app.color.secondary_text'))
        .width('100%');
      if (which === 0) {
        TextInput({ text: $$this.setXMin })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.accent_color') } : { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.muted_text') })
          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : { style: CancelButtonStyle.INVISIBLE })
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else if (which === 1) {
        TextInput({ text: $$this.setXMax })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.accent_color') } : { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.muted_text') })
          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : { style: CancelButtonStyle.INVISIBLE })
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else if (which === 2) {
        TextInput({ text: $$this.setYMin })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.accent_color') } : { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.muted_text') })
          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : { style: CancelButtonStyle.INVISIBLE })
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else {
        TextInput({ text: $$this.setYMax })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.accent_color') } : { top: $r('app.color.button_outline'), left: $r('app.color.button_outline'), right: $r('app.color.button_outline'), bottom: $r('app.color.muted_text') })
          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : { style: CancelButtonStyle.INVISIBLE })
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      }
    }
    .layoutWeight(1);
  }

  /** 角度单位选项：在 builder 内部直接读取 @Prop，保证选中态随状态刷新 */
  @Builder
  unitOption(unit: number, label: Resource) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor(this.trigUnit === unit ? Color.White : $r('app.color.primary_text'));
    }
    .height(38)
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .borderRadius(6)
    .borderWidth(this.trigUnit === unit ? 0 : 1)
    .borderColor($r('app.color.button_outline'))
    .backgroundColor(this.trigUnit === unit ? $r('app.color.accent_color') : $r('app.color.function_background'))
    .onClick(() => { this.onTrigUnit(unit); })
    .accessibilityText(label);
  }

  /** 图形主题选项：同样在 builder 内部读取 @Prop */
  @Builder
  themeOption(match: boolean, label: Resource) {
    Row({ space: 8 }) {
      Stack() {
        Circle({ width: 16, height: 16 })
          .fill(this.matchAppTheme === match ? $r('app.color.accent_color') : Color.Transparent)
          .stroke($r('app.color.button_outline'))
          .strokeWidth(1);
        if (this.matchAppTheme === match) {
          Circle({ width: 6, height: 6 })
            .fill(Color.White);
        }
      }
      .width(18)
      .height(18);

      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.primary_text'));
    }
    .padding({ top: 4, bottom: 4 })
    .onClick(() => { this.onMatchTheme(match); })
    .accessibilityText(label);
  }

  build() {
    Scroll() {
      Column({ space: 4 }) {
        Text($r('app.string.graph_options'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary_text'))
          .width('100%')
          .margin({ bottom: 8 });

        // ---------- 网格 ----------
        Row() {
          Text($r('app.string.graph_grid'))
            .fontSize(12)
            .fontColor($r('app.color.secondary_text'));
          Blank();
          Row() {
            Text($r('app.string.graph_a11y_reset_view'))
              .fontSize(12)
              .fontColor($r('app.color.accent_color'));
          }
          .padding({ left: 6, right: 2, top: 2, bottom: 2 })
          .onClick(() => { this.resetViewAndSettings(); })
          .accessibilityText($r('app.string.graph_a11y_reset_view'));
        }
        .width('100%')
        .margin({ bottom: 6 });

        Row({ space: 10 }) {
          this.rangeField(0);
          this.rangeField(1);
        }
        .width('100%');

        Row({ space: 10 }) {
          this.rangeField(2);
          this.rangeField(3);
        }
        .width('100%')
        .margin({ top: 8 });

        // ---------- 单位 ----------
        Text($r('app.string.graph_units'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        Row({ space: 8 }) {
          this.unitOption(1, $r('app.string.graph_radians'));
          this.unitOption(2, $r('app.string.graph_degrees'));
          this.unitOption(3, $r('app.string.graph_grads'));
        }
        .width('100%');

        // ---------- 线条粗细 ----------
        Text($r('app.string.graph_line_width'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        // 下拉按钮：显示当前粗细线样，点击弹出菜单（对齐 Windows 原版形式）
        Row() {
          Divider()
            .strokeWidth(this.lineWidth)
            .color($r('app.color.primary_text'))
            .layoutWeight(1);
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(14)
            .fontColor([$r('app.color.secondary_text')])
            .margin({ left: 12 });
        }
        .width('100%')
        .height(36)
        .padding({ left: 12, right: 10 })
        .borderRadius(6)
        .borderWidth(1)
        .borderColor($r('app.color.button_outline'))
        .backgroundColor($r('app.color.function_background'))
        .onAreaChange((_old: Area, newArea: Area) => { this.lineWidthButtonWidth = newArea.width as number; })
        .onClick(() => { this.showLineWidthMenu = !this.showLineWidthMenu; })
        .bindPopup(this.showLineWidthMenu, {
          builder: this.lineWidthMenu(),
          placement: Placement.Bottom,
          popupColor: $r('app.color.card_background'),
          enableArrow: false,
          autoCancel: true,
          onStateChange: (e) => { this.showLineWidthMenu = e.isVisible; }
        })
        .accessibilityText($r('app.string.graph_a11y_line_width', this.lineWidth));

        // ---------- 图形主题 ----------
        Text($r('app.string.graph_theme'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        Column({ space: 8 }) {
          this.themeOption(false, $r('app.string.graph_always_light'));
          this.themeOption(true, $r('app.string.graph_match_app_theme'));
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start);
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 20 });
    }
    .width('100%')
    // 宽屏弹窗限宽，紧凑半模态占满宽度
    .constraintSize(this.isDocked ? { maxWidth: 460, maxHeight: 640 } : { maxHeight: 700 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring);
  }
}
