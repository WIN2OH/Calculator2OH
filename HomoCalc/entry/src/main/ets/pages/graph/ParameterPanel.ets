/**
 * 绘图自定义参数面板（对齐 Windows 计算器参数滑块）。
 *
 * 每个参数一行：名称 + 数值输入 + 滑块 + 最小值/步骤/最大值。
 * 数值与范围由 GraphingView 持有（并写入引擎），本组件只负责输入草稿与校验；
 * 参数值变化经回调上抛，父组件重建数组后通过 @Prop 回流。
 *
 * 注意：ArkUI 的 ForEach 以参数名为 key，父组件替换数组时不会重建已存在的行，
 * 因此本行以本地 sliderValue/sliderMin/sliderMax/sliderStep 为渲染源，
 * 仅在创建（aboutToAppear）或显式外部刷新时从 @Prop 回填，避免输入被旧 @Prop 覆盖。
 */

import { formatParameterNumber, ParameterState, snapParameterValue } from '../../model/graph/Parameters';

@Component
export struct ParameterRow {
  @Prop name: string = '';
  @Prop @Watch('syncFromProps') value: number = 1;
  @Prop @Watch('syncFromProps') min: number = -5;
  @Prop @Watch('syncFromProps') max: number = 5;
  @Prop @Watch('syncFromProps') step: number = 0.1;
  /** 范围字段是否展开（默认收起，对齐原版 chevron；由 ParameterPanel 单开管理） */
  @Prop rangeExpanded: boolean = false;
  onValueChange: (name: string, value: number) => void = (_name: string, _value: number) => {};
  onRangeChange: (name: string, min: number, max: number, step: number) => void =
    (_name: string, _min: number, _max: number, _step: number) => {};
  onToggleExpand: () => void = () => {};

  @State valueText: string = '1';
  @State minText: string = '-5';
  @State maxText: string = '5';
  @State stepText: string = '0.1';
  @State sliderValue: number = 1;
  @State sliderMin: number = -5;
  @State sliderMax: number = 5;
  @State sliderStep: number = 0.1;
  /** 当前编辑中的字段：0=值 1=最小值 2=步骤 3=最大值；-1 表示无 */
  @State focusedField: number = -1;
  @State rangeError: boolean = false;
  /** 滑块拖动的悬浮气泡：自带 showTips 无法调整样式，这里自绘 */
  @State sliderWidth: number = 0;
  @State tipVisible: boolean = false;
  @State tipText: string = '1';
  /** 松手后短暂保留气泡，避免抬手瞬间闪烁消失 */
  private tipTimer: number = -1;

  aboutToDisappear(): void {
    if (this.tipTimer >= 0) {
      clearTimeout(this.tipTimer);
      this.tipTimer = -1;
    }
  }

  private showTip(text: string): void {
    if (this.tipTimer >= 0) {
      clearTimeout(this.tipTimer);
      this.tipTimer = -1;
    }
    this.tipText = text;
    this.tipVisible = true;
  }

  private scheduleHideTip(): void {
    if (this.tipTimer >= 0) {
      clearTimeout(this.tipTimer);
    }
    this.tipTimer = setTimeout(() => {
      this.tipVisible = false;
      this.tipTimer = -1;
    }, 600);
  }

  aboutToAppear(): void {
    this.resetFromProps();
  }

  /** @Prop 变化（通常是组件重建）时整体回填 */
  private syncFromProps(): void {
    if (this.focusedField === -1) {
      this.resetFromProps();
    }
  }

  private resetFromProps(): void {
    this.sliderMin = this.min;
    this.sliderMax = this.max;
    this.sliderStep = this.step;
    this.sliderValue = this.clampToRange(this.value);
    this.valueText = this.formatNumber(this.sliderValue);
    this.minText = this.formatNumber(this.min);
    this.stepText = this.formatNumber(this.step);
    this.maxText = this.formatNumber(this.max);
    this.rangeError = false;
  }

  private clampToRange(v: number): number {
    if (isNaN(v) || !isFinite(v)) {
      return this.sliderMin;
    }
    return Math.min(Math.max(v, this.sliderMin), this.sliderMax);
  }

  private formatNumber(v: number): string {
    return formatParameterNumber(v);
  }

