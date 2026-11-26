import { TIPS_NO_ARROW } from '../utils/Tips';
import { groupDecimalDigits } from '../model/NumberDisplay';
import { HistorySheetContent } from './HistoryPanel';
import { HistoryEntry } from '../model/HistoryEntry';
import { keyAccessibilityLabel, MEMORY_ACCESSIBILITY } from './A11yLabels';
import { resolveEngineDisplay } from './EngineText';

@Component
export struct ScientificView {
  @Prop display: string = '0';
  @Prop expression: string = '';
  @Prop hasMemory: boolean = false;
  @Prop isDocked: boolean = false;
  @Prop isUltraWide: boolean = false;
  @Prop angleMode: string = 'DEG';
  @Prop fEActive: boolean = false;
  @Prop scientificShift: boolean = false;
  @Prop trigShift: boolean = false;
  @Prop trigHyp: boolean = false;
  @Prop showTrigFlyout: boolean = false;
  @Prop showFuncFlyout: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  @Prop history: HistoryEntry[] = [];
  @Prop memoryStack: string[] = [];
  @Link isHistorySheetOpen: boolean;
  @Link sidePaneTab: string;
  onKeyClick: (label: string) => void = (_label: string) => {};
  onScientificKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onToggleAngleMode: () => void = () => {};
  onToggleScientificNotation: () => void = () => {};
  onToggleScientificShift: () => void = () => {};
  onToggleTrigShift: () => void = () => {};
  onToggleTrigHyp: () => void = () => {};
  onToggleTrigFlyout: () => void = () => {};
  onToggleFuncFlyout: () => void = () => {};
  onFuncFlyoutKey: (label: string) => void = (_label: string) => {};
  onMemoryClear: () => void = () => {};
  onMemoryRecall: () => void = () => {};
  onMemoryAdd: () => void = () => {};
  onMemorySubtract: () => void = () => {};
  onMemoryStore: () => void = () => {};
  onOpenMemoryPanel: () => void = () => {};
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};

  @Builder
  scientificKeypad() {
    Column({ space: 4 }) {
      this.operatorPanelRow();
      // 第 0 行：2nd + π e C ⌫
      Row({ space: 4 }) {
        Button('2ⁿᵈ')
          .fontSize(14)
          .fontColor(this.scientificShift ? Color.White : $r('app.color.primary_text'))
          .backgroundColor(this.scientificShift ? $r('app.color.accent_color') : $r('app.color.function_background'))
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .borderRadius(5)
          .layoutWeight(1)
          .height('100%')
          .onClick(() => this.onToggleScientificShift())
          .accessibilityText(this.scientificShift ? $r('app.string.sci_a11y_2nd_on') : $r('app.string.sci_a11y_2nd_off'));
        this.scientificKey('π', 'scientific');
        this.scientificKey('e', 'scientific');
        this.scientificKey('C', 'operator');
        this.scientificKey('⌫', 'operator');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 1 行：x²/x³、1/x、abs、exp、mod
      Row({ space: 4 }) {
        this.funcKeyWithShift(0);
        this.scientificKey('1/x', 'scientific');
        this.scientificKey('abs', 'scientific');
        this.scientificKey('exp', 'scientific');
        this.scientificKey('mod', 'scientific');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 2 行：√x/∛x、(、)、x!、÷
      Row({ space: 4 }) {
        this.funcKeyWithShift(1);
        this.scientificKey('(', 'operator');
        this.scientificKey(')', 'operator');
        this.scientificKey('x!', 'scientific');
        this.scientificKey('÷', 'operator');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 3 行：xʸ/ʸ√x、7 8 9 ×
      Row({ space: 4 }) {
        this.funcKeyWithShift(2);
        this.scientificKey('7', 'number');
        this.scientificKey('8', 'number');
        this.scientificKey('9', 'number');
        this.scientificKey('×', 'operator');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 4 行：10ˣ/2ˣ、4 5 6 −
      Row({ space: 4 }) {
        this.funcKeyWithShift(3);
        this.scientificKey('4', 'number');
        this.scientificKey('5', 'number');
        this.scientificKey('6', 'number');
        this.scientificKey('−', 'operator');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 5 行：log/logᵧ、1 2 3 +
      Row({ space: 4 }) {
        this.funcKeyWithShift(4);
        this.scientificKey('1', 'number');
        this.scientificKey('2', 'number');
        this.scientificKey('3', 'number');
        this.scientificKey('+', 'operator');
      }
      .layoutWeight(1)
      .width('100%');

      // 第 6 行：ln/eˣ、± 0 . =
      Row({ space: 4 }) {
        this.funcKeyWithShift(5);
        this.scientificKey('±', 'number');
        this.scientificKey('0', 'number');
        this.scientificKey('.', 'number');
        this.scientificKey('=', 'equals');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .padding({ left: 6, right: 6, top: 2, bottom: 8 })
    .layoutWeight(4)
    .width('100%');
  }

  /** 首列科学键：显示标签与按下时上报的标签都随 2nd 切换 */
  @Builder
  funcKeyWithShift(index: number) {
    Button(this.scientificFunctionLabel(index))
      .layoutWeight(1)
      .fontSize(18)
      .labelStyle({
        maxLines: 1,
        minFontSize: 13,
        maxFontSize: 18,
        overflow: TextOverflow.Clip
      })
      .fontColor($r('app.color.primary_text'))
      .backgroundColor($r('app.color.function_background'))
      .borderWidth(1)
      .borderColor($r('app.color.button_outline'))
      .borderRadius(5)
      .height('100%')
      .onClick(() => this.onScientificKey(this.scientificFunctionLabel(index), 'scientific'))
      .accessibilityText(keyAccessibilityLabel(this.scientificFunctionLabel(index)));
  }

  @Builder
  operatorPanelRow() {
    Row({ space: 18 }) {
      Row({ space: 6 }) {
        Text('△')
          .fontSize(16)
          .fontColor($r('app.color.secondary_text'));
        Text($r('app.string.sci_trig'))
          .fontSize(15)
          .fontColor($r('app.color.secondary_text'));
        Text('󰃛')
          .fontSize(12)
          .fontColor($r('app.color.muted_text'));
      }
      .onClick(() => {
        this.onToggleTrigFlyout();
      })
      .accessibilityText($r('app.string.sci_trig'))
      .bindPopup(this.showTrigFlyout, {
        builder: () => { this.trigFlyoutContent(); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.popup_background'),
        enableArrow: false,
        radius:8,
        systemMaterial:this.systemMaterial,
        borderLinearGradient: {direction:GradientDirection.Left,colors:[[$r('app.color.button_outline'),0]]},
        backgroundBlurStyle:BlurStyle.BACKGROUND_REGULAR
      });

      Row({ space: 6 }) {
        Text('ƒ')
          .fontSize(16)
          .fontColor($r('app.color.secondary_text'));
        Text($r('app.string.sci_func'))
          .fontSize(15)
          .fontColor($r('app.color.secondary_text'));
        Text('󰃛')
          .fontSize(12)
          .fontColor($r('app.color.muted_text'));
      }
      .onClick(() => {
        this.onToggleFuncFlyout();
      })
      .accessibilityText($r('app.string.sci_func'))
      .bindPopup(this.showFuncFlyout, {
        builder: () => { this.funcFlyoutContent(); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.popup_background'),
        enableArrow: false,
        radius:8,
        systemMaterial:this.systemMaterial,
        borderLinearGradient: {direction:GradientDirection.Left,colors:[[$r('app.color.button_outline'),0]]},
        backgroundBlurStyle:BlurStyle.BACKGROUND_REGULAR
      });
      Blank();
    }
    .height(32)
    .width('100%')
    .padding({ left: 12, right: 12 });
  }

  @Builder
  trigFlyoutContent() {
    Row({ space: 6 }) {
      Column({ space: 6 }) {
        Button(this.trigShift ? '2ⁿᵈ' : '⁻¹')
          .fontSize(14)
          .fontColor(this.trigShift ? Color.White : $r('app.color.primary_text'))
          .backgroundColor(this.trigShift ? $r('app.color.accent_color') : $r('app.color.popup_background'))
          .borderRadius(5)
          .borderColor(this.trigShift ? $r('app.color.accent_color') : $r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => {
            this.onToggleTrigShift();
          })
          .accessibilityText($r('app.string.graph_a11y_trig_shift'));
        Button('hyp')
          .fontSize(14)
          .fontColor(this.trigHyp ? Color.White : $r('app.color.primary_text'))
          .backgroundColor(this.trigHyp ? $r('app.color.accent_color') : $r('app.color.popup_background'))
          .borderRadius(5)
          .borderColor(this.trigHyp ? $r('app.color.accent_color') : $r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => {
            this.onToggleTrigHyp();
          })
          .accessibilityText($r('app.string.graph_a11y_trig_hyp'));
      }
      .layoutWeight(1)
      .height('100%');

      ForEach([0, 1, 2], (col: number) => {
        Column({ space: 6 }) {
          Button(this.trigFunctionLabel(col))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => this.onScientificKey(this.trigFunctionLabel(col), 'scientific'))
            .accessibilityText(keyAccessibilityLabel(this.trigFunctionLabel(col)));
          Button(this.trigFunctionLabel(col + 3))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => this.onScientificKey(this.trigFunctionLabel(col + 3), 'scientific'))
            .accessibilityText(keyAccessibilityLabel(this.trigFunctionLabel(col + 3)));
        }
        .layoutWeight(1)
        .height('100%');
      }, (col: number) => 'trigcol' + col.toString());
    }
    .padding(8)
    .width(350)
    .height(96);
  }

  @Builder
  funcFlyoutContent() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        ForEach(['abs', 'floor', 'ceil'], (label: string) => {
          Button(label)
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => this.onFuncFlyoutKey(label))
            .accessibilityText(keyAccessibilityLabel(label));
        }, (label: string) => 'func' + label);
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 6 }) {
        ForEach(['rand', 'DMS', 'DEG'], (label: string) => {
          Button(label)
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .borderRadius(5)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => this.onFuncFlyoutKey(label))
            .accessibilityText(keyAccessibilityLabel(label));
        }, (label: string) => 'funcrow2' + label);
      }
      .layoutWeight(1)
      .width('100%');
    }
    .padding(8)
    .width(280)
    .height(96);
  }

  @Builder
  scientificKey(label: string, kind: string = 'operator') {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 22 : (kind === 'operator' ? 18 : 18))
      .labelStyle({
        maxLines: 1,
        minFontSize: 13,
        maxFontSize: kind === 'equals' ? 22 : 18,
        overflow: TextOverflow.Clip
      })
      .fontColor(kind === 'equals' ? '#FFFFFF' : $r('app.color.primary_text'))
      .backgroundColor(kind === 'equals' ? this.accentColor : (kind === 'number' ? $r('app.color.key_background') : $r('app.color.function_background')))
      .borderWidth(1)
      .borderColor($r('app.color.button_outline'))
      .borderRadius(5)
      .height('100%')
      .onClick(() => this.onScientificKey(label, kind))
      .accessibilityText(keyAccessibilityLabel(label))
      // 键盘快捷键：点击不抢占焦点，避免 Enter 重复触发焦点键与快捷键
      .focusOnTouch(false);
  }

  private scientificFunctionLabel(index: number): string {
    const defaultLabels: string[] = ['x²', '√x', 'xʸ', '10ˣ', 'log', 'ln'];
    const shiftLabels: string[] = ['x³', '∛x', 'ʸ√x', '2ˣ', 'logᵧ', 'eˣ'];
    return this.scientificShift ? shiftLabels[index] : defaultLabels[index];
  }

  private trigFunctionLabel(index: number): string {
    const base: string[] = this.trigHyp
      ? ['sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth']
      : ['sin', 'cos', 'tan', 'sec', 'csc', 'cot'];
    if (!this.trigShift) return base[index];
    return base[index] + '⁻¹';
  }

  build() {
    Column() {
      Column() {
        Text(this.expression)
          .fontSize(16)
          .fontColor($r('app.color.muted_text'))
          .textAlign(TextAlign.End)
          .width('100%')
          .height(26);
        Text(resolveEngineDisplay(groupDecimalDigits(this.display)))
          .maxFontSize(42)
          .minFontSize(24)
          .constraintSize({ maxWidth: '100%' })
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .draggable(true)
          .copyOption(CopyOptions.LocalDevice)
          .width('100%')
          .height(60);
      }
      .justifyContent(FlexAlign.End)
      .alignItems(HorizontalAlign.End)
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .layoutWeight(1.2)
      .width('100%');

      Row({ space: 14 }) {
        Column({ space: 4 }) {
          Text(this.angleMode)
            .fontSize(13)
            .fontColor($r('app.color.muted_text'))
            .padding({ left: 14, right: 8 });
          Divider()
            .color(Color.Transparent)
            .strokeWidth(2)
            .width(20);
        }
        .onClick(() => this.onToggleAngleMode())
        .accessibilityText($r('app.string.sci_a11y_angle_mode', this.angleMode));

        Column({ space: 4 }) {
          Text('F-E')
            .fontSize(13)
            .fontColor(this.fEActive ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .fontWeight(this.fEActive ? FontWeight.Medium : FontWeight.Regular)
            .padding({ left: 8, right: 8 });
          Divider()
            .color(this.fEActive ? $r('app.color.accent_color') : Color.Transparent)
            .strokeWidth(2)
            .width(20);
        }
        .onClick(() => this.onToggleScientificNotation())
        .accessibilityText(this.fEActive ? $r('app.string.sci_a11y_fe_on') : $r('app.string.sci_a11y_fe_off'));

        Blank();
      }
      .height(28)
      .width('100%')
      .padding({ left: 14, right: 14 });

      Row({ space: 4 }) {
        Text('MC').fontSize(14).width(this.isUltraWide ? 100 : undefined).fontColor(this.hasMemory ? $r('app.color.primary_text') : $r('app.color.muted_text')).layoutWeight(this.isUltraWide ? 0 :1).textAlign(TextAlign.Center).onClick(() => this.onMemoryClear()).bindTips($r('app.string.tooltip_mem_clear'), TIPS_NO_ARROW).accessibilityText(MEMORY_ACCESSIBILITY.clear);
        Text('MR').fontSize(14).width(this.isUltraWide ? 100 : undefined).fontColor(this.hasMemory ? $r('app.color.primary_text') : $r('app.color.muted_text')).layoutWeight(this.isUltraWide ? 0 :1).textAlign(TextAlign.Center).onClick(() => this.onMemoryRecall()).bindTips($r('app.string.tooltip_mem_recall'), TIPS_NO_ARROW).accessibilityText(MEMORY_ACCESSIBILITY.recall);
        Text('M+').fontSize(14).width(this.isUltraWide ? 100 : undefined).fontColor($r('app.color.primary_text')).layoutWeight(this.isUltraWide ? 0 :1).textAlign(TextAlign.Center).onClick(() => this.onMemoryAdd()).bindTips($r('app.string.tooltip_mem_add'), TIPS_NO_ARROW).accessibilityText(MEMORY_ACCESSIBILITY.add);
        Text('M−').fontSize(14).width(this.isUltraWide ? 100 : undefined).fontColor($r('app.color.primary_text')).layoutWeight(this.isUltraWide ? 0 :1).textAlign(TextAlign.Center).onClick(() => this.onMemorySubtract()).bindTips($r('app.string.tooltip_mem_subtract'), TIPS_NO_ARROW).accessibilityText(MEMORY_ACCESSIBILITY.subtract);
        Text('MS').fontSize(14).width(this.isUltraWide ? 100 : undefined).fontColor($r('app.color.primary_text')).layoutWeight(this.isUltraWide ? 0 :1).textAlign(TextAlign.Center).onClick(() => this.onMemoryStore()).bindTips($r('app.string.tooltip_mem_store'), TIPS_NO_ARROW).accessibilityText(MEMORY_ACCESSIBILITY.store);
        Blank()
          .layoutWeight(1)
          .visibility(this.isUltraWide ? Visibility.Visible : Visibility.None)
        if (!this.isDocked) {
          Text('M󰃛')
            .fontSize(14)
            .fontColor(this.hasMemory ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => { if (this.hasMemory) this.onOpenMemoryPanel(); })
            .bindTips($r('app.string.tooltip_mem_open'), TIPS_NO_ARROW)
            .accessibilityText(this.hasMemory ? MEMORY_ACCESSIBILITY.openPanel : MEMORY_ACCESSIBILITY.empty);
        }
      }
      .height(34)
      .width('100%')
      .padding({ left: 14, right: 14 });

      this.scientificKeypad();
    }
    .layoutWeight(1)
    .clip(true)
    .bindSheet($$this.isHistorySheetOpen, this.historySheet(), {
      height: 420, dragBar: true, preferType: SheetType.BOTTOM, backgroundColor: $r('app.color.card_background'),blurStyle:BlurStyle.BACKGROUND_THICK
    });
  }

  @Builder
  historySheet() {
    HistorySheetContent({
      sidePaneTab: this.sidePaneTab,
      history: this.history,
      memoryStack: this.memoryStack,
      accentColor: $r('app.color.accent_color'),
      onRestoreHistory: (index: number) => this.onRestoreHistory(index),
      onClearHistory: () => this.onClearHistory(),
      onClearMemory: () => this.onClearMemory()
    })
  }
}