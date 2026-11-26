import { TIPS_NO_ARROW } from '../utils/Tips';
import { HistoryEntry } from '../model/HistoryEntry';
import { groupDecimalDigits } from '../model/NumberDisplay';

/**
 * 历史列表条目，对齐 Windows 原版 HistoryList：表达式（小字、次要色）在上，
 * 结果（大字）在下，均右对齐；点击恢复该条算式。
 */
@Component
export struct HistoryPanel {
  @Prop sidePaneTab: string = 'history';
  /** 程序员模式只有记忆页签（对齐原版），其余模式两页签都在 */
  @Prop @Watch('onShowHistoryTabChange') showHistoryTab: boolean = true;
  @State currentTab: string = 'history';
  @Prop history: HistoryEntry[] = [];
  @Prop memoryStack: string[] = [];
  @Prop isUltraWide: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};
  onTabChange: (tab: string) => void = (_tab: string) => {};

  aboutToAppear(): void {
    this.currentTab = this.showHistoryTab ? this.sidePaneTab : 'memory';
  }

  private onShowHistoryTabChange(): void {
    this.currentTab = this.showHistoryTab ? this.sidePaneTab : 'memory';
  }

  private entryAccessibilityText(entry: HistoryEntry): string {
    return entry.expression + ' ' + groupDecimalDigits(entry.result);
  }

  @Builder
  historyContent() {
    if (this.history.length === 0) {
      Column() {
        Text($r('app.string.history_empty'))
          .fontSize(15)
          .fontColor($r('app.color.muted_text'))
          .width('100%')
          .padding({ left: 20, top: 8 });
        Blank();
      }
      .height('100%')
      .width('100%');
    } else {
      List() {
        ForEach(this.history, (entry: HistoryEntry, index: number) => {
          ListItem() {
            Column({ space: 4 }) {
              Text(entry.expression)
                .fontSize(16)
                .fontColor($r('app.color.muted_text'))
                .textAlign(TextAlign.End)
                .draggable(true)
                .copyOption(CopyOptions.LocalDevice)
                .width('100%');
              Text(groupDecimalDigits(entry.result))
                .fontSize(24)
                .fontColor($r('app.color.secondary_text'))
                .textAlign(TextAlign.End)
                .draggable(true)
                .copyOption(CopyOptions.LocalDevice)
                .width('100%');
            }
            .alignItems(HorizontalAlign.End)
            .width('100%')
            .padding({ left: 20, right: 20, top: 10, bottom: 14 })
            .onClick(() => this.onRestoreHistory(index))
            .accessibilityText($r('app.string.a11y_history_item', this.entryAccessibilityText(entry)));
          }
        }, (entry: HistoryEntry, index: number) => index.toString() + entry.expression + entry.result);
      }
      .layoutWeight(1)
      .width('100%');
    }
  }

  @Builder
  memoryContent() {
    if (this.memoryStack.length > 0) {
      List() {
        ForEach(this.memoryStack, (item: string, index: number) => {
          ListItem() {
            Text(item)
              .fontSize(24)
              .fontColor($r('app.color.secondary_text'))
              .textAlign(TextAlign.End)
              .draggable(true)
              .copyOption(CopyOptions.LocalDevice)
              .width('100%')
              .padding({ left: 20, right: 20, top: 16 });
          }
        }, (item: string, index: number) => index.toString() + item);
      }
      .layoutWeight(1)
      .width('100%');
    } else {
      Column() {
        Text($r('app.string.memory_empty'))
          .fontSize(15)
          .fontColor($r('app.color.muted_text'))
          .width('100%')
          .padding({ left: 20, top: 8 });
        Blank();
      }
      .height('100%')
      .width('100%');
    }
  }

  build() {
    Column() {
      // Tab bar - text-based tabs matching original design
      Row({ space: 24 }) {
        if (this.showHistoryTab) {
          Column({ space: 8 }) {
            Text($r('app.string.history_title'))
              .fontSize(16)
              .fontColor(this.currentTab === 'history' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
              .fontWeight(this.currentTab === 'history' ? FontWeight.Medium : FontWeight.Regular);
            Divider()
              .color(this.currentTab === 'history' ? this.accentColor : Color.Transparent)
              .strokeWidth(3)
              .width(24);
          }
          .onClick(() => { this.currentTab = 'history'; this.onTabChange('history'); })
          .accessibilityText($r('app.string.a11y_switch_history'))
        }

        Column({ space: 8 }) {
          Text($r('app.string.memory_title'))
            .fontSize(16)
            .fontColor(this.currentTab === 'memory' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .fontWeight(this.currentTab === 'memory' ? FontWeight.Medium : FontWeight.Regular);
          Divider()
            .color(this.currentTab === 'memory' ? this.accentColor : Color.Transparent)
            .strokeWidth(3)
            .width(24);
        }
        .onClick(() => { this.currentTab = 'memory'; this.onTabChange('memory'); })
        .accessibilityText($r('app.string.a11y_switch_memory'))

        Blank();
      }
      .height(50)
      .width('100%')
      .padding({ left: 20, right: 16, top: 6 });

      // Content area
      if (this.showHistoryTab && this.currentTab === 'history') {
        Column() {
          this.historyContent();

          // Bottom clear button aligned right
          if (this.history.length > 0) {
            Row() {
              Blank();
              SymbolGlyph($r('sys.symbol.trash'))
                .fontSize(18)
                .fontColor([this.accentColor])
                .padding({ right: 20, bottom: 16 })
                .onClick(() => this.onClearHistory())
                .bindTips($r('app.string.tooltip_clear_history'), TIPS_NO_ARROW)
                .accessibilityText($r('app.string.a11y_history_clear_all'));
            }
            .width('100%');
          }
        }
        .layoutWeight(1)
        .width('100%');
      } else {
        Column() {
          this.memoryContent();

          // Bottom clear button aligned right
          if (this.memoryStack.length > 0) {
            Row() {
              Blank();
              SymbolGlyph($r('sys.symbol.trash'))
                .fontSize(18)
                .fontColor([this.accentColor])
                .padding({ right: 20, bottom: 16 })
                .onClick(() => this.onClearMemory())
                .bindTips($r('app.string.tooltip_mem_clear'), TIPS_NO_ARROW)
                .accessibilityText($r('app.string.a11y_memory_clear_all'));
            }
            .width('100%');
          }
        }
        .layoutWeight(1)
        .width('100%');
      }
    }
    .height('100%')
    .width(this.isUltraWide ? '32%' : '40%')
    .backgroundColor(Color.Transparent);
  }
}

@Component
export struct HistorySheetContent {
  @Link sidePaneTab: string;
  /** 程序员模式只保留记忆页签（对齐原版） */
  @Prop showHistoryTab: boolean = true;
  @Prop history: HistoryEntry[] = [];
  @Prop memoryStack: string[] = [];
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};

  /** 实际生效的页签：没有历史页签的模式强制落在记忆 */
  private activeTab(): string {
    return this.showHistoryTab ? this.sidePaneTab : 'memory';
  }

  private entryAccessibilityText(entry: HistoryEntry): string {
    return entry.expression + ' ' + groupDecimalDigits(entry.result);
  }

  build() {
    Column() {
      // Tab bar
      Row({ space: 24 }) {
        if (this.showHistoryTab) {
          Column({ space: 8 }) {
            Text($r('app.string.history_title'))
              .fontSize(16)
              .fontColor(this.activeTab() === 'history' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
              .fontWeight(this.activeTab() === 'history' ? FontWeight.Medium : FontWeight.Regular);
            Divider()
              .color(this.activeTab() === 'history' ? this.accentColor : Color.Transparent)
              .strokeWidth(3)
              .width(24);
          }
          .onClick(() => { this.sidePaneTab = 'history'; })
          .accessibilityText($r('app.string.a11y_switch_history'))
        }

        Column({ space: 8 }) {
          Text($r('app.string.memory_title'))
            .fontSize(16)
            .fontColor(this.activeTab() === 'memory' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .fontWeight(this.activeTab() === 'memory' ? FontWeight.Medium : FontWeight.Regular);
          Divider()
            .color(this.activeTab() === 'memory' ? this.accentColor : Color.Transparent)
            .strokeWidth(3)
            .width(24);
        }
        .onClick(() => { this.sidePaneTab = 'memory'; })
        .accessibilityText($r('app.string.a11y_switch_memory'))

        Blank();
      }
      .height(50)
      .width('100%')
      .padding({ left: 16, right: 16, top: 6 });

      // Content
      if (this.activeTab() === 'history' && this.history.length === 0) {
        Column() {
          Blank();
          Text($r('app.string.history_empty'))
            .fontSize(15)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .textAlign(TextAlign.Center);
          Blank();
        }
        .layoutWeight(1)
        .width('100%');
      } else if (this.activeTab() === 'history') {
        List() {
          ForEach(this.history, (entry: HistoryEntry, index: number) => {
            ListItem() {
              Column({ space: 4 }) {
                Text(entry.expression)
                  .fontSize(16)
                  .fontColor($r('app.color.muted_text'))
                  .textAlign(TextAlign.End)
                  .width('100%');
                Text(groupDecimalDigits(entry.result))
                  .fontSize(24)
                  .fontColor($r('app.color.secondary_text'))
                  .textAlign(TextAlign.End)
                  .width('100%');
              }
              .alignItems(HorizontalAlign.End)
              .width('100%')
              .padding({ left: 16, right: 16, top: 10, bottom: 14 })
              .onClick(() => this.onRestoreHistory(index))
              .accessibilityText($r('app.string.a11y_history_item', this.entryAccessibilityText(entry)));
            }
          }, (entry: HistoryEntry, index: number) => index.toString() + entry.expression + entry.result);
        }
        .layoutWeight(1)
        .width('100%');
      } else if (this.memoryStack.length > 0) {
        List() {
          ForEach(this.memoryStack, (item: string, index: number) => {
            ListItem() {
              Text(item)
                .fontSize(24)
                .fontColor($r('app.color.secondary_text'))
                .textAlign(TextAlign.End)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16 });
            }
          }, (item: string, index: number) => index.toString() + item);
        }
        .layoutWeight(1)
        .width('100%');
      } else {
        Column() {
          Blank();
          Text($r('app.string.memory_empty'))
            .fontSize(15)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .textAlign(TextAlign.Center);
          Blank();
        }
        .layoutWeight(1)
        .width('100%');
      }

      // Bottom trash icon aligned right
      Row() {
        Blank();
        SymbolGlyph($r('sys.symbol.trash'))
          .fontSize(18)
          .fontColor([(this.activeTab() === 'history' ? this.history.length > 0 : this.memoryStack.length > 0) ? this.accentColor : $r('app.color.muted_text')])
          .padding({ right: 20, bottom: 16 })
          .onClick(() => this.activeTab() === 'history' ? this.onClearHistory() : this.onClearMemory())
          .bindTips(this.activeTab() === 'history' ? $r('app.string.tooltip_clear_history') : $r('app.string.tooltip_mem_clear'), TIPS_NO_ARROW)
          .accessibilityText(this.activeTab() === 'history' ? $r('app.string.a11y_history_clear_all') : $r('app.string.a11y_memory_clear_all'));
      }
      .width('100%');
    }
    .width('100%')
    .height(420);
  }
}
