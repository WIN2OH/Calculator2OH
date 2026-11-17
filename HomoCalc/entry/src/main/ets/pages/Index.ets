import { CalculatorEngine } from '../model/CalculatorEngine';
import { ProgrammerEngine } from '../model/ProgrammerEngine';
import { UnitConverterEngine, UNIT_CATEGORIES, UnitCategory } from '../model/UnitConverterEngine';
import { DateCalcEngine } from '../model/DateCalcEngine';
import { groupDecimalDigits } from '../model/NumberDisplay';
import { SettingsView } from './SettingsView';
import { HistoryPanel } from './HistoryPanel';
import { StandardView } from './StandardView';
import { ScientificView } from './ScientificView';
import { ProgrammerView } from './ProgrammerView';
import { ConverterView } from './ConverterView';
import { DateCalcView } from './DateCalcView';
import { CurrencyConverterView } from './CurrencyConverterView';
import { GraphingView } from './GraphingView';
import { CurrencyConverterEngine } from '../model/CurrencyConverterEngine';
import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { deviceInfo } from '@kit.BasicServicesKit';

const THEME_PREFS_NAME = 'app_settings';
const KEY_THEME = 'app_theme';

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
  @State graphingMode: boolean = false;
  @State graphViewMode: string = 'graph';
  @State currencyMode: boolean = false;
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
  @State unitActiveSide: string = 'from';
  @State dateCalcType: string = 'diff';
  @State dateFrom: Date = new Date();
  @State dateTo: Date = new Date();
  @State dateOffsetFrom: Date = new Date();
  @State dateYearOffset: number = 0;
  @State dateMonthOffset: number = 0;
  @State dateDayOffset: number = 0;
  @State dateIsAdd: boolean = true;
  @State dateDiffDisplay: string = '';
  @State dateDiffTotalDays: number = 0;
  @State dateOffsetDisplay: string = '';
  @State showDatePicker: number = 0;
  @State showSideBar: boolean = false;
  @State settingsMode: boolean = false;
  @State appTheme: string = '系统';
  @State appLanguage: LanguageSetting = 'auto';
  @State fromCurrencyCode: string = 'CNY';
  @State toCurrencyCode: string = 'USD';
  @State currencyInput: string = '0';
  @State currencyOutput: string = '0';
  @State currencyUpdatedAt: string = '';
  @State isCurrencyOffline: boolean = true;
  @State isRateOld: boolean = false;
  @State showFromPicker: boolean = false;
  @State showToPicker: boolean = false;

  private standardEngine: CalculatorEngine = new CalculatorEngine();
  private scientificEngine: CalculatorEngine = new CalculatorEngine();

  /** 当前活跃的计算器引擎：标准与科学各自维护独立的历史与记忆 */
  private activeEngine(): CalculatorEngine {
    return this.scientificMode ? this.scientificEngine : this.standardEngine;
  }
  private programmerEngine: ProgrammerEngine = new ProgrammerEngine();
  private unitEngine: UnitConverterEngine = new UnitConverterEngine();
  private dateEngine: DateCalcEngine = new DateCalcEngine();
  private currencyEngine: CurrencyConverterEngine = new CurrencyConverterEngine();

  private applyColorMode(theme: string): void {
    const appCtx = this.getUIContext().getHostContext()?.getApplicationContext();
    if (!appCtx) return;
    try {
      if (theme === '深色') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else if (theme === '浅色') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      }
    } catch (err) {
      console.error(`Failed to set colorMode. Cause: ${JSON.stringify(err)}`);
    }
  }

  private async loadThemeSetting(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
      const theme = await prefs.get(KEY_THEME, '系统') as string;
      this.appTheme = theme;
      this.applyColorMode(theme);
    } catch (err) {
      console.error(`Failed to load theme setting: ${err}`);
    }
  }

  private async saveThemeSetting(theme: string): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
      await prefs.put(KEY_THEME, theme);
      await prefs.flush();
    } catch (err) {
      console.error(`Failed to save theme setting: ${err}`);
    }
  }

  aboutToAppear(): void {
    // 初始化语言管理器
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    LanguageManager.getInstance().init(context);

    // 加载保存的语言设置并应用
    LanguageManager.getInstance().loadLanguageSetting().then((setting: LanguageSetting) => {
      this.appLanguage = setting;
      LanguageManager.getInstance().applyLanguage(setting);
    });

    // 加载保存的主题设置并应用
    this.loadThemeSetting();
  }

  private handleLanguageChange(language: LanguageSetting): void {
    this.appLanguage = language;
    LanguageManager.getInstance().saveLanguageSetting(language);
    LanguageManager.getInstance().applyLanguage(language);
  }

  build() {
    SideBarContainer(SideBarContainerType.Overlay) {
      Column() {
        Row() {
          SymbolGlyph($r('sys.symbol.line_3_horizontal'))
            .fontSize(22)
            .fontColor([$r('app.color.secondary_text')])
            .padding({ left: 16, top: 16, bottom: 8 })
            .onClick(() => { this.showSideBar = false; })
            .accessibilityText($r('app.string.a11y_close_sidebar'));
          Blank();
        }
        .width('100%');
        Scroll() {
          Column() {
            Text($r('app.string.sidebar_calculator'))
              .fontSize(12)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .padding({ left: 20, top: 16, bottom: 8 });
            this.sideBarItem('标准', 'calculator');
            this.sideBarItem('科学', 'science');
            this.sideBarItem('绘图', 'graph');
            this.sideBarItem('程序员', 'programmer');
            this.sideBarItem('日期计算', 'date');
            Text($r('app.string.sidebar_converter'))
              .fontSize(12)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .padding({ left: 20, top: 14, bottom: 4 });
            this.currencyEntryItem();
            ForEach(UNIT_CATEGORIES, (cat: UnitCategory) => {
              this.unitCategoryItem(cat);
            }, (cat: UnitCategory) => cat.key)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start);
        }
        .edgeEffect(EdgeEffect.Spring)
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.TopStart)
        .scrollable(ScrollDirection.Vertical)
        .scrollBar(BarState.Auto);
        this.sideBarItem('设置', 'settings');
      }
      .width(280)
      .height('100%')
      .backgroundColor($r('app.color.sidebar_background'))
      .backdropBlur(100)
      .padding({ bottom: 16 });

      Stack() {
      Row() {
      Column() {
        Text($r('app.string.EntryAbility_label'))
          .visibility(deviceInfo.deviceType == '2in1' ? Visibility.Visible : Visibility.None)
          .width('100%')
          .textAlign(TextAlign.Start)
          .padding({left:8,top:8})
        Row() {
          Text('󰄿')
            .fontSize(24)
            .fontColor($r('app.color.secondary_text'))
            .width(36)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.showSideBar = !this.showSideBar; })
            .accessibilityText(this.showSideBar ? $r('app.string.a11y_close_sidebar') : $r('app.string.a11y_open_sidebar'));
          Text(this.settingsMode ? '设置' : (this.currencyMode ? '货币' : (this.converterMode ? this.unitCategory : this.currentModeLabel())))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.primary_text'))
            .margin({ left: 8 });
          Blank();
          // 绘图模式：窄屏下显示视图切换按钮（进入设置等非绘图页面时隐藏）
          if (this.graphingMode && !this.isDocked && !this.settingsMode) {
            Row({ space: 4 }) {
              Row() {
                SymbolGlyph($r('sys.symbol.twist_transformation'))
                  .fontSize(18)
                  .fontColor([this.graphViewMode === 'graph' ? Color.White : $r('app.color.secondary_text')]);
              }
              .width(36)
              .height(30)
              .borderRadius(6)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.graphViewMode === 'graph' ? $r('app.color.accent_color') : Color.Transparent)
              .onClick(() => { this.graphViewMode = 'graph'; })
              .accessibilityText('图形视图');

              Text('fx')
                .fontSize(16)
                .fontStyle(FontStyle.Italic)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.graphViewMode === 'expression' ? Color.White : $r('app.color.secondary_text'))
                .width(36)
                .height(30)
                .textAlign(TextAlign.Center)
                .borderRadius(6)
                .backgroundColor(this.graphViewMode === 'expression' ? $r('app.color.accent_color') : $r('app.color.function_background'))
                .onClick(() => { this.graphViewMode = 'expression'; })
                .accessibilityText('表达式视图');
            }
          }
          if (!this.settingsMode && !this.converterMode && !this.dateMode && !this.currencyMode && !this.graphingMode && !this.isDocked) {
            Text('󰏕')
              .fontSize(23)
              .fontColor(this.history.length > 0 ? $r('app.color.primary_text') : $r('app.color.muted_text'))
              .width(40)
              .textAlign(TextAlign.Center)
              .onClick(() => this.toggleHistoryPanel());
          }
        }
        .height(54)
        .width('100%')
        .padding({ left: 12, right: 8, top: 10 });

        if (this.settingsMode) {
          SettingsView({
            appTheme: this.appTheme,
            appLanguage: this.appLanguage,
            onThemeChange: (theme: string) => {
              this.appTheme = theme;
              this.applyColorMode(theme);
              this.saveThemeSetting(theme);
            },
            onLanguageChange: (language: LanguageSetting) => {
              this.handleLanguageChange(language);
            }
          })
          .layoutWeight(1)
        } else if (this.graphingMode) {
        GraphingView({ isDocked: this.isDocked, viewMode: this.graphViewMode, appTheme: this.appTheme, onToggleViewMode: (mode: string) => { this.graphViewMode = mode; } })
          .layoutWeight(1)
      } else if (this.currencyMode) {
        CurrencyConverterView({
          fromCurrencyCode: this.fromCurrencyCode,
          toCurrencyCode: this.toCurrencyCode,
          currencyInput: this.currencyInput,
          currencyOutput: this.currencyOutput,
          currencyUpdatedAt: this.currencyUpdatedAt,
          isCurrencyOffline: this.isCurrencyOffline,
          isRateOld: this.isRateOld,
          showFromPicker: this.showFromPicker,
          showToPicker: this.showToPicker,
          isDocked: this.isDocked,
          onCurrencyKey: (label: string, kind: string) => this.handleCurrencyKey(label, kind),
          onSetFromCurrency: (code: string) => this.setFromCurrency(code),
          onSetToCurrency: (code: string) => this.setToCurrency(code),
          onToggleFromPicker: () => {
            this.showToPicker = false;
            this.showFromPicker = !this.showFromPicker;
          },
          onToggleToPicker: () => {
            this.showFromPicker = false;
            this.showToPicker = !this.showToPicker;
          },
          onCloseFromPicker: () => { this.showFromPicker = false; },
          onCloseToPicker: () => { this.showToPicker = false; }
        })
      } else if (this.programmerMode) {
        ProgrammerView({
          progDisplay: this.progDisplay,
          progExpression: this.progExpression,
          progRadix: this.progRadix,
          progBitWidth: this.progBitWidth,
          progHexEnabled: this.progHexEnabled,
          progBits: this.progBits,
                    onKey: (label: string, kind: string) => this.handleProgrammerKey(label, kind),
          onSetRadix: (radix: number) => this.setProgRadix(radix),
          onSetBitWidth: (width: number) => this.setProgBitWidth(width),
          onToggleBit: (bitPos: number) => this.toggleProgBit(bitPos)
        })
      } else if (this.converterMode) {
        ConverterView({
          unitCategory: this.unitCategory,
          unitFrom: this.unitFrom,
          unitTo: this.unitTo,
          unitInput: this.unitInput,
          unitOutput: this.unitOutput,
          showUnitFromPicker: this.showUnitFromPicker,
          showUnitToPicker: this.showUnitToPicker,
          activeSide: this.unitActiveSide,
          isDocked: this.isDocked,
          onUnitKey: (label: string, kind: string) => this.handleUnitKey(label, kind),
          onSetUnitFrom: (key: string) => this.setUnitFrom(key),
          onSetUnitTo: (key: string) => this.setUnitTo(key),
          onToggleFromPicker: () => {
            this.showUnitToPicker = false;
            this.showUnitFromPicker = !this.showUnitFromPicker;
          },
          onToggleToPicker: () => {
            this.showUnitFromPicker = false;
            this.showUnitToPicker = !this.showUnitToPicker;
          },
          onCloseFromPicker: () => { this.showUnitFromPicker = false; },
          onCloseToPicker: () => { this.showUnitToPicker = false; },
          onToggleActiveSide: (side: string) => {
            this.unitActiveSide = side;
            this.unitEngine.setActiveSide(side);
          }
        })
      } else if (this.dateMode) {
        DateCalcView({
          dateCalcType: this.dateCalcType,
          dateFrom: this.dateFrom,
          dateTo: this.dateTo,
          dateOffsetFrom: this.dateOffsetFrom,
          dateYearOffset: this.dateYearOffset,
          dateMonthOffset: this.dateMonthOffset,
          dateDayOffset: this.dateDayOffset,
          dateIsAdd: this.dateIsAdd,
          dateDiffDisplay: this.dateDiffDisplay,
          dateDiffTotalDays: this.dateDiffTotalDays,
          dateOffsetDisplay: this.dateOffsetDisplay,
          showDatePicker: this.showDatePicker,
                    onToggleCalcType: () => {
            this.dateCalcType = this.dateCalcType === 'diff' ? 'offset' : 'diff';
            this.syncDateState();
          },
          onShowDatePicker: (which: number) => { this.showDatePicker = which; },
          onHideDatePicker: () => { this.showDatePicker = 0; },
          onSetFrom: (d: Date) => {
            this.dateEngine.setFromDate(d);
            this.dateFrom = d;
            this.syncDateState();
          },
          onSetTo: (d: Date) => {
            this.dateEngine.setToDate(d);
            this.dateTo = d;
            this.syncDateState();
          },
          onSetOffsetFrom: (d: Date) => {
            this.dateEngine.setOffsetFromDate(d);
            this.dateOffsetFrom = d;
            this.syncDateState();
          },
          onSetYearOffset: (v: number) => { this.dateEngine.setYearOffset(v); this.syncDateState(); },
          onSetMonthOffset: (v: number) => { this.dateEngine.setMonthOffset(v); this.syncDateState(); },
          onSetDayOffset: (v: number) => { this.dateEngine.setDayOffset(v); this.syncDateState(); },
          onSetAdd: (isAdd: boolean) => {
            this.dateEngine.setAddDirection(isAdd);
            this.dateIsAdd = isAdd;
            this.syncDateState();
          }
        }).layoutWeight(1)
      } else if (this.scientificMode) {
        ScientificView({
          display: this.display,
          expression: this.expression,
          hasMemory: this.hasMemory,
          isDocked: this.isDocked,
          isUltraWide: this.isUltraWide,
          angleMode: this.angleMode,
          scientificShift: this.scientificShift,
          trigShift: this.trigShift,
          trigHyp: this.trigHyp,
          showTrigFlyout: this.showTrigFlyout,
          showFuncFlyout: this.showFuncFlyout,
                    history: this.history,
          memoryStack: this.memoryStack,
          isHistorySheetOpen: this.isHistorySheetOpen,
          sidePaneTab: this.sidePaneTab,
          onKeyClick: (label: string) => this.handleKey(label),
          onScientificKey: (label: string, kind: string) => this.handleScientificRowKey(label, kind),
          onToggleAngleMode: () => this.toggleAngleMode(),
          onToggleScientificNotation: () => this.toggleScientificNotation(),
          onToggleScientificShift: () => { this.scientificShift = !this.scientificShift; },
          onToggleTrigShift: () => { this.trigShift = !this.trigShift; },
          onToggleTrigHyp: () => { this.trigHyp = !this.trigHyp; },
          onToggleTrigFlyout: () => this.toggleTrigFlyout(),
          onToggleFuncFlyout: () => this.toggleFuncFlyout(),
          onFuncFlyoutKey: (label: string) => this.handleFuncFlyoutKey(label),
          onMemoryClear: () => this.clearMemory(),
          onMemoryRecall: () => this.recallMemory(),
          onMemoryAdd: () => this.memoryAdd(),
          onMemorySubtract: () => this.memorySubtract(),
          onMemoryStore: () => this.memoryStore(),
          onOpenMemoryPanel: () => this.openMemoryPanel(),
          onRestoreHistory: (index: number) => this.restoreHistoryItem(index),
          onClearHistory: () => this.clearHistory(),
          onClearMemory: () => this.clearMemory()
        })
      } else {
        StandardView({
          display: this.display,
          expression: this.expression,
          hasMemory: this.hasMemory,
          isDocked: this.isDocked,
          isUltraWide: this.isUltraWide,
                    isHistorySheetOpen: this.isHistorySheetOpen,
          sidePaneTab: this.sidePaneTab,
          history: this.history,
          memoryStack: this.memoryStack,
          onKeyClick: (label: string) => this.handleKey(label),
          onMemoryClear: () => this.clearMemory(),
          onMemoryRecall: () => this.recallMemory(),
          onMemoryAdd: () => this.memoryAdd(),
          onMemorySubtract: () => this.memorySubtract(),
          onMemoryStore: () => this.memoryStore(),
          onOpenMemoryPanel: () => this.openMemoryPanel(),
          onRestoreHistory: (index: number) => this.restoreHistoryItem(index),
          onClearHistory: () => this.clearHistory(),
          onClearMemory: () => this.clearMemory()
        })
      }
    }
      .backgroundColor(Color.Transparent)
      .width(this.isDocked && !this.converterMode && !this.dateMode && !this.settingsMode && !this.currencyMode && !this.graphingMode ? (this.isUltraWide ? '68%' : '60%') : '100%')
      .height('100%')
      .padding({ top: 0 });
      if (this.isDocked && !this.converterMode && !this.dateMode && !this.settingsMode && !this.currencyMode && !this.graphingMode) {
        HistoryPanel({
          sidePaneTab: this.sidePaneTab,
          history: this.history,
          memoryStack: this.memoryStack,
          isUltraWide: this.isUltraWide,
          onRestoreHistory: (index: number) => this.restoreHistoryItem(index),
          onClearHistory: () => this.clearHistory(),
          onClearMemory: () => this.clearMemory(),
          onTabChange: (tab: string) => {
            this.sidePaneTab = tab;
          }
        })
      }
    }
    .backgroundColor(Color.Transparent)
    .width('100%')
    .height('100%')
    .alignItems(VerticalAlign.Top);
        if (this.showSideBar) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#20000000')
            .transition(TransitionEffect.OPACITY.animation({ duration: 220, curve: Curve.EaseInOut }))
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
            .onClick(() => { this.showSideBar = false; });
        }
      }
      .backgroundColor("#00FFFFFF")
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM]);
    }
    .showSideBarWithGesture(false)
    .backgroundColor($r('app.color.page_background'))
    .showSideBar(this.showSideBar)
    .showControlButton(false)
    .sideBarWidth(280)
    .width('100%')
    .height('100%')
    .backdropBlur(100)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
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
    this.activeEngine().press(label);
    this.syncEngineState();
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

  private handleScientificRowKey(label: string, kind: string): void {
    if (label === '2nd') return;
    if (label === '(') {
      this.activeEngine().pressParenthesis(true);
      this.syncEngineState();
      return;
    }
    if (label === ')') {
      this.activeEngine().pressParenthesis(false);
      this.syncEngineState();
      return;
    }
    if (kind === 'scientific') {
      this.activeEngine().pressScientific(label);
      this.syncEngineState();
      return;
    }
    this.handleKey(label);
  }

  private toggleAngleMode(): void {
    const nextMode: string = this.angleMode === 'DEG' ? 'RAD' : 'DEG';
    this.activeEngine().setAngleMode(nextMode);
    this.angleMode = nextMode;
  }

  private toggleScientificNotation(): void {
    this.activeEngine().toggleScientificNotation();
    this.syncEngineState();
  }

  private syncEngineState(): void {
    const snapshot = this.activeEngine().getSnapshot();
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
    this.activeEngine().memoryClear();
    this.syncEngineState();
  }

  private memoryStore(): void {
    this.activeEngine().memoryStore();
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
    this.activeEngine().memoryAdd();
    this.syncEngineState();
  }
  private memorySubtract(): void {
    this.activeEngine().memorySubtract();
    this.syncEngineState();
  }
  private recallMemory(): void {
    this.activeEngine().memoryRecall();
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
    this.activeEngine().clearHistory();
    this.syncEngineState();
  }

  private restoreHistoryItem(index: number): void {
    this.activeEngine().restoreHistoryItem(index);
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
        .backgroundColor(this.currentSideBarLabel() === label ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      this.sideBarSymbol(icon, $r('app.color.primary_text'));
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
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
    })
    .accessibilityText(label + '模式');
  }

  @Builder
  sideBarSymbol(icon: string, color: ResourceColor) {
    if (icon === 'calculator') {
      SymbolGlyph($r('sys.symbol.calculator'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else if (icon === 'science') {
      SymbolGlyph($r('sys.symbol.code_lab'))
        .fontSize(20)
        .fontColor([color])
        .width(24);
    } else if (icon === 'graph') {
      SymbolGlyph($r('sys.symbol.twist_transformation'))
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
  unitCategorySymbol(key: string, color: ResourceColor) {
    if (key === 'currency') {
      SymbolGlyph($r('sys.symbol.yuansign_arrow_2_circlepath')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'volume') {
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
      SymbolGlyph($r('sys.symbol.grid')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'speed') {
      SymbolGlyph($r('sys.symbol.figure_run_1')).fontSize(20).fontColor([color]).width(24);
    } else if (key === 'pressure') {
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
  currencyEntryItem() {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.currencyMode && !this.settingsMode ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      this.unitCategorySymbol('currency', $r('app.color.primary_text'));
      Text('货币')
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.currencyMode && !this.settingsMode ? '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => {
      this.settingsMode = false;
      this.selectMode('货币');
      this.showSideBar = false;
    });
  }

  @Builder
  unitCategoryItem(cat: UnitCategory) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.converterMode && !this.settingsMode && this.unitCategory === cat.label ?
          $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      this.unitCategorySymbol(cat.key, $r('app.color.primary_text'));
      Text(cat.label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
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

  private currentModeLabel(): string {
    if (this.currencyMode) return '货币';
    if (this.programmerMode) return '程序员';
    if (this.scientificMode) return '科学';
    if (this.converterMode) return '转换器';
    if (this.dateMode) return '日期计算';
    if (this.graphingMode) return '绘图';
    return '标准';
  }

  private selectMode(mode: string): void {
    this.programmerMode = mode === '程序员';
    this.scientificMode = mode === '科学';
    this.converterMode = mode === '转换器';
    this.dateMode = mode === '日期计算';
    this.currencyMode = mode === '货币';
    this.graphingMode = mode === '绘图';
    if (this.converterMode) {
      this.syncUnitState();
    }
    if (this.dateMode) {
      this.syncDateState();
    }
    if (this.currencyMode) {
      this.syncCurrencyState();
    }
    // 标准/科学切换时同步显示状态，使历史与记忆反映对应引擎
    if (mode === '标准' || mode === '科学') {
      this.syncEngineState();
    }
    // 切换模式时收起所有临时浮层，避免切回科学模式时旧浮层状态残留导致重新弹出
    this.showTrigFlyout = false;
    this.showFuncFlyout = false;
    this.showFromPicker = false;
    this.showToPicker = false;
    this.showUnitFromPicker = false;
    this.showUnitToPicker = false;
    this.showModeMenu = false;
    this.showHistoryPanel = false;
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

  private handleUnitKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.unitEngine.backspace();
    } else if (label === 'C' || label === 'CE') {
      this.unitEngine.clearInput();
    } else if (label === '±' && (this.unitCategory === '温度' || this.unitCategory === '功率' || this.unitCategory === '角度')) {
      this.unitEngine.negate();
    } else if (kind === 'number') {
      this.unitEngine.pressDigit(label);
    }
    this.syncUnitState();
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
    this.dateDiffTotalDays = this.dateEngine.getDiffResult().totalDays;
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

  private handleCurrencyKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.currencyEngine.backspace();
    } else if (label === 'C' || label === 'CE') {
      this.currencyEngine.clearInput();
    } else if (label === '±') {
      this.currencyEngine.negate();
    } else if (kind === 'number') {
      this.currencyEngine.pressDigit(label);
    }
    this.syncCurrencyState();
  }

  private syncCurrencyState(): void {
    const snapshot = this.currencyEngine.getSnapshot();
    this.fromCurrencyCode = snapshot.fromCurrency.code;
    this.toCurrencyCode = snapshot.toCurrency.code;
    this.currencyInput = snapshot.input;
    this.currencyOutput = snapshot.output;
    this.currencyUpdatedAt = this.currencyEngine.getFormattedTimestamp();
    this.isCurrencyOffline = snapshot.isOffline;
    this.isRateOld = this.currencyEngine.isRateOlderThanWeek();
  }

  private setFromCurrency(code: string): void {
    this.currencyEngine.selectFromCurrency(code);
    this.syncCurrencyState();
    this.showFromPicker = false;
  }

  private setToCurrency(code: string): void {
    this.currencyEngine.selectToCurrency(code);
    this.syncCurrencyState();
    this.showToPicker = false;
  }
}

