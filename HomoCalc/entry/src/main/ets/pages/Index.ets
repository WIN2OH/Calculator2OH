import { CalculatorEngine } from '../model/CalculatorEngine';

@Entry
@Component
struct Index {
  @State display: string = '0';
  @State expression: string = '';
  @State history: string[] = [];
  @State memory: number = 0;
  @State hasMemory: boolean = false;
  @State pendingOperator: string = '';
  @State storedValue: number = 0;
  @State waitingForOperand: boolean = true;
  @State showHistoryPanel: boolean = false;
  @State isDocked: boolean = false;
  @State isUltraWide: boolean = false;
  @State sidePaneTab: string = '历史记录';
  @State scientificMode: boolean = false;
  @State angleMode: string = 'DEG';
  @State scientificShift: boolean = false;
  @State trigShift: boolean = false;
  @State trigHyp: boolean = false;
  @State showTrigFlyout: boolean = false;
  @State showFuncFlyout: boolean = false;

  private engine: CalculatorEngine = new CalculatorEngine();

  private readonly blue: string = '#0067C0';
  private readonly pageBackground: string = '#F7F7F7';
  private readonly keyBackground: string = '#FFFFFF';
  private readonly functionBackground: string = '#E9E9E9';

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
      .onClick(() => this.handleKey(label));
  }

  @Builder
  scientificKeypad() {
    Column({ space: 4 }) {
      this.operatorPanelRow();
      this.functionRow(['2nd', 'π', 'e', 'C', '⌫'], ['toggle', 'scientific', 'scientific', 'operator', 'operator']);
      Row({ space: 4 }) {
        this.scientificFunctionColumn();
        Column({ space: 4 }) {
          Row({ space: 4 }) {
            this.scientificKey('1/x', 'scientific');
            this.scientificKey('abs', 'scientific');
            this.scientificKey('exp', 'scientific');
            this.scientificKey('mod', 'scientific');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.scientificKey('(', 'operator');
            this.scientificKey(')', 'operator');
            this.scientificKey('x!', 'scientific');
            Blank().layoutWeight(1);
          }
          .layoutWeight(1)
          .width('100%');
          this.keypadRow(['7', '8', '9'], 'number');
          this.keypadRow(['4', '5', '6'], 'number');
          this.keypadRow(['1', '2', '3'], 'number');
          Row({ space: 4 }) {
            this.scientificKey('±', 'operator');
            this.scientificKey('0', 'number');
            this.scientificKey('.', 'number');
            Blank().layoutWeight(1);
          }
          .layoutWeight(1)
          .width('100%');
        }
        .layoutWeight(3)
        .height('100%');
        Column({ space: 4 }) {
          Blank().layoutWeight(1);
          this.scientificKey('÷', 'operator');
          this.scientificKey('×', 'operator');
          this.scientificKey('−', 'operator');
          this.scientificKey('+', 'operator');
          this.scientificKey('=', 'equals');
        }
        .layoutWeight(1)
        .height('100%');
      }
      .layoutWeight(6)
      .width('100%');
    }
    .padding({ left: 6, right: 6, top: 2, bottom: 8 })
    .layoutWeight(4)
    .width('100%');
  }

  @Builder
  operatorPanelRow() {
    Row({ space: 18 }) {
      Row({ space: 6 }) {
        Text('△')
          .fontSize(16)
          .fontColor('#333333');
        Text('三角学')
          .fontSize(15)
          .fontColor('#333333');
        Text('∨')
          .fontSize(12)
          .fontColor('#666666');
      }
      .onClick(() => {
        this.showTrigFlyout = !this.showTrigFlyout;
        this.showFuncFlyout = false;
      })
      .bindPopup(this.showTrigFlyout, {
        builder: () => { this.trigFlyoutContent(); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#F1F1F1'
      });

      Row({ space: 6 }) {
        Text('ƒ')
          .fontSize(16)
          .fontColor('#333333');
        Text('函数')
          .fontSize(15)
          .fontColor('#333333');
        Text('∨')
          .fontSize(12)
          .fontColor('#666666');
      }
      .onClick(() => {
        this.showFuncFlyout = !this.showFuncFlyout;
        this.showTrigFlyout = false;
      })
      .bindPopup(this.showFuncFlyout, {
        builder: () => { this.funcFlyoutContent(); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#F1F1F1'
      });
      Blank();
    }
    .height(32)
    .width('100%')
    .padding({ left: 12, right: 12 });
  }

  @Builder
  trigFlyoutContent() {
    Row({ space: 8 }) {
      Column({ space: 6 }) {
        Button(this.trigShift ? '2ⁿᵈ' : '⁻¹')
          .fontSize(14)
          .fontColor('#1A1A1A')
          .backgroundColor(this.trigShift ? '#CFE8FF' : '#FFFFFF')
          .borderRadius(5)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => {
            this.trigShift = !this.trigShift;
          });
        Button('hyp')
          .fontSize(14)
          .fontColor('#1A1A1A')
          .backgroundColor(this.trigHyp ? '#CFE8FF' : '#FFFFFF')
          .borderRadius(5)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => {
            this.trigHyp = !this.trigHyp;
          });
      }
      .layoutWeight(1)
      .height('100%');

      ForEach([0, 1, 2], (col: number) => {
        Column({ space: 6 }) {
          Button(this.trigFunctionLabel(col))
            .fontSize(14)
            .fontColor('#1A1A1A')
            .backgroundColor('#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => this.handleScientificRowKey(this.trigFunctionLabel(col), 'scientific'));
          Button(this.trigFunctionLabel(col + 3))
            .fontSize(14)
            .fontColor('#1A1A1A')
            .backgroundColor('#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => this.handleScientificRowKey(this.trigFunctionLabel(col + 3), 'scientific'));
        }
        .layoutWeight(1)
        .height('100%');
      }, (col: number) => 'trigcol' + col.toString());
    }
    .padding(8)
    .width(300)
    .height(96);
  }

  @Builder
  funcFlyoutContent() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        ForEach(['abs', 'floor', 'ceil'], (label: string) => {
          Button(label)
            .fontSize(14)
            .fontColor('#1A1A1A')
            .backgroundColor('#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => this.handleFuncFlyoutKey(label));
        }, (label: string) => 'func' + label);
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 6 }) {
        ForEach(['rand', 'DMS', 'DEG'], (label: string) => {
          Button(label)
            .fontSize(14)
            .fontColor('#1A1A1A')
            .backgroundColor('#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => this.handleFuncFlyoutKey(label));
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
  scientificFunctionColumn() {
    Column({ space: 4 }) {
      this.scientificKey(this.scientificFunctionLabel(0), 'scientific');
      this.scientificKey(this.scientificFunctionLabel(1), 'scientific');
      this.scientificKey(this.scientificFunctionLabel(2), 'scientific');
      this.scientificKey(this.scientificFunctionLabel(3), 'scientific');
      this.scientificKey(this.scientificFunctionLabel(4), 'scientific');
      this.scientificKey(this.scientificFunctionLabel(5), 'scientific');
    }
    .layoutWeight(1)
    .width('100%')
    .height('100%');
  }

  @Builder
  keypadRow(labels: string[], kind: string) {
    Row({ space: 4 }) {
      ForEach(labels, (label: string) => {
        this.scientificKey(label, kind);
      }, (label: string) => kind + label);
    }
    .layoutWeight(1)
    .width('100%');
  }

  @Builder
  functionRow(labels: string[], kinds: string[]) {
    Row({ space: 4 }) {
      ForEach(labels, (label: string, index: number) => {
        if (label === '2nd') {
          Button(this.scientificShift ? '2ⁿᵈ' : '2nd')
            .fontSize(14)
            .fontColor('#1A1A1A')
            .backgroundColor(this.scientificShift ? '#CFE8FF' : this.functionBackground)
            .borderRadius(5)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => {
              this.scientificShift = !this.scientificShift;
            });
        } else {
          Button(label)
            .fontSize(kinds[index] === 'operator' ? 18 : 14)
            .fontColor('#1A1A1A')
            .backgroundColor(this.angleMode === label ? '#CFE8FF' : this.functionBackground)
            .borderRadius(5)
            .layoutWeight(1)
            .height('100%')
            .onClick(() => this.handleScientificRowKey(label, kinds[index]));
        }
      }, (label: string) => label);
    }
    .layoutWeight(1)
    .height(44)
    .width('100%');
  }

  @Builder
  scientificKey(label: string, kind: string = 'operator') {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 22 : (kind === 'operator' ? 18 : 18))
      .fontColor(kind === 'equals' ? '#FFFFFF' : '#1A1A1A')
      .backgroundColor(kind === 'equals' ? this.blue : (kind === 'number' ? this.keyBackground : this.functionBackground))
      .borderRadius(5)
      .height('100%')
      .onClick(() => this.handleScientificRowKey(label, kind));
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
    const inverses: string[] = ['⁻¹'];
    return base[index] + inverses[0];
  }

  private handleFuncFlyoutKey(label: string): void {
    if (label === 'DMS' || label === 'DEG') {
      this.showFuncFlyout = false;
      return;
    }
    this.handleScientificRowKey(label, 'scientific');
    this.showFuncFlyout = false;
  }

  private toggleTrigFlyout(): void {
    this.showTrigFlyout = !this.showTrigFlyout;
    this.showFuncFlyout = false;
  }

  private toggleFuncFlyout(): void {
    this.showFuncFlyout = !this.showFuncFlyout;
    this.showTrigFlyout = false;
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

  build() {
    Row() {
      Column() {
      Row() {
        Text('☰')
          .fontSize(24)
          .fontColor('#333333')
          .width(36)
          .textAlign(TextAlign.Center);
        Text(this.scientificMode ? '科学' : '标准')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .margin({ left: 8 })
          .onClick(() => this.toggleScientificMode());
        Blank();
        Text('▱')
          .fontSize(23)
          .fontColor('#555555')
          .width(40)
          .textAlign(TextAlign.Center)
          .onClick(() => this.toggleHistoryPanel());
      }
      .height(54)
      .width('100%')
      .padding({ left: 12, right: 8 });

      if (this.showHistoryPanel && !this.isDocked) {
        Column() {
          Row() {
            Text(this.sidePaneTab)
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A');
            Blank();
            Text('清空')
              .fontSize(15)
              .fontColor((this.sidePaneTab === '历史记录' ? this.history.length > 0 : this.hasMemory) ? this.blue : '#A9A9A9')
              .onClick(() => this.sidePaneTab === '历史记录' ? this.clearHistory() : this.clearMemory());
          }
          .height(48)
          .width('100%')
          .padding({ left: 16, right: 16 });
          if (this.sidePaneTab === '历史记录' && this.history.length === 0) {
            Text('尚无历史记录')
              .fontSize(15)
              .fontColor('#777777')
              .width('100%')
              .textAlign(TextAlign.Center)
              .layoutWeight(1);
          } else if (this.sidePaneTab === '历史记录') {
            List() {
              ForEach(this.history, (item: string, index: number) => {
                ListItem() {
                  Text(item)
                    .fontSize(17)
                    .fontColor('#333333')
                    .textAlign(TextAlign.End)
                    .width('100%')
                    .padding({ left: 16, right: 16, top: 16, bottom: 16 })
                    .onClick(() => this.restoreHistoryItem(index));
                }
              }, (item: string, index: number) => index.toString() + item);
            }
            .layoutWeight(1)
            .width('100%');
          } else if (this.hasMemory) {
            Text(this.memory.toString())
              .fontSize(24)
              .fontColor('#333333')
              .textAlign(TextAlign.End)
              .width('100%')
              .padding({ left: 16, right: 16, top: 16 });
          } else {
            Text('尚无记忆')
              .fontSize(15)
              .fontColor('#777777')
              .width('100%')
              .textAlign(TextAlign.Center)
              .layoutWeight(1);
          }
        }
        .height(300)
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius(12)
        .margin({ left: 12, right: 12, top: 6, bottom: 6 });
      }

      Column() {
        Text(this.expression)
          .fontSize(16)
          .fontColor('#666666')
          .textAlign(TextAlign.End)
          .width('100%')
          .height(26);
        Text(this.display)
          .fontSize(42)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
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

      if (this.scientificMode) {
        Row({ space: 14 }) {
          Text(this.angleMode)
            .fontSize(13)
            .fontColor('#555555')
            .padding({ left: 14, right: 8 })
            .onClick(() => this.toggleAngleMode());
          Text('F-E')
            .fontSize(13)
            .fontColor('#555555')
            .padding({ left: 8, right: 8 })
            .onClick(() => this.toggleScientificNotation());
          Blank();
        }
        .height(24)
        .width('100%');
      }

      Row({ space: 4 }) {
        Text('MC').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.clearMemory());
        Text('MR').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.recallMemory());
        Text('M+').fontSize(14).fontColor('#333333').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memoryAdd());
        Text('M−').fontSize(14).fontColor('#333333').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memorySubtract());
        Text('MS').fontSize(14).fontColor('#333333').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memoryStore());
        Text('M▾').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.openMemoryPanel());
      }
      .height(34)
      .width('100%')
      .padding({ left: 14, right: 14 });

      if (this.scientificMode) {
        this.scientificKeypad();
      } else {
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
        .width('100%');
      }
    }
    .backgroundColor(this.pageBackground)
    .width(this.isDocked ? (this.isUltraWide ? '68%' : '60%') : '100%')
    .height('100%')
    .padding({ top: 8 });
      if (this.isDocked) {
        Column() {
          Row({ space: 24 }) {
            Column() {
              Text('历史记录')
                .fontSize(18)
                .fontColor(this.sidePaneTab === '历史记录' ? '#1A1A1A' : '#666666')
                .onClick(() => this.sidePaneTab = '历史记录');
              if (this.sidePaneTab === '历史记录') {
                Divider().color(this.blue).strokeWidth(3).width(24).margin({ top: 8 });
              }
            }
            Column() {
              Text('记忆')
                .fontSize(18)
                .fontColor(this.sidePaneTab === '记忆' ? '#1A1A1A' : '#666666')
                .onClick(() => this.sidePaneTab = '记忆');
              if (this.sidePaneTab === '记忆') {
                Divider().color(this.blue).strokeWidth(3).width(24).margin({ top: 8 });
              }
            }
            Blank();
          }
          .height(50)
          .width('100%')
          .padding({ left: 20, right: 16, top: 10 });

          if (this.sidePaneTab === '历史记录') {
            if (this.history.length === 0) {
              Text('尚无历史记录。')
                .fontSize(16)
                .fontColor('#555555')
                .width('100%')
                .padding({ left: 20, top: 24 });
            } else {
              List() {
                ForEach(this.history, (item: string, index: number) => {
                  ListItem() {
                    Text(item)
                      .fontSize(17)
                      .fontColor('#333333')
                      .textAlign(TextAlign.End)
                      .width('100%')
                      .padding({ left: 16, right: 16, top: 14, bottom: 14 })
                      .onClick(() => this.restoreHistoryItem(index));
                  }
                }, (item: string, index: number) => index.toString() + item);
              }
              .layoutWeight(1)
              .width('100%');
              Text('清空历史记录')
                .fontSize(15)
                .fontColor(this.blue)
                .width('100%')
                .padding({ left: 20, top: 10, bottom: 14 })
                .onClick(() => this.clearHistory());
            }
          } else if (this.hasMemory) {
            Text(this.memory.toString())
              .fontSize(18)
              .fontColor('#333333')
              .textAlign(TextAlign.End)
              .width('100%')
              .padding({ left: 20, right: 20, top: 18 });
          } else {
            Text('尚无记忆。')
              .fontSize(16)
              .fontColor('#555555')
              .width('100%')
              .padding({ left: 20, top: 24 });
          }
        }
        .height('100%')
        .width(this.isUltraWide ? '32%' : '40%')
        .backgroundColor('#F1F1F8');
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Start)
    .onAreaChange((_oldValue: Area, _newValue: Area) => {
      const widthBreakpoint = this.getUIContext().getWindowWidthBreakpoint();
      this.isDocked = widthBreakpoint === WidthBreakpoint.WIDTH_MD ||
        widthBreakpoint === WidthBreakpoint.WIDTH_LG ||
        widthBreakpoint === WidthBreakpoint.WIDTH_XL;
      this.isUltraWide = widthBreakpoint === WidthBreakpoint.WIDTH_LG ||
        widthBreakpoint === WidthBreakpoint.WIDTH_XL;
    });
  }

  private handleKey(label: string): void {
    this.engine.press(label);
    this.syncEngineState();
  }

  private handleScientificRowKey(label: string, kind: string): void {
    if (label === '2nd') return;
    if (label === '(') {
      this.engine.pressParenthesis(true);
      this.syncEngineState();
      return;
    }
    if (label === ')') {
      this.engine.pressParenthesis(false);
      this.syncEngineState();
      return;
    }
    if (kind === 'scientific') {
      this.engine.pressScientific(label);
      this.syncEngineState();
      return;
    }
    this.handleKey(label);
  }

  private toggleAngleMode(): void {
    const nextMode: string = this.angleMode === 'DEG' ? 'RAD' : 'DEG';
    this.engine.setAngleMode(nextMode);
    this.angleMode = nextMode;
  }

  private toggleScientificNotation(): void {
    this.engine.toggleScientificNotation();
    this.syncEngineState();
  }

  private toggleScientificMode(): void {
    this.scientificMode = !this.scientificMode;
    this.showHistoryPanel = false;
  }

  private syncEngineState(): void {
    const snapshot = this.engine.getSnapshot();
    this.display = snapshot.display;
    this.expression = snapshot.expression;
    this.history = snapshot.history;
    this.memory = snapshot.memory;
    this.hasMemory = snapshot.hasMemory;
    this.pendingOperator = snapshot.pendingOperator;
    this.storedValue = snapshot.storedValue;
    this.waitingForOperand = snapshot.waitingForOperand;
  }

  private clearMemory(): void {
    this.engine.memoryClear();
    this.syncEngineState();
  }

  private memoryStore(): void {
    this.engine.memoryStore();
    this.syncEngineState();
  }

  private openMemoryPanel(): void {
    this.sidePaneTab = '记忆';
    this.showHistoryPanel = true;
  }

  private memoryAdd(): void {
    this.engine.memoryAdd();
    this.syncEngineState();
  }
  private memorySubtract(): void {
    this.engine.memorySubtract();
    this.syncEngineState();
  }
  private recallMemory(): void {
    this.engine.memoryRecall();
    this.syncEngineState();
  }
  private toggleHistoryPanel(): void {
    this.showHistoryPanel = !this.showHistoryPanel;
  }

  private clearHistory(): void {
    this.engine.clearHistory();
    this.syncEngineState();
  }

  private restoreHistoryItem(index: number): void {
    this.engine.restoreHistoryItem(index);
    this.syncEngineState();
    this.showHistoryPanel = false;
  }
}