  /** 输入框数值解析：空串/非法输入返回 NaN（Number('') 会变成 0，必须显式排除） */
  private parseNumber(text: string): number {
    const trimmed: string = text.trim();
    if (trimmed === '') {
      return NaN;
    }
    return Number(trimmed);
  }

  /**
   * 数值输入：合法即生效；超出滑块范围时把对应边界扩到该值（对齐原版，
   * 原版不会拒绝越界输入，而是扩展 Min/Max）。
   */
  private commitValue(): boolean {
    const v: number = this.parseNumber(this.valueText);
    if (isNaN(v) || !isFinite(v)) {
      return false;
    }
    let nextMin: number = this.sliderMin;
    let nextMax: number = this.sliderMax;
    if (v < nextMin) {
      nextMin = v;
    }
    if (v > nextMax) {
      nextMax = v;
    }
    if (nextMin !== this.sliderMin || nextMax !== this.sliderMax) {
      this.sliderMin = nextMin;
      this.sliderMax = nextMax;
      this.minText = this.formatNumber(nextMin);
      this.maxText = this.formatNumber(nextMax);
      this.onRangeChange(this.name, nextMin, nextMax, this.sliderStep);
    }
    this.sliderValue = v;
    this.onValueChange(this.name, v);
    return true;
  }

  /**
   * 范围输入：step > 0 且三值都是数字才生效；最小值与最大值互相越界时
   * 按原版规则自动调整另一端（Min ≥ Max → Max = Min + 10，反之 Min = Max − 10）。
   * field：1=最小值 2=步骤 3=最大值。
   */
  private commitRange(field: number): boolean {
    const min: number = this.parseNumber(this.minText);
    const max: number = this.parseNumber(this.maxText);
    const step: number = this.parseNumber(this.stepText);
    const valid: boolean = !isNaN(min) && !isNaN(max) && !isNaN(step) &&
      isFinite(min) && isFinite(max) && isFinite(step) && step > 0;
    this.rangeError = !valid;
    if (!valid) {
      return false;
    }
    let nextMin: number = min;
    let nextMax: number = max;
    if (nextMin >= nextMax) {
      if (field === 3) {
        nextMin = nextMax - 10;
      } else {
        nextMax = nextMin + 10;
      }
    }
    this.sliderMin = nextMin;
    this.sliderMax = nextMax;
    this.sliderStep = step;
    this.minText = this.formatNumber(nextMin);
    this.maxText = this.formatNumber(nextMax);
    this.stepText = this.formatNumber(step);
    this.onRangeChange(this.name, nextMin, nextMax, step);
    // 新范围可能夹紧当前值：同步本地滑块并回传，保持与父组件一致
    const clamped: number = this.clampToRange(this.sliderValue);
    if (clamped !== this.sliderValue) {
      this.sliderValue = clamped;
      this.valueText = this.formatNumber(clamped);
      this.onValueChange(this.name, clamped);
    }
    return true;
  }

  private restoreRangeText(): void {
    this.minText = this.formatNumber(this.sliderMin);
    this.stepText = this.formatNumber(this.sliderStep);
    this.maxText = this.formatNumber(this.sliderMax);
    this.rangeError = false;
  }

  private inputBorderColor(field: number): ResourceColor {
    if (this.rangeError && field > 0) {
      return Color.Red;
    }
    return this.focusedField === field ? $r('app.color.accent_color') : $r('app.color.button_outline');
  }

  /** 滑块气泡的水平位置：跟随滑块圆心，并限制在轨道宽度内 */
  private sliderTipLeft(): number {
    // onAreaChange 返回的是滑轨宽度；圆心相对轨道两端还有 block/2 + 边框的偏移
    const inset: number = 15;
    const span: number = this.sliderMax - this.sliderMin;
    const ratio: number = span > 0 ? (this.sliderValue - this.sliderMin) / span : 0;
    const center: number = inset + this.sliderWidth * ratio;
    const nodeWidth: number = this.sliderWidth + inset * 2;
    return Math.max(0, Math.min(Math.max(0, nodeWidth - 64), center - 32));
  }

