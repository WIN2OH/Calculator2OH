import { groupDecimalDigits } from '../model/NumberDisplay';

@Component
export struct HistoryPanel {
  @Prop sidePaneTab: string = '历史记录';
  @State currentTab: string = '历史记录';
  @Prop history: string[] = [];
  @Prop memoryStack: number[] = [];
  @Prop isUltraWide: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};
  onTabChange: (tab: string) => void = (_tab: string) => {};

  aboutToAppear(): void {
    this.currentTab = this.sidePaneTab;
  }

  @Builder
  tabItem(label: string, isActive: boolean) {
    Column({ space: 8 }) {
      Text(label)
        .fontSize(16)
        .fontColor(isActive ? $r('app.color.primary_text') : $r('app.color.muted_text'))
        .fontWeight(isActive ? FontWeight.Medium : FontWeight.Regular);
      Divider()
        .color(isActive ? this.accentColor : Color.Transparent)
        .strokeWidth(3)
        .width(24);
    }
    .onClick(() => {
      this.currentTab = label;
      this.onTabChange(label);
    })
    .accessibilityText('切换到' + label + '标签')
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
        ForEach(this.history, (item: string, index: number) => {
          ListItem() {
            Text(item)
              .fontSize(16)
              .fontColor($r('app.color.secondary_text'))
              .textAlign(TextAlign.End)
              .width('100%')
              .padding({ left: 20, right: 20, top: 14, bottom: 14 })
              .onClick(() => this.onRestoreHistory(index))
              .accessibilityText('历史记录：' + item + '，双击恢复');
          }
        }, (item: string, index: number) => index.toString() + item);
      }
      .layoutWeight(1)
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
              .fontSize(24)
              .fontColor($r('app.color.secondary_text'))
              .textAlign(TextAlign.End)
              .width('100%')
              .padding({ left: 20, right: 20, top: 16 });
          }
        }, (item: number, index: number) => index.toString() + item.toString());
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
        Column({ space: 8 }) {
          Text('历史记录')
            .fontSize(16)
            .fontColor(this.currentTab === '历史记录' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .fontWeight(this.currentTab === '历史记录' ? FontWeight.Medium : FontWeight.Regular);
          Divider()
            .color(this.currentTab === '历史记录' ? this.accentColor : Color.Transparent)
            .strokeWidth(3)
            .width(24);
        }
        .onClick(() => { this.currentTab = '历史记录'; this.onTabChange('历史记录'); })
        .accessibilityText('切换到历史记录标签')

        Column({ space: 8 }) {
          Text('记忆')
            .fontSize(16)
            .fontColor(this.currentTab === '记忆' ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .fontWeight(this.currentTab === '记忆' ? FontWeight.Medium : FontWeight.Regular);
          Divider()
            .color(this.currentTab === '记忆' ? this.accentColor : Color.Transparent)
            .strokeWidth(3)
            .width(24);
        }
        .onClick(() => { this.currentTab = '记忆'; this.onTabChange('记忆'); })
        .accessibilityText('切换到记忆标签')

        Blank();
      }
      .height(50)
      .width('100%')
      .padding({ left: 20, right: 16, top: 6 });

      // Content area
      if (this.currentTab === '历史记录') {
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
  @Prop history: string[] = [];
  @Prop memoryStack: number[] = [];
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};

  @Builder
  tabItem(label: string, isActive: boolean) {
    Column({ space: 8 }) {
      Text(label)
        .fontSize(16)
        .fontColor(isActive ? $r('app.color.primary_text') : $r('app.color.muted_text'))
        .fontWeight(isActive ? FontWeight.Medium : FontWeight.Regular);
      Divider()
        .color(isActive ? this.accentColor : Color.Transparent)
        .strokeWidth(3)
        .width(24);
    }
    .onClick(() => { this.sidePaneTab = label; })
    .accessibilityText('切换到' + label + '标签')
  }

  build() {
    Column() {
      // Tab bar
      Row({ space: 24 }) {
        this.tabItem('历史记录', this.sidePaneTab === '历史记录');
        this.tabItem('记忆', this.sidePaneTab === '记忆');
        Blank();
      }
      .height(50)
      .width('100%')
      .padding({ left: 16, right: 16, top: 6 });

      // Content
      if (this.sidePaneTab === '历史记录' && this.history.length === 0) {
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
      } else if (this.sidePaneTab === '历史记录') {
        List() {
          ForEach(this.history, (item: string, index: number) => {
            ListItem() {
              Text(item)
                .fontSize(17)
                .fontColor($r('app.color.secondary_text'))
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
                .fontColor($r('app.color.secondary_text'))
                .textAlign(TextAlign.End)
                .width('100%')
                .padding({ left: 16, right: 16, top: 16 })
            }
          }, (item: number, index: number) => index.toString() + item.toString());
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
          .fontColor([(this.sidePaneTab === '历史记录' ? this.history.length > 0 : this.memoryStack.length > 0) ? this.accentColor : $r('app.color.muted_text')])
          .padding({ right: 20, bottom: 16 })
          .onClick(() => this.sidePaneTab === '历史记录' ? this.onClearHistory() : this.onClearMemory())
          .accessibilityText(this.sidePaneTab === '历史记录' ? $r('app.string.a11y_history_clear_all') : $r('app.string.a11y_memory_clear_all'));
      }
      .width('100%');
    }
    .width('100%')
    .height(420);
  }
}
