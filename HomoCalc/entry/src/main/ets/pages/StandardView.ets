import { groupDecimalDigits } from '../model/NumberDisplay';
import { HistorySheetContent } from './HistoryPanel';
import { keyAccessibilityLabel, MEMORY_ACCESSIBILITY } from './A11yLabels';

@Component
export struct StandardView {
  @Prop display: string = '0';
  @Prop expression: string = '';
  @Prop hasMemory: boolean = false;
  @Prop isDocked: boolean = false;
  @Prop primaryText: string = '#1A1A1A';
  @Prop mutedText: string = '#999999';
  @Prop keyBackground: string = '#FFFFFF';
  @Prop functionBackground: string = '#E9E9E9';
  @Prop cardBackground: string = '#FFFFFF';
  @Prop secondaryText: string = '#333333';
  @Prop blue: string = '#0067C0';
  @Prop history: string[] = [];
  @Prop memoryStack: number[] = [];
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
      .fontSize(kind === 'equals' ? 24 : 20)
      .fontColor(kind === 'equals' ? '#FFFFFF' : '#1A1A1A')
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'equals' ? this.blue : (kind === 'operator' ? this.functionBackground : this.keyBackground))
      .borderRadius(8)
      .height('100%')
      .onClick(() => this.onKeyClick(label))
      .accessibilityText(keyAccessibilityLabel(label));
  }

  @Builder
  keyRow(labels: string[], kinds: string[]) {
    Row({ space: 8 }) {
      ForEach(labels, (label: string, index: number) => {
        this.calculatorKey(label, kinds[index]);
      }, (label: string) => label);
    }
    .layoutWeight(1)
    .width('100%');
  }

  private displayFontSize(text: string): number {
    const len = text.length;
    if (len <= 9) return 42;
    if (len <= 12) return 36;
    if (len <= 15) return 30;
    return 24;
  }

  build() {
    Column() {
      Column() {
        Text(this.expression)
          .fontSize(16)
          .fontColor(this.mutedText)
          .textAlign(TextAlign.End)
          .width('100%')
          .height(26);
        Text(groupDecimalDigits(this.display))
          .fontSize(this.displayFontSize(this.display))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.primaryText)
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .height(60);
      }
      .justifyContent(FlexAlign.End)
      .alignItems(HorizontalAlign.End)
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .layoutWeight(1.2)
      .width('100%');

    Row({ space: 4 }) {
      Text('MC').fontSize(14).fontColor(this.hasMemory ? this.primaryText : this.mutedText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.onMemoryClear()).accessibilityText(MEMORY_ACCESSIBILITY.clear);
      Text('MR').fontSize(14).fontColor(this.hasMemory ? this.primaryText : this.mutedText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.onMemoryRecall()).accessibilityText(MEMORY_ACCESSIBILITY.recall);
      Text('M+').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.onMemoryAdd()).accessibilityText(MEMORY_ACCESSIBILITY.add);
      Text('M−').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.onMemorySubtract()).accessibilityText(MEMORY_ACCESSIBILITY.subtract);
      Text('MS').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.onMemoryStore()).accessibilityText(MEMORY_ACCESSIBILITY.store);
      if (!this.isDocked) {
        Text('M▾')
          .fontSize(14)
          .fontColor(this.hasMemory ? this.primaryText : this.mutedText)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .onClick(() => { if (this.hasMemory) this.onOpenMemoryPanel(); })
          .accessibilityText(this.hasMemory ? MEMORY_ACCESSIBILITY.openPanel : MEMORY_ACCESSIBILITY.empty);
      }
    }
    .height(34)
    .width('100%')
    .padding({ left: 14, right: 14 });

    Column({ space: 8 }) {
      this.keyRow(['%', 'CE', 'C', '⌫'], ['operator', 'operator', 'operator', 'operator']);
      this.keyRow(['1/x', 'x²', '√x', '÷'], ['operator', 'operator', 'operator', 'operator']);
      this.keyRow(['7', '8', '9', '×'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['4', '5', '6', '−'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['1', '2', '3', '+'], ['number', 'number', 'number', 'operator']);
      this.keyRow(['±', '0', '.', '='], ['operator', 'number', 'number', 'equals']);
    }
    .padding({ left: 12, right: 12, top: 8, bottom: 14 })
    .layoutWeight(4)
    .width('100%')
    .bindSheet($$this.isHistorySheetOpen, this.historySheet(), {
      height: 420, dragBar: true, preferType: SheetType.BOTTOM, backgroundColor: this.cardBackground
    });
    }
    .layoutWeight(1)
    .clip(true)
  }

  @Builder
  historySheet() {
    HistorySheetContent({
      sidePaneTab: this.sidePaneTab,
      history: this.history,
      memoryStack: this.memoryStack,
      primaryText: this.primaryText,
      secondaryText: this.secondaryText,
      mutedText: this.mutedText,
      blue: this.blue,
      onRestoreHistory: (index: number) => this.onRestoreHistory(index),
      onClearHistory: () => this.onClearHistory(),
      onClearMemory: () => this.onClearMemory()
    })
  }
}