  @Builder
  rangeField(label: Resource, field: number) {
    Row({ space: 2 }) {
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.secondary_text'))
      if (field === 1) {
        TextInput({ text: $$this.minText })
          .fontSize(13)
          .fontColor($r('app.color.primary_text'))
          .height(32)
          .width("auto")
          .padding({ left: 8, right: 8 })
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .borderWidth(1)
          .borderColor({bottom:this.inputBorderColor(field),top:Color.Transparent,left:Color.Transparent,right:Color.Transparent})
          .onSubmit(() => { if (!this.commitRange(1)) { this.restoreRangeText(); } })
          .onFocus(() => { this.focusedField = 1; })
          .onBlur(() => {
            if (this.focusedField === 1) {
              this.focusedField = -1;
              if (!this.commitRange(1)) {
                this.restoreRangeText();
              }
            }
          })
          .accessibilityText(label);
      } else if (field === 2) {
        TextInput({ text: $$this.stepText })
          .fontSize(13)
          .fontColor($r('app.color.primary_text'))
          .height(32)
          .width("auto")
          .padding({ left: 8, right: 8 })
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .borderWidth(1)
          .borderColor({bottom:this.inputBorderColor(field),top:Color.Transparent,left:Color.Transparent,right:Color.Transparent})
          .onSubmit(() => { if (!this.commitRange(2)) { this.restoreRangeText(); } })
          .onFocus(() => { this.focusedField = 2; })
          .onBlur(() => {
            if (this.focusedField === 2) {
              this.focusedField = -1;
              if (!this.commitRange(2)) {
                this.restoreRangeText();
              }
            }
          })
          .accessibilityText(label);
      } else {
        TextInput({ text: $$this.maxText })
          .fontSize(13)
          .fontColor($r('app.color.primary_text'))
          .height(32)
          .width("auto")
          .padding({ left: 8, right: 8 })
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .borderWidth(1)
          .borderColor({bottom:this.inputBorderColor(field),top:Color.Transparent,left:Color.Transparent,right:Color.Transparent})
          .onSubmit(() => { if (!this.commitRange(3)) { this.restoreRangeText(); } })
          .onFocus(() => { this.focusedField = 3; })
          .onBlur(() => {
            if (this.focusedField === 3) {
              this.focusedField = -1;
              if (!this.commitRange(3)) {
                this.restoreRangeText();
              }
            }
          })
          .accessibilityText(label);
      }
    }
    .align(Alignment.Center)
    .justifyContent(field === 1 ? FlexAlign.Start : field === 3 ? FlexAlign.End : FlexAlign.Center)
    .width("auto")
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(this.name)
          .fontSize(16)
          .fontStyle(FontStyle.Italic)
          .fontColor($r('app.color.primary_text'))
          .width(20);
        Text('=')
          .fontSize(16)
          .fontColor($r('app.color.secondary_text'));
        TextInput({ text: $$this.valueText })
          .textAlign(TextAlign.Center)
          .fontStyle(FontStyle.Italic)
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .height(32)
          .width('auto')
          .padding({ left: 8, right: 8 })
          .backgroundColor(Color.Transparent)
          .borderRadius(0)
          .borderWidth(1)
          .borderColor({bottom:this.inputBorderColor(0),top:Color.Transparent,left:Color.Transparent,right:Color.Transparent})
          .onSubmit(() => {
            this.commitValue();
            this.valueText = this.formatNumber(this.sliderValue);
          })
          .onFocus(() => { this.focusedField = 0; })
          .onBlur(() => {
            if (this.focusedField === 0) {
              this.focusedField = -1;
              // 非法输入回退到最近一次生效的值；合法输入规范化显示
              this.commitValue();
              this.valueText = this.formatNumber(this.sliderValue);
            }
          })
          .accessibilityText($r('app.string.graph_a11y_param_value', this.name));
      }
      .width('100%');

