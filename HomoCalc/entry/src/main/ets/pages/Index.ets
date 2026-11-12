import { CalculatorEngine } from '../model/CalculatorEngine';
import { ProgrammerEngine } from '../model/ProgrammerEngine';
import { UnitConverterEngine, UNIT_CATEGORIES, UnitDefinition, UnitCategory } from '../model/UnitConverterEngine';
import { DateCalcEngine } from '../model/DateCalcEngine';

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
  @State showModeMenu: boolean = false;
  @State programmerMode: boolean = false;
  @State converterMode: boolean = false;
  @State dateMode: boolean = false;
  @State progDisplay: string = '0';
  @State progExpression: string = '';
  @State progHistory: string[] = [];
  @State progRadix: number = 10;
  @State progBitWidth: number = 64;
  @State progHexEnabled: boolean = false;
  @State progBits: number[] = [];
  @State unitCategory: string = 'length';
  @State unitFrom: string = 'm';
  @State unitTo: string = 'ft';
  @State unitInput: string = '0';
  @State unitOutput: string = '0';
  @State showUnitCategoryPicker: boolean = false;
  @State showUnitFromPicker: boolean = false;
  @State showUnitToPicker: boolean = false;
  @State dateCalcType: string = 'diff';
  @State dateFrom: Date = new Date();
  @State dateTo: Date = new Date();
  @State dateOffsetFrom: Date = new Date();
  @State dateYearOffset: number = 0;
  @State dateMonthOffset: number = 0;
  @State dateDayOffset: number = 0;
  @State dateIsAdd: boolean = true;
  @State dateDiffDisplay: string = '';
  @State dateOffsetDisplay: string = '';
  @State showDatePicker: number = 0;
  @State showSideBar: boolean = false;
  @State settingsMode: boolean = false;
  @State appTheme: string = '系统';

  private engine: CalculatorEngine = new CalculatorEngine();
  private programmerEngine: ProgrammerEngine = new ProgrammerEngine();
  private unitEngine: UnitConverterEngine = new UnitConverterEngine();
  private dateEngine: DateCalcEngine = new DateCalcEngine();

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
      this.scientificGridRow(['2nd', 'π', 'e', 'C', '⌫'], ['toggle', 'scientific', 'scientific', 'operator', 'operator']);
      this.scientificGridRow([this.scientificFunctionLabel(0), '1/x', 'abs', 'exp', 'mod'], ['scientific', 'scientific', 'scientific', 'scientific', 'scientific']);
      this.scientificGridRow([this.scientificFunctionLabel(1), '(', ')', 'x!', '÷'], ['scientific', 'operator', 'operator', 'scientific', 'operator']);
      this.scientificGridRow([this.scientificFunctionLabel(2), '7', '8', '9', '×'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificGridRow([this.scientificFunctionLabel(3), '4', '5', '6', '−'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificGridRow([this.scientificFunctionLabel(4), '1', '2', '3', '+'], ['scientific', 'number', 'number', 'number', 'operator']);
      this.scientificGridRow([this.scientificFunctionLabel(5), '±', '0', '.', '='], ['scientific', 'operator', 'number', 'number', 'equals']);
    }
    .padding({ left: 6, right: 6, top: 2, bottom: 8 })
    .layoutWeight(4)
    .width('100%');
  }

  @Builder
  scientificGridRow(labels: string[], kinds: string[]) {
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
          this.scientificKey(label, kinds[index]);
        }
      }, (label: string) => label);
    }
    .layoutWeight(1)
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
    SideBarContainer(SideBarContainerType.Embed) {
      Column() {
        Text('计算器')
          .fontSize(12)
          .fontColor('#999999')
          .width('100%')
          .padding({ left: 20, top: 16, bottom: 8 });
        this.sideBarItem('标准', '🧮');
        this.sideBarItem('科学', '🔬');
        this.sideBarItem('程序员', '</>');
        this.sideBarItem('转换器', '📐');
        this.sideBarItem('日期计算', '📅');
        Blank();
        this.sideBarItem('设置', '⚙️');
      }
      .width(280)
      .height('100%')
      .backgroundColor('#F7F7F7')
      .padding({ bottom: 16 });

      Row() {
      Column() {
        Row() {
          Text('☰')
            .fontSize(24)
            .fontColor('#333333')
            .width(36)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.showSideBar = !this.showSideBar; });
          Text(this.settingsMode ? '设置' : this.currentModeLabel())
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .margin({ left: 8 })
            .onClick(() => this.toggleScientificMode());
          Blank();
          if (!this.settingsMode) {
            Text('▱')
              .fontSize(23)
              .fontColor('#555555')
              .width(40)
              .textAlign(TextAlign.Center)
              .onClick(() => this.toggleHistoryPanel());
          }
        }
        .height(54)
        .width('100%')
        .padding({ left: 12, right: 8 });

        if (this.settingsMode) {
          this.settingsBody();
        } else if (!this.converterMode && !this.dateMode && !this.settingsMode && this.showHistoryPanel && !this.isDocked) {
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

      if (this.programmerMode) {
        this.programmerBody();
      } else if (this.converterMode) {
        this.converterBody();
      } else if (this.dateMode) {
        this.dateCalculatorBody();
      } else {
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
    }
    .backgroundColor(this.pageBackground)
    .width(this.isDocked ? (this.isUltraWide ? '68%' : '60%') : '100%')
    .height('100%')
    .padding({ top: 8 });
      if (this.isDocked && !this.converterMode && !this.dateMode && !this.settingsMode) {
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
    .backgroundColor(this.pageBackground)
    .width('100%')
    .height('100%')
    .alignItems(VerticalAlign.Top);
    }
    .showSideBar(this.showSideBar)
    .showControlButton(false)
    .sideBarWidth(280)
    .width('100%')
    .height('100%')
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

  @Builder
  sideBarItem(label: string, icon: string) {
    Row({ space: 14 }) {
      if (this.currentSideBarLabel() === label) {
        Divider().color(this.blue).strokeWidth(3).width(3).height(24);
      }
      Text(icon)
        .fontSize(18)
        .fontColor(this.currentSideBarLabel() === label ? this.blue : '#1A1A1A')
        .width(24)
        .textAlign(TextAlign.Center);
      Text(label)
        .fontSize(15)
        .fontColor(this.currentSideBarLabel() === label ? this.blue : '#1A1A1A')
        .fontWeight(this.currentSideBarLabel() === label ? FontWeight.Medium : FontWeight.Regular);
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ left: 18, right: 16 })
    .onClick(() => {
      if (label === '设置') {
        this.settingsMode = true;
      } else {
        this.settingsMode = false;
        this.selectMode(label);
      }
      this.showSideBar = false;
    });
  }

  private currentSideBarLabel(): string {
    if (this.settingsMode) return '设置';
    return this.currentModeLabel();
  }

  @Builder
  settingsBody() {
    Column() {
      Text('设置')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1A1A1A')
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 16 });

      Scroll() {
        Column() {
          Text('外观')
            .fontSize(14)
            .fontColor('#999999')
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 8 });

          Column() {
            Row() {
              Text('应用程序主题')
                .fontSize(16)
                .fontColor('#1A1A1A');
              Blank();
              Text(this.appTheme + ' ▾')
                .fontSize(14)
                .fontColor('#666666');
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });

            Divider().color('#E5E5E5').strokeWidth(1);

            Column({ space: 12 }) {
              this.themeRadioButton('浅色', '浅色');
              this.themeRadioButton('深色', '深色');
              this.themeRadioButton('系统', '系统');
            }
            .width('100%')
            .padding({ left: 16, top: 12, bottom: 12 });
          }
          .backgroundColor('#FFFFFF')
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('关于')
            .fontSize(14)
            .fontColor('#999999')
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Column() {
            Row() {
              Text('计算器')
                .fontSize(16)
                .fontColor('#1A1A1A');
              Blank();
              Text('版本 11.2607.0.0')
                .fontSize(14)
                .fontColor('#666666');
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });
          }
          .backgroundColor('#FFFFFF')
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('发送反馈')
            .fontSize(15)
            .fontColor(this.blue)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Text('若要了解如何参与 Windows 计算器，请在 GitHub 上查看该项目。')
            .fontSize(14)
            .fontColor('#666666')
            .width('100%')
            .padding({ left: 20, top: 12, bottom: 16 });
        }
        .width('100%');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .width('100%')
    .height('100%');
  }

  @Builder
  themeRadioButton(label: string, value: string) {
    Row({ space: 12 }) {
      Radio({ value: label, group: 'theme' })
        .checked(this.appTheme === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.appTheme = value;
          }
        });
      Text(label)
        .fontSize(15)
        .fontColor('#1A1A1A');
      Blank();
    }
    .width('100%');
  }

  private currentModeLabel(): string {
    if (this.programmerMode) return '程序员';
    if (this.scientificMode) return '科学';
    if (this.converterMode) return '转换器';
    if (this.dateMode) return '日期计算';
    return '标准';
  }

  private selectMode(mode: string): void {
    this.programmerMode = mode === '程序员';
    this.scientificMode = mode === '科学';
    this.converterMode = mode === '转换器';
    this.dateMode = mode === '日期计算';
    if (this.converterMode) {
      this.syncUnitState();
    }
    if (this.dateMode) {
      this.syncDateState();
    }
    this.showModeMenu = false;
    this.showHistoryPanel = false;
  }

  @Builder
  programmerBody() {
    Column({ space: 6 }) {
      Row({ space: 4 }) {
        this.radixButton('HEX', 16);
        this.radixButton('DEC', 10);
        this.radixButton('OCT', 8);
        this.radixButton('BIN', 2);
      }
      .width('100%')
      .padding({ left: 12, right: 12 });

      Row({ space: 4 }) {
        this.bitWidthButton('QWORD', 64);
        this.bitWidthButton('DWORD', 32);
        this.bitWidthButton('WORD', 16);
        this.bitWidthButton('BYTE', 8);
      }
      .width('100%')
      .padding({ left: 12, right: 12 });

      Column() {
        Text(this.progExpression)
          .fontSize(14)
          .fontColor('#888888')
          .textAlign(TextAlign.End)
          .width('100%')
          .height(20);
        Text(this.progDisplay)
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .height(48);
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 2, bottom: 2 });

      this.bitFlipPanel();

      Column({ space: 4 }) {
        Row({ space: 4 }) {
          this.programmerKey('And', 'bitwise');
          this.programmerKey('Or', 'bitwise');
          this.programmerKey('Xor', 'bitwise');
          this.programmerKey('Not', 'bitwise');
          this.programmerKey('Nand', 'bitwise');
          this.programmerKey('Nor', 'bitwise');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('Rol', 'bitwise');
          this.programmerKey('Ror', 'bitwise');
          this.programmerKey('Lsh', 'bitwise');
          this.programmerKey('Rsh', 'bitwise');
          this.programmerKey('CE', 'operator');
          this.programmerKey('C', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('A', 'number');
          this.programmerKey('B', 'number');
          this.programmerKey('(', 'operator');
          this.programmerKey(')', 'operator');
          this.programmerKey('mod', 'operator');
          this.programmerKey('⌫', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('C', 'number');
          this.programmerKey('D', 'number');
          this.programmerKey('7', 'number');
          this.programmerKey('8', 'number');
          this.programmerKey('9', 'number');
          this.programmerKey('÷', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('E', 'number');
          this.programmerKey('F', 'number');
          this.programmerKey('4', 'number');
          this.programmerKey('5', 'number');
          this.programmerKey('6', 'number');
          this.programmerKey('×', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('1', 'number');
          this.programmerKey('2', 'number');
          this.programmerKey('3', 'number');
          this.programmerKey('±', 'operator');
          this.programmerKey('.', 'operator');
          this.programmerKey('−', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          Button('0')
            .fontSize(20)
            .fontColor('#1A1A1A')
            .fontWeight(FontWeight.Medium)
            .backgroundColor(this.keyBackground)
            .borderRadius(5)
            .layoutWeight(2)
            .height('100%')
            .onClick(() => this.handleProgrammerKey('0', 'number'));
          this.programmerKey('+', 'operator');
          this.programmerKey('=', 'equals');
        }
        .layoutWeight(1)
        .width('100%');
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 8 });
    }
    .width('100%')
    .layoutWeight(1);
  }

  @Builder
  radixButton(label: string, radix: number) {
    Button(label)
      .fontSize(13)
      .fontColor(this.progRadix === radix ? '#FFFFFF' : '#333333')
      .fontWeight(this.progRadix === radix ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(this.progRadix === radix ? this.blue : this.keyBackground)
      .borderRadius(6)
      .layoutWeight(1)
      .height(34)
      .onClick(() => this.setProgRadix(radix));
  }

  @Builder
  bitWidthButton(label: string, width: number) {
    Button(label)
      .fontSize(12)
      .fontColor(this.progBitWidth === width ? '#FFFFFF' : '#555555')
      .fontWeight(this.progBitWidth === width ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(this.progBitWidth === width ? '#0067C0' : this.functionBackground)
      .borderRadius(6)
      .layoutWeight(1)
      .height(30)
      .onClick(() => this.setProgBitWidth(width));
  }

  @Builder
  bitFlipPanel() {
    Column({ space: 3 }) {
      ForEach(this.getBitFlipRows(), (row: number[], rowIndex: number) => {
        Row({ space: 2 }) {
          ForEach(row, (bitArrayIndex: number) => {
            Text(this.progBits[bitArrayIndex] === 1 ? '1' : '0')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.progBits[bitArrayIndex] === 1 ? '#FFFFFF' : '#999999')
              .textAlign(TextAlign.Center)
              .width(26)
              .height(22)
              .borderRadius(3)
              .backgroundColor(this.progBits[bitArrayIndex] === 1 ? '#0067C0' : '#EEEEEE')
              .onClick(() => {
                const bitPos: number = this.progBitWidth - 1 - bitArrayIndex;
                this.toggleProgBit(bitPos);
              });
          }, (bitArrayIndex: number) => 'bit' + bitArrayIndex.toString());
        }
        .width('100%')
        .justifyContent(FlexAlign.Center);
      }, (row: number[], rowIndex: number) => 'bitrow' + rowIndex.toString());
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 2, bottom: 2 });
  }

  private getBitFlipRows(): number[][] {
    const rows: number[][] = [];
    const rowCount: number = this.progBitWidth / 8;
    for (let r = 0; r < rowCount; r++) {
      const row: number[] = [];
      const start: number = r * 8;
      for (let i = start; i < start + 8; i++) {
        row.push(i);
      }
      rows.push(row);
    }
    return rows;
  }

  @Builder
  programmerKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 22 : (kind === 'bitwise' ? 13 : 18))
      .fontColor(
        (kind === 'number' && !this.isHexDigitEnabled(label)) ? '#BBBBBB' :
        kind === 'equals' ? '#FFFFFF' : '#1A1A1A'
      )
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(
        (kind === 'number' && !this.isHexDigitEnabled(label)) ? '#F0F0F0' :
        kind === 'equals' ? this.blue :
        kind === 'operator' ? this.functionBackground :
        kind === 'bitwise' ? '#D6E8FA' : this.keyBackground
      )
      .borderRadius(5)
      .height('100%')
      .enabled(this.isHexDigitEnabled(label))
      .onClick(() => this.handleProgrammerKey(label, kind));
  }

  private isHexDigitEnabled(label: string): boolean {
    if (label === 'A' || label === 'B' || label === 'C' || label === 'D' || label === 'E' || label === 'F') {
      return this.progHexEnabled;
    }
    return true;
  }

  private handleProgrammerKey(label: string, kind: string): void {
    if (kind === 'bitwise') {
      if (label === 'Not') {
        this.programmerEngine.pressNot();
      } else {
        this.programmerEngine.pressOperator(label);
      }
      this.syncProgrammerState();
      return;
    }
    if (kind === 'operator') {
      if (label === 'C') {
        this.programmerEngine.clear();
      } else if (label === 'CE') {
        this.programmerEngine.clearEntry();
      } else if (label === '⌫') {
        this.programmerEngine.backspace();
      } else if (label === '±') {
        this.programmerEngine.negate();
      } else if (label === '(') {
        this.programmerEngine.pressParenthesis(true);
      } else if (label === ')') {
        this.programmerEngine.pressParenthesis(false);
      } else if (label === '.') {
        return;
      } else {
        this.programmerEngine.pressOperator(label);
      }
      this.syncProgrammerState();
      return;
    }
    if (kind === 'equals') {
      this.programmerEngine.pressEquals();
      this.syncProgrammerState();
      return;
    }
    if (kind === 'number') {
      if (label === '.') return;
      this.programmerEngine.inputDigit(label);
      this.syncProgrammerState();
    }
  }

  private syncProgrammerState(): void {
    const snapshot = this.programmerEngine.getSnapshot();
    this.progDisplay = snapshot.display;
    this.progExpression = snapshot.expression;
    this.progHistory = snapshot.history;
    this.progRadix = snapshot.radix;
    this.progBitWidth = snapshot.bitWidth;
    this.progHexEnabled = snapshot.hexEnabled;
    this.progBits = snapshot.bits;
  }

  private setProgRadix(radix: number): void {
    this.programmerEngine.setRadix(radix);
    this.syncProgrammerState();
  }

  private setProgBitWidth(width: number): void {
    this.programmerEngine.setBitWidth(width);
    this.syncProgrammerState();
  }

  private toggleProgBit(bitPos: number): void {
    this.programmerEngine.toggleBit(bitPos);
    this.syncProgrammerState();
  }

  @Builder
  converterBody() {
    if (this.isDocked) {
      Row({ space: 24 }) {
        Column({ space: 16 }) {
          Row({ space: 8 }) {
            Text('单位类型')
              .fontSize(14)
              .fontColor('#666666');
            Text(this.unitCategory)
              .fontSize(15)
              .fontColor(this.blue)
              .fontWeight(FontWeight.Medium)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .backgroundColor('#FFFFFF')
              .borderRadius(6)
              .onClick(() => { this.showUnitCategoryPicker = !this.showUnitCategoryPicker; });
            if (this.showUnitCategoryPicker) {
              Column() {
                ForEach(UNIT_CATEGORIES, (cat: UnitCategory) => {
                  Text(cat.label)
                    .fontSize(14)
                    .fontColor(cat.label === this.unitCategory ? this.blue : '#1A1A1A')
                    .width('100%')
                    .height(36)
                    .padding({ left: 14, right: 14 })
                    .onClick(() => this.setUnitCategory(cat.key));
                }, (cat: UnitCategory) => cat.key)
              }
              .width(120)
              .backgroundColor('#FFFFFF')
              .borderRadius(8)
              .shadow({ radius: 8, color: 'rgba(0,0,0,0.15)' })
              .position({ x: 90, y: 40 });
            }
          }
          .width('100%');

          Column({ space: 8 }) {
            Text(this.unitInput)
              .fontSize(56)
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
              .textAlign(TextAlign.Start)
              .width('100%');
            Text(this.unitFrom + ' ▾')
              .fontSize(20)
              .fontColor('#333333')
              .onClick(() => { this.showUnitFromPicker = !this.showUnitFromPicker; });
          }
          .width('100%');

          Column({ space: 8 }) {
            Text(this.unitOutput)
              .fontSize(56)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.blue)
              .textAlign(TextAlign.Start)
              .width('100%');
            Text(this.unitTo + ' ▾')
              .fontSize(20)
              .fontColor('#333333')
              .onClick(() => { this.showUnitToPicker = !this.showUnitToPicker; });
          }
          .width('100%');
        }
        .width('45%')
        .padding({ left: 20, right: 20, top: 16, bottom: 16 });

        Column({ space: 8 }) {
          Row({ space: 4 }) {
            this.unitKey('CE', 'operator');
            this.unitKey('⌫', 'operator');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('7', 'number');
            this.unitKey('8', 'number');
            this.unitKey('9', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('4', 'number');
            this.unitKey('5', 'number');
            this.unitKey('6', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('1', 'number');
            this.unitKey('2', 'number');
            this.unitKey('3', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('0', 'number');
            this.unitKey('.', 'number');
          }
          .layoutWeight(1)
          .width('100%');
        }
        .width('55%')
        .padding({ left: 12, right: 12, bottom: 8 });
      }
      .width('100%')
      .layoutWeight(1);
    } else {
      Column({ space: 8 }) {
        Row({ space: 8 }) {
          Text('单位类型')
            .fontSize(14)
            .fontColor('#666666');
          Text(this.unitCategory)
            .fontSize(15)
            .fontColor(this.blue)
            .fontWeight(FontWeight.Medium)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor('#FFFFFF')
            .borderRadius(6)
            .onClick(() => { this.showUnitCategoryPicker = !this.showUnitCategoryPicker; });
          Blank();
          if (this.showUnitCategoryPicker) {
            Column() {
              ForEach(UNIT_CATEGORIES, (cat: UnitCategory) => {
                Text(cat.label)
                  .fontSize(14)
                  .fontColor(cat.label === this.unitCategory ? this.blue : '#1A1A1A')
                  .width('100%')
                  .height(36)
                  .padding({ left: 14, right: 14 })
                  .onClick(() => this.setUnitCategory(cat.key));
              }, (cat: UnitCategory) => cat.key)
            }
            .width(120)
            .backgroundColor('#FFFFFF')
            .borderRadius(8)
            .shadow({ radius: 8, color: 'rgba(0,0,0,0.15)' })
            .position({ x: 90, y: 40 });
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20 });

        Column({ space: 4 }) {
          Text(this.unitInput)
            .fontSize(34)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A1A')
            .textAlign(TextAlign.End)
            .width('100%');
          Text(this.unitFrom)
            .fontSize(14)
            .fontColor('#666666')
            .width('100%')
            .textAlign(TextAlign.End);
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: 4 });

        Column({ space: 4 }) {
          Text(this.unitOutput)
            .fontSize(34)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.blue)
            .textAlign(TextAlign.End)
            .width('100%');
          Text(this.unitTo)
            .fontSize(14)
            .fontColor('#666666')
            .width('100%')
            .textAlign(TextAlign.End);
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: 4 });

        Column({ space: 4 }) {
          Row({ space: 4 }) {
            this.unitKey('CE', 'operator');
            this.unitKey('⌫', 'operator');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('7', 'number');
            this.unitKey('8', 'number');
            this.unitKey('9', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('4', 'number');
            this.unitKey('5', 'number');
            this.unitKey('6', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('1', 'number');
            this.unitKey('2', 'number');
            this.unitKey('3', 'number');
          }
          .layoutWeight(1)
          .width('100%');
          Row({ space: 4 }) {
            this.unitKey('0', 'number');
            this.unitKey('.', 'number');
          }
          .layoutWeight(1)
          .width('100%');
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 8 });
      }
      .width('100%')
      .layoutWeight(1);
    }
  }

  @Builder
  unitKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 22 : 18)
      .fontColor(kind === 'equals' ? '#FFFFFF' : '#1A1A1A')
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'equals' ? this.blue : this.functionBackground)
      .borderRadius(5)
      .layoutWeight(1)
      .height('100%')
      .onClick(() => this.handleUnitKey(label, kind));
  }

  private handleUnitKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.unitEngine.backspace();
    } else if (label === 'C') {
      this.unitEngine.clearInput();
    } else if (label === '±') {
      this.unitEngine.negate();
    } else if (kind === 'number') {
      this.unitEngine.pressDigit(label);
    }
    this.syncUnitState();
  }

  @Builder
  dateCalculatorBody() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text('计算类型')
          .fontSize(14)
          .fontColor('#666666');
        Text(this.dateCalcType === 'diff' ? '日期差值' : '日期加减')
          .fontSize(15)
          .fontColor(this.blue)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor('#FFFFFF')
          .borderRadius(6)
          .onClick(() => {
            this.dateCalcType = this.dateCalcType === 'diff' ? 'offset' : 'diff';
            this.syncDateState();
          });
        Blank();
      }
      .width('100%')
      .padding({ left: 20, right: 20 });

      if (this.dateCalcType === 'diff') {
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Text('从')
              .fontSize(16)
              .fontColor('#333333');
            Text(this.formatDate(this.dateFrom))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor('#FFFFFF')
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 1; });
          }
          .width('100%');
          Row({ space: 8 }) {
            Text('到')
              .fontSize(16)
              .fontColor('#333333');
            Text(this.formatDate(this.dateTo))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor('#FFFFFF')
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 2; });
          }
          .width('100%');
          Column({ space: 6 }) {
            Text('相差')
              .fontSize(14)
              .fontColor('#666666')
              .width('100%');
            Text(this.dateDiffDisplay)
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
              .width('100%')
              .textAlign(TextAlign.Center);
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .borderRadius(8);
          if (this.showDatePicker > 0) {
            DatePicker({
              start: new Date(1, 0, 1),
              end: new Date(9999, 11, 31),
              selected: this.showDatePicker === 1 ? this.dateFrom : this.dateTo
            })
              .width('100%')
              .onDateChange((value: Date) => {
                if (this.showDatePicker === 1) {
                  this.dateEngine.setFromDate(value);
                  this.dateFrom = value;
                } else {
                  this.dateEngine.setToDate(value);
                  this.dateTo = value;
                }
                this.syncDateState();
              });
            Button('确定')
              .width('100%')
              .fontSize(16)
              .backgroundColor(this.blue)
              .onClick(() => { this.showDatePicker = 0; });
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 12 });
      } else {
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Text('起始日期')
              .fontSize(16)
              .fontColor('#333333');
            Text(this.formatDate(this.dateOffsetFrom))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor('#FFFFFF')
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 3; });
          }
          .width('100%');
          Row({ space: 8 }) {
            Text(this.dateIsAdd ? '加' : '减')
              .fontSize(16)
              .fontColor('#333333');
            Text(this.dateYearOffset.toString() + ' 年')
              .fontSize(15)
              .fontColor('#555555')
              .layoutWeight(1);
            Text(this.dateMonthOffset.toString() + ' 月')
              .fontSize(15)
              .fontColor('#555555')
              .layoutWeight(1);
            Text(this.dateDayOffset.toString() + ' 天')
              .fontSize(15)
              .fontColor('#555555')
              .layoutWeight(1);
          }
          .width('100%');
          Row({ space: 4 }) {
            this.dateOffsetKey('Y+', this.dateYearOffset, (v) => this.dateEngine.setYearOffset(v));
            this.dateOffsetKey('M+', this.dateMonthOffset, (v) => this.dateEngine.setMonthOffset(v));
            this.dateOffsetKey('D+', this.dateDayOffset, (v) => this.dateEngine.setDayOffset(v));
          }
          .width('100%');
          Row({ space: 4 }) {
            Button('加')
              .fontSize(14)
              .fontColor(this.dateIsAdd ? '#FFFFFF' : '#333333')
              .backgroundColor(this.dateIsAdd ? this.blue : '#E9E9E9')
              .borderRadius(6)
              .layoutWeight(1)
              .height(34)
              .onClick(() => { this.dateEngine.setAddDirection(true); this.dateIsAdd = true; this.syncDateState(); });
            Button('减')
              .fontSize(14)
              .fontColor(!this.dateIsAdd ? '#FFFFFF' : '#333333')
              .backgroundColor(!this.dateIsAdd ? this.blue : '#E9E9E9')
              .borderRadius(6)
              .layoutWeight(1)
              .height(34)
              .onClick(() => { this.dateEngine.setAddDirection(false); this.dateIsAdd = false; this.syncDateState(); });
          }
          .width('100%');
          Column({ space: 6 }) {
            Text('结果')
              .fontSize(14)
              .fontColor('#666666')
              .width('100%');
            Text(this.dateOffsetDisplay)
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
              .width('100%')
              .textAlign(TextAlign.Center);
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .borderRadius(8);
          if (this.showDatePicker === 3) {
            DatePicker({
              start: new Date(1, 0, 1),
              end: new Date(9999, 11, 31),
              selected: this.dateOffsetFrom
            })
              .width('100%')
              .onDateChange((value: Date) => {
                this.dateEngine.setOffsetFromDate(value);
                this.dateOffsetFrom = value;
                this.syncDateState();
              });
            Button('确定')
              .width('100%')
              .fontSize(16)
              .backgroundColor(this.blue)
              .onClick(() => { this.showDatePicker = 0; });
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 12 });
      }
    }
    .width('100%')
    .layoutWeight(1);
  }

  @Builder
  dateOffsetKey(label: string, value: number, setter: (v: number) => void) {
    Row({ space: 6 }) {
      Button('-')
        .fontSize(16)
        .backgroundColor('#E9E9E9')
        .fontColor('#1A1A1A')
        .width(40)
        .height(34)
        .onClick(() => { setter(Math.max(0, value - 1)); this.syncDateState(); });
      Text(label + ': ' + value)
        .fontSize(14)
        .fontColor('#1A1A1A')
        .layoutWeight(1)
        .textAlign(TextAlign.Center);
      Button('+')
        .fontSize(16)
        .backgroundColor('#E9E9E9')
        .fontColor('#1A1A1A')
        .width(40)
        .height(34)
        .onClick(() => { setter(Math.min(999, value + 1)); this.syncDateState(); });
    }
    .layoutWeight(1)
    .width('100%');
  }

  private formatDate(date: Date): string {
    const y = date.getFullYear();
    const m = date.getMonth() + 1;
    const d = date.getDate();
    return `${y}-${m.toString().padStart(2, '0')}-${d.toString().padStart(2, '0')}`;
  }

  private syncUnitState(): void {
    const snapshot = this.unitEngine.getSnapshot();
    this.unitCategory = snapshot.category;
    this.unitFrom = snapshot.fromUnit;
    this.unitTo = snapshot.toUnit;
    this.unitInput = snapshot.input;
    this.unitOutput = snapshot.output;
  }

  private syncDateState(): void {
    this.dateDiffDisplay = this.dateEngine.getDiffResult().display;
    this.dateOffsetDisplay = this.dateEngine.getOffsetResult().display;
  }

  private setUnitCategory(key: string): void {
    this.unitEngine.selectCategory(key);
    this.syncUnitState();
    this.showUnitCategoryPicker = false;
  }

  private setUnitFrom(key: string): void {
    this.unitEngine.selectFromUnit(key);
    this.syncUnitState();
    this.showUnitFromPicker = false;
  }

  private setUnitTo(key: string): void {
    this.unitEngine.selectToUnit(key);
    this.syncUnitState();
    this.showUnitToPicker = false;
  }

  private currentCategoryUnits(): UnitDefinition[] {
    const category = UNIT_CATEGORIES.find((c):boolean => c.key === this.unitCategory);
    return category ? category.units : [];
  }
}
