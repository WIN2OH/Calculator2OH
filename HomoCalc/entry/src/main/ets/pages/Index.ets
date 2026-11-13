import { CalculatorEngine } from '../model/CalculatorEngine';
import { ProgrammerEngine } from '../model/ProgrammerEngine';
import { UnitConverterEngine, UNIT_CATEGORIES, UnitDefinition, UnitCategory } from '../model/UnitConverterEngine';
import { DateCalcEngine } from '../model/DateCalcEngine';
import { groupDecimalDigits } from '../model/NumberDisplay';

@Entry
@Component
struct Index {
  @State display: string = '0';
  @State expression: string = '';
  @State history: string[] = [];
  @State memory: number = 0;
  @State memoryStack: number[] = [];
  @State hasMemory: boolean = false;
  @State pendingOperator: string = '';
  @State storedValue: number = 0;
  @State waitingForOperand: boolean = true;
  @State showHistoryPanel: boolean = false;
  @State isHistorySheetOpen: boolean = false;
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
  @State pageBackground: string = '#F7F7F7';
  @State keyBackground: string = '#FFFFFF';
  @State functionBackground: string = '#E9E9E9';
  @State sidebarBackground: string = '#F7F7F7';
  @State cardBackground: string = '#FFFFFF';
  @State dividerColor: string = '#E5E5E5';
  @State primaryText: string = '#1A1A1A';
  @State secondaryText: string = '#333333';
  @State mutedText: string = '#999999';
  @State historyPaneBackground: string = '#F1F1F8';

  private engine: CalculatorEngine = new CalculatorEngine();
  private programmerEngine: ProgrammerEngine = new ProgrammerEngine();
  private unitEngine: UnitConverterEngine = new UnitConverterEngine();
  private dateEngine: DateCalcEngine = new DateCalcEngine();

  private readonly blue: string = '#0067C0';

