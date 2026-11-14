import { groupDecimalDigits } from '../model/NumberDisplay';

@Component
export struct HistoryPanel {
  @Prop sidePaneTab: string = '历史记录';
  @Prop history: string[] = [];
  @Prop memoryStack: number[] = [];
  @Prop primaryText: string = '#1A1A1A';
  @Prop secondaryText: string = '#333333';
  @Prop mutedText: string = '#999999';
  @Prop historyPaneBackground: string = '#F1F1F8';
  @Prop isUltraWide: boolean = false;
  blue: string = '#0067C0';
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};
  onTabChange: (tab: string) => void = (_tab: string) => {};

  @Builder
  historyContent() {
    if (this.history.length === 0) {
      Text($r('app.string.history_empty'))
        .fontSize(16)
        .fontColor(this.mutedText)
        .width('100%')
        .padding({ left: 20, top: 24 });
    } else {
      Column() {
        List() {
          ForEach(this.history, (item: string, index: number) => {
            ListItem() {
              Text(item)
                .fontSize(17)
                .fontColor(this.secondaryText)
                .textAlign(TextAlign.End)
                .width('100%')
                .padding({ left: 16, right: 16, top: 14, bottom: 14 })
                .onClick(() => this.onRestoreHistory(index))
                .accessibilityText('历史记录：' + item + '，双击恢复');
            }
          }, (item: string, index: number) => index.toString() + item);
        }
        .layoutWeight(1)
        .width('100%');
        Text($r('app.string.history_clear'))
          .fontSize(15)
          .fontColor(this.blue)
          .width('100%')
          .padding({ left: 20, top: 10, bottom: 14 })
          .onClick(() => this.onClearHistory())
          .accessibilityText($r('app.string.a11y_history_clear_all'));
      }
      .height('100%')
      .width('100%');
    }
  }

  @Builder
  memoryContent() {
    if (this.memoryStack.length > 0) {
      List() {
        ForEach(this.memoryStack, (item: number, index: number) => {
          ListItem() {
            Text(groupDecimalDigits(item.toString()))
              .fontSize(18)
              .fontColor(this.secondaryText)
              .textAlign(TextAlign.End)
              .width('100%')
              .padding({ left: 20, right: 20, top: 18 });
          }
        }, (item: number, index: number) => index.toString() + item.toString());
      }
      .layoutWeight(1)
      .width('100%');
    } else {
      Text($r('app.string.memory_empty'))
        .fontSize(16)
        .fontColor(this.mutedText)
        .width('100%')
        .padding({ left: 20, top: 24 });
    }
  }

  build() {
    Column() {
      Row() {
        Blank();
        SymbolGlyph($r('sys.symbol.trash'))
          .fontSize(20)
          .fontColor([(this.sidePaneTab === '历史记录' ? this.history.length > 0 : this.memoryStack.length > 0) ? this.blue : this.mutedText])
          .onClick(() => this.sidePaneTab === '历史记录' ? this.onClearHistory() : this.onClearMemory())
          .accessibilityText(this.sidePaneTab === '历史记录' ? $r('app.string.a11y_history_clear_all') : $r('app.string.a11y_memory_clear_all'));
      }
      .height(40)
      .width('100%')
      .padding({ left: 20, right: 20 });

      Tabs({ index: this.sidePaneTab === '记忆' ? 1 : 0, barPosition: BarPosition.Start }) {
        TabContent() {
          this.historyContent()
        }
        .tabBar('历史记录')

        TabContent() {
          this.memoryContent()
        }
        .tabBar('记忆')
      }
      .layoutWeight(1)
      .width('100%')
      .onChange((index: number) => {
        const tab = index === 1 ? '记忆' : '历史记录';
        this.onTabChange(tab);
      })
    }
    .height('100%')
    .width(this.isUltraWide ? '32%' : '40%')
    .backgroundColor(this.historyPaneBackground);
  }
}

@Component
export struct HistorySheetContent {
  @Link sidePaneTab: string;
  @Prop history: string[] = [];
  @Prop memoryStack: number[] = [];
  @Prop primaryText: string = '#1A1A1A';
  @Prop secondaryText: string = '#333333';
  @Prop mutedText: string = '#999999';
  blue: string = '#0067C0';
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};

  build() {
    Column() {
      Row({ space: 24 }) {
        Text('历史记录')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.sidePaneTab === '历史记录' ? this.primaryText : this.mutedText)
          .onClick(() => this.sidePaneTab = '历史记录')
          .accessibilityText('切换到历史记录标签');
        Text('记忆')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.sidePaneTab === '记忆' ? this.primaryText : this.mutedText)
          .onClick(() => this.sidePaneTab = '记忆')
          .accessibilityText('切换到记忆标签');
        Blank();
        SymbolGlyph($r('sys.symbol.trash'))
          .fontSize(20)
          .fontColor([(this.sidePaneTab === '历史记录' ? this.history.length > 0 : this.memoryStack.length > 0) ? this.blue : this.mutedText])
          .onClick(() => this.sidePaneTab === '历史记录' ? this.onClearHistory() : this.onClearMemory())
          .accessibilityText(this.sidePaneTab === '历史记录' ? $r('app.string.a11y_history_clear_all') : $r('app.string.a11y_memory_clear_all'));
      }
      .height(48)
      .width('100%')
      .padding({ left: 16, right: 16 });
      if (this.sidePaneTab === '历史记录' && this.history.length === 0) {
        Text($r('app.string.history_empty'))
          .fontSize(15)
          .fontColor(this.mutedText)
          .width('100%')
          .textAlign(TextAlign.Center)
          .layoutWeight(1);
      } else if (this.sidePaneTab === '历史记录') {
        List() {
          ForEach(this.history, (item: string, index: number) => {
            ListItem() {
              Text(item)
                .fontSize(17)
                .fontColor(this.secondaryText)
                .textAlign(TextAlign.End)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16, bottom: 16 })
                .onClick(() => this.onRestoreHistory(index))
                .accessibilityText('历史记录：' + item + '，双击恢复');
            }
          }, (item: string, index: number) => index.toString() + item);
        }
        .layoutWeight(1)
        .width('100%');
      } else if (this.memoryStack.length > 0) {
        List() {
          ForEach(this.memoryStack, (item: number, index: number) => {
            ListItem() {
              Text(groupDecimalDigits(item.toString()))
                .fontSize(24)
                .fontColor(this.secondaryText)
                .textAlign(TextAlign.End)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16 })
            }
          }, (item: number, index: number) => index.toString() + item.toString());
        }
        .layoutWeight(1)
        .width('100%');
      } else {
        Text($r('app.string.memory_empty'))
          .fontSize(15)
          .fontColor(this.mutedText)
          .width('100%')
          .textAlign(TextAlign.Center)
          .layoutWeight(1);
      }
    }
    .width('100%')
    .height(420);
  }
}
