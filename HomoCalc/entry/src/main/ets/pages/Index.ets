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
  @State scientificCategory: string = 'functions';
  @State angleMode: string = 'DEG';
  @State showTrigMenu: boolean = false;
  @State showFuncMenu: boolean = false;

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
      Row({ space: 6 }) {
        Text('△  三角学  ∨')
          .layoutWeight(1)
          .fontSize(14)
          .fontColor('#333333')
          .onClick(() => {
            this.showTrigMenu = !this.showTrigMenu;
            this.showFuncMenu = false;
          })
          .bindMenu(this.showTrigMenu, [
            { value: 'sin', action: () => this.handleScientificRowKey('sin', 'scientific') },
            { value: 'cos', action: () => this.handleScientificRowKey('cos', 'scientific') },
            { value: 'tan', action: () => this.handleScientificRowKey('tan', 'scientific') },
            { value: 'sin⁻¹', action: () => this.handleScientificRowKey('sin⁻¹', 'scientific') },
            { value: 'cos⁻¹', action: () => this.handleScientificRowKey('cos⁻¹', 'scientific') },
            { value: 'tan⁻¹', action: () => this.handleScientificRowKey('tan⁻¹', 'scientific') },
            { value: 'sinh', action: () => this.handleScientificRowKey('sinh', 'scientific') },
            { value: 'cosh', action: () => this.handleScientificRowKey('cosh', 'scientific') },
            { value: 'tanh', action: () => this.handleScientificRowKey('tanh', 'scientific') },
          ]);
        Text('ƒ  函数  ∨')
          .layoutWeight(1)
          .fontSize(14)
          .fontColor('#333333')
          .onClick(() => {
            this.showFuncMenu = !this.showFuncMenu;
            this.showTrigMenu = false;
          })
          .bindMenu(this.showFuncMenu, [
            { value: 'x²', action: () => this.handleScientificRowKey('x²', 'scientific') },
            { value: 'x³', action: () => this.handleScientificRowKey('x³', 'scientific') },
            { value: 'x!', action: () => this.handleScientificRowKey('x!', 'scientific') },
            { value: '∛x', action: () => this.handleScientificRowKey('∛x', 'scientific') },
            { value: 'floor', action: () => this.handleScientificRowKey('floor', 'scientific') },
            { value: 'ceil', action: () => this.handleScientificRowKey('ceil', 'scientific') },
            { value: 'rand', action: () => this.handleScientificRowKey('rand', 'scientific') },
            { value: 'nPr', action: () => this.handleScientificRowKey('nPr', 'scientific') },
            { value: 'nCr', action: () => this.handleScientificRowKey('nCr', 'scientific') },
          ]);
      }
      .height(32)
      .width('100%')
      .padding({ left: 12, right: 12 });

      this.scientificRow(['2nd', 'π', 'e', 'C', '⌫'], ['operator', 'scientific', 'scientific', 'operator', 'operator']);
      this.scientificRow([this.scientificFunctionLabel(0), '1/x', 'abs', 'eˣ', 'mod'], ['scientific', 'scientific', 'scientific', 'scientific', 'scientific']);
      this.scientificRow([this.scientificFunctionLabel(1), '√x', '(', ')', '÷'], ['scientific', 'scientific', 'operator', 'operator', 'operator']);
      this.scientificRow(['xʸ', '7', '8', '9', '×'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificRow(['10ˣ', '4', '5', '6', '−'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificRow(['log', '1', '2', '3', '+'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificRow(['ln', '±', '0', '.', '='], ['scientific', 'operator', 'number', 'number', 'equals']);
    }
    .padding({ left: 6, right: 6, top: 2, bottom: 8 })
    .layoutWeight(4)
    .width('100%');
  }

  @Builder
  scientificRow(labels: string[], kinds: string[]) {
    Row({ space: 4 }) {
      ForEach(labels, (label: string, index: number) => {
        Button(label)
          .layoutWeight(1)
          .fontSize(kinds[index] === 'equals' ? 20 : 16)
          .fontColor(kinds[index] === 'equals' ? '#FFFFFF' : '#222222')
          .backgroundColor(kinds[index] === 'equals' ? this.blue : (kinds[index] === 'number' ? '#FFFFFF' : this.functionBackground))
          .borderRadius(5)
          .height('100%')
          .onClick(() => this.handleScientificRowKey(label, kinds[index]));
      }, (label: string) => label);
    }
    .layoutWeight(1)
    .width('100%');
  }

  private scientificFunctionLabel(index: number): string {
    const trigLabels: string[] = ['sin', 'cos', 'tan', 'sin⁻¹', 'cos⁻¹', 'tan⁻¹'];
    const functionLabels: string[] = ['x²', 'x³', 'x!', '∛x', 'sinh', 'cosh'];
    return this.scientificCategory === 'trig' ? trigLabels[index] : functionLabels[index];
  }

  @Builder
  scientificKey(label: string, kind: string = 'operator') {
    Button(label)
      .layoutWeight(1)
      .fontSize(15)
      .fontColor('#1A1A1A')
      .backgroundColor(this.angleMode === label ? '#CFE8FF' : this.functionBackground)
      .borderRadius(6)
      .height('100%')
      .onClick(() => this.handleScientificKey(label));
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

  private handleScientificKey(label: string): void {
    if (label === 'F-E') {
      this.toggleScientificNotation();
      return;
    }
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
    this.engine.pressScientific(label);
    this.angleMode = this.engine.angleMode;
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