  private applyTheme(theme: string): void {
    if (theme === '深色') {
      this.pageBackground = '#1C1C1E';
      this.keyBackground = '#2C2C2E';
      this.functionBackground = '#3A3A3C';
      this.sidebarBackground = '#252528';
      this.cardBackground = '#2C2C2E';
      this.dividerColor = '#48484A';
      this.primaryText = '#FFFFFF';
      this.secondaryText = '#D1D1D6';
      this.mutedText = '#8E8E93';
      this.historyPaneBackground = '#1C1C1E';
    } else {
      this.pageBackground = '#F7F7F7';
      this.keyBackground = '#FFFFFF';
      this.functionBackground = '#E9E9E9';
      this.sidebarBackground = '#F7F7F7';
      this.cardBackground = '#FFFFFF';
      this.dividerColor = '#E5E5E5';
      this.primaryText = '#1A1A1A';
      this.secondaryText = '#333333';
      this.mutedText = '#999999';
      this.historyPaneBackground = '#F1F1F8';
    }
  }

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
            .fontColor(this.primaryText)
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
          .fontColor(this.secondaryText);
        Text('三角学')
          .fontSize(15)
          .fontColor(this.secondaryText);
        Text('∨')
          .fontSize(12)
          .fontColor(this.mutedText);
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
          .fontColor(this.secondaryText);
        Text('函数')
          .fontSize(15)
          .fontColor(this.secondaryText);
        Text('∨')
          .fontSize(12)
          .fontColor(this.mutedText);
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
          .fontColor(this.primaryText)
          .backgroundColor(this.trigShift ? '#CFE8FF' : '#FFFFFF')
          .borderRadius(5)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => {
            this.trigShift = !this.trigShift;
          });
        Button('hyp')
          .fontSize(14)
          .fontColor(this.primaryText)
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
            .fontColor(this.primaryText)
            .backgroundColor(this.cardBackground)
            .borderRadius(5)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => this.handleScientificRowKey(this.trigFunctionLabel(col), 'scientific'));
          Button(this.trigFunctionLabel(col + 3))
            .fontSize(14)
            .fontColor(this.primaryText)
            .backgroundColor(this.cardBackground)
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
            .fontColor(this.primaryText)
            .backgroundColor(this.cardBackground)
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
            .fontColor(this.primaryText)
            .backgroundColor(this.cardBackground)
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
            .fontColor(this.primaryText)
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
            .fontColor(this.primaryText)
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
    SideBarContainer(SideBarContainerType.Overlay) {
      Column() {
        Scroll() {
          Column() {
            Text('计算器')
              .fontSize(12)
              .fontColor(this.mutedText)
              .width('100%')
              .padding({ left: 20, top: 16, bottom: 8 });
            this.sideBarItem('标准', 'calculator');
            this.sideBarItem('科学', 'science');
            this.sideBarItem('程序员', 'programmer');
            this.sideBarItem('日期计算', 'date');
            Text('转换器')
              .fontSize(12)
              .fontColor(this.mutedText)
              .width('100%')
              .padding({ left: 20, top: 14, bottom: 4 });
            ForEach(UNIT_CATEGORIES, (cat: UnitCategory) => {
              this.unitCategoryItem(cat);
            }, (cat: UnitCategory) => cat.key)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start);
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollable(ScrollDirection.Vertical)
        .scrollBar(BarState.Auto);
        this.sideBarItem('设置', 'settings');
      }
      .width(280)
      .height('100%')
      .backgroundColor(this.sidebarBackground)
      .padding({ bottom: 16 });

      Stack() {
      Row() {
      Column() {
        Row() {
          Text('☰')
            .fontSize(24)
            .fontColor(this.secondaryText)
            .width(36)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.showSideBar = !this.showSideBar; });
          Text(this.settingsMode ? '设置' : (this.converterMode ? this.unitCategory : this.currentModeLabel()))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.primaryText)
            .margin({ left: 8 });
          Blank();
          if (!this.settingsMode && !this.converterMode && !this.dateMode && !this.isDocked) {
            Text('󰏕')
              .fontSize(23)
              .fontColor(this.history.length > 0 ? this.primaryText : this.mutedText)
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

      if (this.scientificMode) {
        Row({ space: 14 }) {
          Text(this.angleMode)
            .fontSize(13)
            .fontColor(this.mutedText)
            .padding({ left: 14, right: 8 })
            .onClick(() => this.toggleAngleMode());
          Text('F-E')
            .fontSize(13)
            .fontColor(this.mutedText)
            .padding({ left: 8, right: 8 })
            .onClick(() => this.toggleScientificNotation());
          Blank();
        }
        .height(24)
        .width('100%');
      }

      Row({ space: 4 }) {
        Text('MC').fontSize(14).fontColor(this.hasMemory ? this.primaryText : this.mutedText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.clearMemory());
        Text('MR').fontSize(14).fontColor(this.hasMemory ? this.primaryText : this.mutedText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.recallMemory());
        Text('M+').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memoryAdd());
        Text('M−').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memorySubtract());
        Text('MS').fontSize(14).fontColor(this.primaryText).layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memoryStore());
        if (!this.isDocked) {
          Text('M▾')
            .fontSize(14)
            .fontColor(this.hasMemory ? this.primaryText : this.mutedText)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .onClick(() => { if (this.hasMemory) this.openMemoryPanel(); });
        }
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
        .width('100%')
        .bindSheet($$this.isHistorySheetOpen, this.historySheetContent(), {
          height: 420, dragBar: true, preferType: SheetType.BOTTOM, backgroundColor: this.cardBackground
        });
      }
      }
    }
    .backgroundColor(this.pageBackground)
    .width(this.isDocked && !this.converterMode && !this.dateMode && !this.settingsMode ? (this.isUltraWide ? '68%' : '60%') : '100%')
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
                .fontColor(this.mutedText)
                .width('100%')
                .padding({ left: 20, top: 24 });
            } else {
              List() {
                ForEach(this.history, (item: string, index: number) => {
                  ListItem() {
                    Text(item)
                      .fontSize(17)
                      .fontColor(this.secondaryText)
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
          } else if (this.memoryStack.length > 0) {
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
            Text('尚无记忆。')
              .fontSize(16)
              .fontColor(this.mutedText)
              .width('100%')
              .padding({ left: 20, top: 24 });
          }
        }
        .height('100%')
        .width(this.isUltraWide ? '32%' : '40%')
        .backgroundColor(this.historyPaneBackground);
      }
    }
    .backgroundColor(this.pageBackground)
    .width('100%')
    .height('100%')
    .alignItems(VerticalAlign.Top);
        if (this.showSideBar) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#33000000')
            .transition(TransitionEffect.OPACITY.animation({ duration: 220, curve: Curve.EaseInOut }))
            .onClick(() => { this.showSideBar = false; });
        }
      }
      .width('100%')
      .height('100%');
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

  @Builder
  historySheetContent() {
    Column() {
      Row({ space: 24 }) {
        Text('历史记录')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.sidePaneTab === '历史记录' ? this.primaryText : this.mutedText)
          .onClick(() => this.sidePaneTab = '历史记录');
        Text('记忆')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.sidePaneTab === '记忆' ? this.primaryText : this.mutedText)
          .onClick(() => this.sidePaneTab = '记忆');
        Blank();
        SymbolGlyph($r('sys.symbol.trash'))
          .fontSize(20)
          .fontColor([(this.sidePaneTab === '历史记录' ? this.history.length > 0 : this.memoryStack.length > 0) ? this.blue : this.mutedText])
          .onClick(() => this.sidePaneTab === '历史记录' ? this.clearHistory() : this.clearMemory());
      }
      .height(48)
      .width('100%')
      .padding({ left: 16, right: 16 });
      if (this.sidePaneTab === '历史记录' && this.history.length === 0) {
        Text('尚无历史记录。')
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
                .onClick(() => this.restoreHistoryItem(index))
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
        Text('尚无记忆')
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



  private displayFontSize(text: string): number {
    const len = text.length;
    if (len <= 9) return 42;
    if (len <= 12) return 36;
    if (len <= 15) return 30;
    return 24;
  }

  private syncEngineState(): void {
    const snapshot = this.engine.getSnapshot();
    this.display = snapshot.display;
    this.expression = snapshot.expression;
    this.history = snapshot.history;
    this.memory = snapshot.memory;
    this.memoryStack = snapshot.memoryStack;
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
    if (this.isDocked) {
      this.showHistoryPanel = true;
    } else {
      this.isHistorySheetOpen = true;
    }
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
    if (this.isDocked) {
      this.showHistoryPanel = !this.showHistoryPanel;
    } else {
      this.sidePaneTab = '历史记录';
      this.isHistorySheetOpen = true;
    }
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
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.currentSideBarLabel() === label ? this.blue : Color.Transparent)
        .margin({ left: 2, right: 9 });
      this.sideBarSymbol(icon, '#1A1A1A');
      Text(label)
        .fontSize(15)
        .fontColor(this.primaryText)
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.currentSideBarLabel() === label ? '#0C000000' : Color.Transparent)
    .borderRadius(6)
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

  @Builder
  sideBarSymbol(icon: string, color: string) {
    if (icon === 'calculator') {
      SymbolGlyph($r('sys.symbol.calculator'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else if (icon === 'science') {
      SymbolGlyph($r('sys.symbol.science_technology'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else if (icon === 'programmer') {
      SymbolGlyph($r('sys.symbol.code_square'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else if (icon === 'date') {
      SymbolGlyph($r('sys.symbol.calendar'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else {
      SymbolGlyph($r('sys.symbol.gearshape'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    }
  }

  @Builder
  unitCategorySymbol(key: string, color: string) {
    if (key === 'volume') {
      SymbolGlyph($r('sys.symbol.search_things')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'length') {
      SymbolGlyph($r('sys.symbol.ruler')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'weight') {
      SymbolGlyph($r('sys.symbol.weight_unit')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'temperature') {
      SymbolGlyph($r('sys.symbol.thermometer')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'energy') {
      SymbolGlyph($r('sys.symbol.flame')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'area') {
      SymbolGlyph($r('sys.symbol.square_grid_2x2')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'speed' || key === 'pressure') {
      SymbolGlyph($r('sys.symbol.gauge_with_dots_needle_33percent')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'time') {
      SymbolGlyph($r('sys.symbol.clock')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'power') {
      SymbolGlyph($r('sys.symbol.bolt')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'data') {
      SymbolGlyph($r('sys.symbol.externaldrive')).fontSize(20).fontColor([color]).width(24);
    } else {
      SymbolGlyph($r('sys.symbol.triangleshape')).fontSize(20).fontColor([color]).width(24);
    }
  }

  @Builder
  unitCategoryItem(cat: UnitCategory) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.converterMode && !this.settingsMode && this.unitCategory === cat.label ?
          this.blue : Color.Transparent)
        .margin({ left: 2, right: 9 });
      this.unitCategorySymbol(cat.key, '#1A1A1A');
      Text(cat.label)
        .fontSize(15)
        .fontColor(this.primaryText)
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.converterMode && !this.settingsMode && this.unitCategory === cat.label ?
      '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => {
      this.settingsMode = false;
      this.selectMode('转换器');
      if (this.unitEngine.category.key !== cat.key) {
        this.setUnitCategory(cat.key);
      }
      this.showUnitFromPicker = false;
      this.showUnitToPicker = false;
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
        .fontColor(this.primaryText)
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 16 });

      Scroll() {
        Column() {
          Text('外观')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 8 });

          Column() {
            Row() {
              Text('应用程序主题')
                .fontSize(16)
                .fontColor(this.primaryText);
              Blank();
              Text(this.appTheme)
                .fontSize(14)
                .fontColor(this.mutedText);
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });

            Divider().color(this.dividerColor).strokeWidth(1);

            Column({ space: 4 }) {
              this.themeRadioButton('浅色', '浅色');
              this.themeRadioButton('深色', '深色');
              this.themeRadioButton('系统', '系统');
            }
            .width('100%')
            .padding({ left: 16, top: 8, bottom: 8 });
          }
          .backgroundColor(this.cardBackground)
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('关于')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Column() {
            Row() {
              Text('计算器')
                .fontSize(16)
                .fontColor(this.primaryText);
              Blank();
              Text('版本 11.2607.0.0')
                .fontSize(14)
                .fontColor(this.mutedText);
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });
          }
          .backgroundColor(this.cardBackground)
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('发送反馈')
            .fontSize(15)
            .fontColor(this.blue)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Text('若要了解如何参与 Windows 计算器，请在 GitHub 上查看该项目。')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 12, bottom: 16 });
        }
        .width('100%');
      }
      .align(Alignment.Top)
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
            this.applyTheme(value);
          }
        });
      Text(label)
        .fontSize(15)
        .fontColor(this.primaryText);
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
          .fontColor(this.mutedText)
          .textAlign(TextAlign.End)
          .width('100%')
          .height(20);
        Text(this.progRadix === 10 ? groupDecimalDigits(this.progDisplay) : this.progDisplay)
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.primaryText)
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
            .fontColor(this.primaryText)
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
      Row({ space: 8 }) {
        this.converterDisplay();
        this.converterKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, bottom: 8 });
    } else {
      Column({ space: 8 }) {
        this.converterDisplay();
        this.converterKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 8 });
    }
  }

  @Builder
  converterDisplay() {
    Column() {
      this.converterValue(true);
      this.converterValue(false);
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%')
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  converterValue(isFrom: boolean) {
    Column({ space: 4 }) {
      Text(groupDecimalDigits(isFrom ? this.unitInput : this.unitOutput))
        .fontSize(40)
        .fontWeight(isFrom ? FontWeight.Bold : FontWeight.Regular)
        .fontColor(this.primaryText)
        .textAlign(TextAlign.Start)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%');
      Text((isFrom ? this.unitFrom : this.unitTo) + ' ▾')
        .fontSize(18)
        .fontColor(this.secondaryText)
        .onClick(() => {
          if (isFrom) {
            this.showUnitToPicker = false;
            this.showUnitFromPicker = !this.showUnitFromPicker;
          } else {
            this.showUnitFromPicker = false;
            this.showUnitToPicker = !this.showUnitToPicker;
          }
        })
        .bindPopup(isFrom ? this.showUnitFromPicker : this.showUnitToPicker, {
          builder: () => { this.converterUnitPicker(isFrom); },
          placement: Placement.Bottom,
          autoCancel: true,
          popupColor: '#FFFFFF',
          onStateChange: (event) => {
            if (!event.isVisible) {
              if (isFrom) {
                this.showUnitFromPicker = false;
              } else {
                this.showUnitToPicker = false;
              }
            }
          }
        });
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 8, right: 8 });
  }

  @Builder
  converterUnitPicker(isFrom: boolean) {
    Scroll() {
      Column() {
        ForEach(this.unitEngine.category.units, (unit: UnitDefinition) => {
          Text(unit.label)
            .fontSize(16)
            .fontColor(this.primaryText)
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .onClick(() => {
              if (isFrom) {
                this.setUnitFrom(unit.key);
              } else {
                this.setUnitTo(unit.key);
              }
            });
        }, (unit: UnitDefinition) => unit.key)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start);
    }
    .width(200)
    .constraintSize({ maxHeight: 320 })
    .scrollable(ScrollDirection.Vertical)
    .scrollBar(BarState.Auto);
  }

  private converterSupportsNegative(): boolean {
    return this.unitCategory === '温度' || this.unitCategory === '功率' || this.unitCategory === '角度';
  }

  @Builder
  converterKeypad() {
    Column({ space: 4 }) {
      Row({ space: 4 }) {
        Blank().layoutWeight(1);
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
        if (this.converterSupportsNegative()) {
          this.unitKey('±', 'operator');
        } else {
          Blank().layoutWeight(1);
        }
        this.unitKey('0', 'number');
        this.unitKey('.', 'number');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%');
  }

  @Builder
  unitKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(20)
      .fontColor(this.primaryText)
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'number' ? '#FFFFFF' : this.functionBackground)
      .borderRadius(5)
      .height('100%')
      .onClick(() => this.handleUnitKey(label, kind));
  }

  private handleUnitKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.unitEngine.backspace();
    } else if (label === 'C' || label === 'CE') {
      this.unitEngine.clearInput();
    } else if (label === '±' && this.converterSupportsNegative()) {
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
          .fontColor(this.mutedText);
        Text(this.dateCalcType === 'diff' ? '日期差值' : '日期加减')
          .fontSize(15)
          .fontColor(this.blue)
          .fontWeight(FontWeight.Medium)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor(this.cardBackground)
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
              .fontColor(this.secondaryText);
            Text(this.formatDate(this.dateFrom))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(this.cardBackground)
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 1; });
          }
          .width('100%');
          Row({ space: 8 }) {
            Text('到')
              .fontSize(16)
              .fontColor(this.secondaryText);
            Text(this.formatDate(this.dateTo))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(this.cardBackground)
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 2; });
          }
          .width('100%');
          Column({ space: 6 }) {
            Text('相差')
              .fontSize(14)
              .fontColor(this.mutedText)
              .width('100%');
            Text(this.dateDiffDisplay)
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.primaryText)
              .width('100%')
              .textAlign(TextAlign.Center);
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor(this.cardBackground)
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
              .fontColor(this.secondaryText);
            Text(this.formatDate(this.dateOffsetFrom))
              .fontSize(16)
              .fontColor(this.blue)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(this.cardBackground)
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showDatePicker = 3; });
          }
          .width('100%');
          Row({ space: 8 }) {
            Text(this.dateIsAdd ? '加' : '减')
              .fontSize(16)
              .fontColor(this.secondaryText);
            Text(this.dateYearOffset.toString() + ' 年')
              .fontSize(15)
              .fontColor(this.mutedText)
              .layoutWeight(1);
            Text(this.dateMonthOffset.toString() + ' 月')
              .fontSize(15)
              .fontColor(this.mutedText)
              .layoutWeight(1);
            Text(this.dateDayOffset.toString() + ' 天')
              .fontSize(15)
              .fontColor(this.mutedText)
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
              .fontColor(this.mutedText)
              .width('100%');
            Text(this.dateOffsetDisplay)
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.primaryText)
              .width('100%')
              .textAlign(TextAlign.Center);
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor(this.cardBackground)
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
        .fontColor(this.primaryText)
        .width(40)
        .height(34)
        .onClick(() => { setter(Math.max(0, value - 1)); this.syncDateState(); });
      Text(label + ': ' + value)
        .fontSize(14)
        .fontColor(this.primaryText)
        .layoutWeight(1)
        .textAlign(TextAlign.Center);
      Button('+')
        .fontSize(16)
        .backgroundColor('#E9E9E9')
        .fontColor(this.primaryText)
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