      Stack({ alignContent: Alignment.TopStart }) {
        Slider({ value: this.sliderValue, min: this.sliderMin, max: this.sliderMax, step: this.sliderStep, style: SliderStyle.OutSet })
          .width('100%')
          .height(28)
          .trackThickness(4)
          .selectedColor($r('app.color.accent_color'))
          .blockColor($r('app.color.accent_color'))
          .trackColor($r('app.color.divider_color'))
          .blockBorderColor($r('sys.color.comp_common_contrary'))
          .blockBorderWidth(3)
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.showTip(this.formatNumber(this.sliderValue));
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.scheduleHideTip();
            }
          })
          .onChange((v: number, mode: SliderChangeMode) => {
            // 吸附到 step 网格，避免 5.400001 这类浮点尾差写进数值框和引擎
            const snapped: number = snapParameterValue(v, this.sliderMin, this.sliderStep);
            this.sliderValue = snapped;
            this.valueText = this.formatNumber(snapped);
            this.onValueChange(this.name, snapped);
            if (mode === SliderChangeMode.End) {
              this.scheduleHideTip();
            } else {
              this.showTip(this.formatNumber(snapped));
            }
          })
          .accessibilityText($r('app.string.graph_a11y_param_slider', this.name));

        // 拖动/点按滑块时的数值气泡（替代样式不可控的系统 showTips）
        if (this.tipVisible) {
          Text(this.tipText)
            .fontSize(13)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .backdropBlur(100)
            .borderRadius(6)
            .borderWidth(1)
            .borderColor($r('app.color.button_outline'))
            .shadow({ radius: 6, color: 'rgba(0, 0, 0, 0.18)', offsetY: 2 })
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .position({ x: this.sliderTipLeft(), y: -30 })
            .animation({
              duration: 200,
              curve: Curve.Smooth
            })
            .hitTestBehavior(HitTestMode.None);
        }
      }
      .width('100%')
      .height(28)
      // 以整条滑块的宽度（而非滑轨内容宽）计算滑块圆心，气泡才能对准滑块
      .onAreaChange((_oldValue: Area, newValue: Area) => {
        this.sliderWidth = Number(newValue.width);
      });

      // 折叠/展开范围：chevron 居中放在滑块下方（对齐原版）
      Row() {
        Button(){
          SymbolGlyph(this.rangeExpanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
            .fontSize(16)
            .fontColor([$r('app.color.secondary_text')])
            .padding({top:4,bottom:4,left:8,right:8})
            .onClick(() => { this.onToggleExpand(); })
            .accessibilityText(this.rangeExpanded
              ? $r('app.string.graph_a11y_param_collapse', this.name)
              : $r('app.string.graph_a11y_param_expand', this.name));
        }
        .borderRadius(6)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .type(ButtonType.Normal)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: -4, bottom: -2 });

      // 范围设置：默认收起，点击滑块下方的 chevron 展开（原版一次只展开一个参数）
      if (this.rangeExpanded) {
        Row({ space: 0 }) {
          this.rangeField($r('app.string.graph_param_min'), 1);
          Blank()
          this.rangeField($r('app.string.graph_param_step'), 2);
          Blank()
          this.rangeField($r('app.string.graph_param_max'), 3);
        }
        .width('100%');
      }
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .backgroundColor($r('app.color.function_background'))
    .borderRadius(8)
    .borderWidth(1)
    .borderColor($r('app.color.button_outline'))
    .onClick(() => { this.onToggleExpand(); });
  }
}

@Component
export struct ParameterPanel {
  @Prop parameters: ParameterState[] = [];
  /** 当前展开范围字段的参数名（空 = 全部收起；一次只展开一个，对齐原版 chevron） */
  @State expandedName: string = '';
  onValueChange: (name: string, value: number) => void = (_name: string, _value: number) => {};
  onRangeChange: (name: string, min: number, max: number, step: number) => void =
    (_name: string, _min: number, _max: number, _step: number) => {};

  private toggleExpanded(name: string): void {
    this.expandedName = this.expandedName === name ? '' : name;
  }

  build() {
    Column({ space: 10 }) {
      ForEach(this.parameters, (param: ParameterState) => {
        ParameterRow({
          name: param.name,
          value: param.value,
          min: param.min,
          max: param.max,
          step: param.step,
          rangeExpanded: this.expandedName === param.name,
          onValueChange: (name: string, value: number) => { this.onValueChange(name, value); },
          onRangeChange: (name: string, min: number, max: number, step: number) => {
            this.onRangeChange(name, min, max, step);
          },
          onToggleExpand: () => { this.toggleExpanded(param.name); }
        })
      }, (param: ParameterState) => param.name + (this.expandedName === param.name ? ':open' : ''));
    }
    .width('100%')
    .padding({ left: 12, right: 12, bottom: 8 });
  }
}
