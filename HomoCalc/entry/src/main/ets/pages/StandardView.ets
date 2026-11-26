import { TIPS_NO_ARROW } from '../utils/Tips';
import { groupDecimalDigits } from '../model/NumberDisplay';
import { HistorySheetContent } from './HistoryPanel';
import { HistoryEntry } from '../model/HistoryEntry';
import { keyAccessibilityLabel, MEMORY_ACCESSIBILITY } from './A11yLabels';
import { resolveEngineDisplay } from './EngineText';

@Component
export struct StandardView {
  @Prop display: string = '0';
  @Prop expression: string = '';
  @Prop hasMemory: boolean = false;
  @Prop isDocked: boolean = false;
  @Prop isUltraWide: boolean = false;
  @Prop compactMode: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  @Prop history: HistoryEntry[] = [];
  @Prop memoryStack: string[] = [];
  @Link isHistorySheetOpen: boolean;
  @Link sidePaneTab: string;
  onKeyClick: (label: string) => void = (_label: string) => {};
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
  calculatorKey(label: string, kind: string = 'number') {
    Button(label)
      .layoutWeight(1)
      .labelStyle({
        maxLines: 1,
        minFontSize: 12,
        maxFontSize: kind === 'equals' ? 32 : 24,
        overflow: TextOverflow.Clip
      })
      .fontColor(kind === 'equals' ? '#FFFFFF' : $r('app.color.primary_text'))
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'equals' ? this.accentColor : (kind === 'operator' ? $r('app.color.function_background') : $r('app.color.key_background')))
      .borderRadius(8)
      .borderWidth(1)
      .borderColor($r('app.color.button_outline'))
      .height('100%')
      .onClick(() => this.onKeyClick(label))
      .accessibilityText(keyAccessibilityLabel(label))
      // 键盘快捷键：点击不抢占焦点，避免 Enter 重复触发焦点键与快捷键
      .focusOnTouch(false);
  }

  @Builder
  keyRow(labels: string[], kinds: string[]) {
    Row({ space: 4 }) {
      ForEach(labels, (label: string, index: number) => {
        this.calculatorKey(label, kinds[index]);
      }, (label: string) => label);
    }
    .layoutWeight(1)
    .width('100%');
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

    if (!this.compactMode) {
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
    }

    Column({ space: 4 }) {
      this.keyRow(['%', 'CE', 'C', '⌫'], ['operator', 'operator', 'operator', 'operator']);
      this.keyRow(['1/x', 'x²', '√x', '÷'], ['operator', 'operator', 'operator', 'operator']);
      this.keyRow(['7', '8', '9', '×'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['4', '5', '6', '−'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['1', '2', '3', '+'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['±', '0', '.', '='], ['number', 'number', 'number', 'equals']);
    }
    .padding({ left: 12, right: 12, top: 8, bottom: 14 })
    .layoutWeight(4)
    .width('100%')
    .bindSheet($$this.isHistorySheetOpen, this.historySheet(), {
      height: 420, dragBar: true, preferType: SheetType.BOTTOM, backgroundColor: $r('app.color.card_background'),blurStyle:BlurStyle.BACKGROUND_THICK
    });
    }
    .layoutWeight(1)
    .constraintSize({ maxWidth: this.compactMode ? 440 : '100%' })
    .clip(true)
    .backgroundColor("#00FFFFFF")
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