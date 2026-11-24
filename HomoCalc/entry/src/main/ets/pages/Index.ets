import { TIPS_NO_ARROW } from '../utils/Tips';
import { HistoryMemoryCapable } from '../model/HistoryMemoryCapable';
import { UNIT_CATEGORIES, UnitCategory, UnitSuggestion } from '../model/UnitConverterEngine';
import { UNIT_CATEGORY_RES } from './UnitResources';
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
import { findCurrencyByCode } from '../model/CurrencyData';
import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';
import { resStr } from '../utils/ResourceText';
import { markTouchInput } from '../utils/InputMode';
import { DEFAULT_RATE_SOURCE_URL, fetchRatesFrom } from '../utils/CurrencyRateService';
import { resolveShortcut, isDigitAction, CALC_KEY_ACTIONS } from '../utils/KeyboardShortcuts';
import { CalculatorModeController } from '../model/modes/CalculatorModeController';
import { ProgrammerModeController } from '../model/modes/ProgrammerModeController';
import { UnitModeController } from '../model/modes/UnitModeController';
import { DateModeController } from '../model/modes/DateModeController';
import { CurrencyModeController } from '../model/modes/CurrencyModeController';
import {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_DATE,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_SETTINGS,
  MODE_DESCRIPTORS,
  CURRENCY_DESCRIPTOR,
  SETTINGS_DESCRIPTOR,
  ModeDescriptor,
  isRestorableMode,
  supportsHistoryPane,
  modeTitle
} from './shell/ModeCatalog';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import {
  AppPreferences,
  AppSettingsData,
  PersistedUiState,
  SavedPage
} from './AppPreferences';
import { WindowTopMostController } from './WindowTopMostController';

@Entry
@Component
struct Index {
  @State display: string = '0';
  @State expression: string = '';
  @State history: string[] = [];
  @State memoryStack: string[] = [];
  @State hasMemory: boolean = false;
  @State showHistoryPanel: boolean = false;
  @State isHistorySheetOpen: boolean = false;
  @State isDocked: boolean = false;
  @State isUltraWide: boolean = false;
  @State keepOnTop: boolean = false;
  private windowController: WindowTopMostController = new WindowTopMostController();
  @State sidePaneTab: string = 'history';
  @State currentMode: string = MODE_STANDARD;
  @State showSettings: boolean = false;
  @State angleMode: string = 'DEG';
  @State isScientificNotation: boolean = false;
  @State scientificShift: boolean = false;
  @State trigShift: boolean = false;
  @State trigHyp: boolean = false;
  @State showTrigFlyout: boolean = false;
  @State showFuncFlyout: boolean = false;
  @State graphViewMode: string = 'graph';
  /** 绘图缩放命令通道：Ctrl+加/减号 → 生成唯一请求字符串（含方向）触发 GraphingView @Watch */
  @State graphZoomRequest: string = '';
  private graphZoomSeq: number = 0;
  @State progDisplay: string = '0';
  @State progExpression: string = '';
  @State progHistory: string[] = [];
  @State progRadix: number = 10;
  @State progBitWidth: number = 64;
  @State progHexEnabled: boolean = false;
  @State progBits: number[] = [];
  @State progHexValue: string = '0';
  @State progDecValue: string = '0';
  @State progOctValue: string = '0';
  @State progBinValue: string = '0';
  @State progMemoryStack: string[] = [];
  @State progHasMemory: boolean = false;
  @State unitCategory: string = 'length';
  @State unitFrom: string = 'm';
  @State unitTo: string = 'ft';
  @State unitInput: string = '0';
  @State unitOutput: string = '0';
  @State unitSuggested: UnitSuggestion[] = [];
  /** 货币：在线刷新状态（汇率源固定为 CurrencyRateService 的默认地址） */
  @State currencyRefreshing: boolean = false;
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
  @State dateDiffYears: number = 0;
  @State dateDiffMonths: number = 0;
  @State dateDiffWeeks: number = 0;
  @State dateDiffDays: number = 0;
  @State dateDiffTotalDays: number = 0;
  @State dateDiffSame: boolean = false;
  @State dateOffsetResultY: number = 0;
  @State dateOffsetResultM: number = 0;
  @State dateOffsetResultD: number = 0;
  @State dateOffsetOutOfBound: boolean = false;
  @State showSideBar: boolean = false;
  @State appTheme: string = 'system';
  @State appLanguage: LanguageSetting = 'auto';
  @State fromCurrencyCode: string = 'CNY';
  @State toCurrencyCode: string = 'USD';
  @State currencyInput: string = '0';
  @State currencyOutput: string = '0';
  /** 预格式化的「1 FROM = X TO」汇率行（引擎状态 → 字符串，供 CurrencyConverterView 渲染） */
  @State exchangeRateText: string = '';
  @State currencyUpdatedAt: string = '';
  @State isCurrencyOffline: boolean = true;
  @State isRateOld: boolean = false;
  @State showFromPicker: boolean = false;
  @State showToPicker: boolean = false;
  @State isBackOnHover: boolean = false;

  private standardController: CalculatorModeController = new CalculatorModeController();
  private scientificController: CalculatorModeController = new CalculatorModeController();
  private programmerController: ProgrammerModeController = new ProgrammerModeController();
  private unitController: UnitModeController = new UnitModeController();
  private dateController: DateModeController = new DateModeController();
  private currencyController: CurrencyModeController = new CurrencyModeController();

  /** 当前活跃的计算器控制器：标准与科学各自维护独立的历史与记忆 */
  private activeCalculator(): CalculatorModeController {
    return this.currentMode === MODE_SCIENTIFIC ? this.scientificController : this.standardController;
  }

  /** 当前模式承载历史/记忆的控制器：程序员模式用程序员控制器，其余用活跃计算器。
   *  经 HistoryMemoryCapable 接口多态分发，免去历史面板调用处的模式特判。 */
  private activeHistoryTarget(): HistoryMemoryCapable {
    if (this.currentMode === MODE_PROGRAMMER) {
      return this.programmerController;
    }
    return this.activeCalculator();
  }

  /** 旧版本主题迁移映射已下沉 AppPreferences.normalizeThemeValue，此处仅应用稳定 key */
  private applyColorMode(theme: string): void {
    const appCtx = this.getUIContext().getHostContext()?.getApplicationContext();
    if (!appCtx) return;
    try {
      if (theme === 'dark') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else if (theme === 'light') {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      }
    } catch (err) {
      console.error(`Failed to set colorMode. Cause: ${JSON.stringify(err)}`);
    }
  }

  /** 旧版本 Preferences 的主题迁移逻辑见 AppPreferences.normalizeThemeValue */

  private async loadThemeSetting(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const settings: AppSettingsData = await AppPreferences.loadSettings(ctx);
      this.appTheme = settings.theme;
      this.applyColorMode(settings.theme);

      // 货币汇率：读取上次在线缓存
      if (settings.rateCacheJson.length > 0 && settings.rateCacheUpdatedAt.length > 0) {
        this.currencyController.applyRatesFromJson(settings.rateCacheJson, settings.rateCacheUpdatedAt);
        this.syncCurrencyState();
      }
    } catch (err) {
      console.error(`Failed to load theme setting: ${err}`);
    }
  }

  private async saveThemeSetting(theme: string): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await AppPreferences.saveTheme(ctx, theme);
    } catch (err) {
      console.error(`Failed to save theme setting: ${err}`);
    }
  }

  aboutToAppear(): void {
    // 初始化语言管理器
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    LanguageManager.getInstance().init(context);

    // 恢复上次所在页面（同步读取，避免首帧闪烁到默认标准模式）
    this.restoreLastPage();

    // 引擎历史记录等复合字符串中的错误令牌本地化（语言切换需重启，注入一次即可）
    this.standardController.setLocalizer(this.engineErrorLocalizer);
    this.scientificController.setLocalizer(this.engineErrorLocalizer);

    // 加载保存的语言设置并应用
    LanguageManager.getInstance().loadLanguageSetting().then((setting: LanguageSetting) => {
      this.appLanguage = setting;
      LanguageManager.getInstance().applyLanguage(setting);
    }).catch((err: Error) => {
      console.error(`Failed to load language setting: ${JSON.stringify(err)}`);
    });

    // 加载保存的主题设置并应用
    this.loadThemeSetting();
  }

  /** 恢复中标记：restoreLastPage 触发的 enterMode 会走到 persistUiState，
   *  若不抑制，会用尚未恢复的默认值覆盖刚要读取的存储（类别/币种对丢失）。 */
  private restoringPage: boolean = false;

  /** 恢复上次所在页面：同步读 Preferences（aboutToAppear 阶段，先于首帧渲染）。
   *  仅恢复模式 + 转换器类别 + 货币币种对；会话内容（输入/历史/记忆）不在范围内。 */
  private restoreLastPage(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const saved: SavedPage = AppPreferences.restoreLastPage(ctx);
      // 全部读出后再应用：enterMode 内部会持久化，必须先取值防止自覆盖
      this.restoringPage = true;
      try {
        if (isRestorableMode(saved.mode)) {
          // enterMode 会做对应模式的引擎状态同步；设置页是临时覆盖层，不持久化
          this.enterMode(saved.mode);
        }
        if (saved.unitCategory.length > 0 && UNIT_CATEGORIES.some((c: UnitCategory): boolean => c.key === saved.unitCategory)) {
          this.unitController.selectCategory(saved.unitCategory);
          this.syncUnitState();
        }
        let currencyChanged = false;
        if (findCurrencyByCode(saved.currencyFrom) !== undefined) {
          this.currencyController.selectFromCurrency(saved.currencyFrom);
          currencyChanged = true;
        }
        if (findCurrencyByCode(saved.currencyTo) !== undefined) {
          this.currencyController.selectToCurrency(saved.currencyTo);
          currencyChanged = true;
        }
        if (currencyChanged) {
          this.syncCurrencyState();
        }
      } finally {
        this.restoringPage = false;
      }
    } catch (err) {
      console.error(`Failed to restore last page: ${err}`);
      this.restoringPage = false;
    }
  }

  /** 保存当前页面状态（模式/类别/币种对），供下次启动恢复。仅在导航与选择变更时调用。 */
  private persistUiState(): void {
    if (this.restoringPage) {
      return;
    }
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const state = new PersistedUiState();
      state.mode = this.currentMode;
      state.unitCategory = this.unitCategory;
      state.currencyFrom = this.fromCurrencyCode;
      state.currencyTo = this.toCurrencyCode;
      AppPreferences.persistUiState(ctx, state);
    } catch (err) {
      console.error(`Failed to persist page state: ${err}`);
    }
  }

  /** 引擎错误令牌 → 当前语言文本（未识别的令牌原样返回）。箭头属性以保持 this 绑定。 */
  private engineErrorLocalizer = (token: string): string => {
    try {
      const mgr = getContext(this).resourceManager;
      if (token === 'ERR_DIV_BY_ZERO') {
        return resStr(mgr, $r('app.string.err_div_by_zero'));
      }
      if (token === 'ERR_INVALID_INPUT') {
        return resStr(mgr, $r('app.string.err_invalid_input'));
      }
    } catch (err) {
      // 资源管理器不可用时回退为令牌原文
    }
    return token;
  }

  private handleLanguageChange(language: LanguageSetting): void {
    this.appLanguage = language;
    LanguageManager.getInstance().saveLanguageSetting(language);
    LanguageManager.getInstance().applyLanguage(language);
  }

  /** 键盘快捷键入口：解析物理按键并按当前模式路由；已处理的按键阻断冒泡 */
  private handleShortcutKeyEvent(event: KeyEvent): void {
    const action = resolveShortcut(event);
    if (action === null) {
      return;
    }
    if (this.dispatchShortcut(action)) {
      event.stopPropagation();
    }
  }

  /** 按当前模式分发快捷键动作，返回是否已处理 */
  private dispatchShortcut(action: string): boolean {
    // 设置页与侧边栏打开时不响应计算器快捷键
    if (this.showSettings || this.showSideBar) {
      return false;
    }
    switch (this.currentMode) {
      case MODE_STANDARD:
      case MODE_SCIENTIFIC:
        return this.dispatchCalcShortcut(action);
      case MODE_GRAPHING:
        return this.dispatchGraphShortcut(action);
      case MODE_PROGRAMMER:
        return this.dispatchProgrammerShortcut(action);
      case MODE_CONVERTER:
      case MODE_CURRENCY:
        return this.dispatchNumericInputShortcut(action);
      default:
        return false;
    }
  }

  /** 标准/科学模式快捷键分发 */
  private dispatchCalcShortcut(action: string): boolean {
    switch (action) {
      case 'MS':
        this.memoryStore();
        return true;
      case 'MR':
        this.recallMemory();
        return true;
      case 'M+':
        this.memoryAdd();
        return true;
      case 'M-':
        this.memorySubtract();
        return true;
      case 'MC':
        this.clearMemory();
        return true;
      case 'history':
        this.toggleHistoryPanel();
        return true;
      case '(':
      case ')':
        // 括号仅科学模式（表达式模式）支持
        if (this.currentMode === MODE_SCIENTIFIC) {
          this.handleScientificRowKey(action, 'scientific');
          return true;
        }
        return false;
      case '1/x':
      case '√x':
        if (this.currentMode === MODE_SCIENTIFIC) {
          this.handleScientificRowKey(action, 'scientific');
        } else {
          this.handleKey(action);
        }
        return true;
      default:
        if (isDigitAction(action) || CALC_KEY_ACTIONS.has(action)) {
          this.handleKey(action);
          return true;
        }
        // A-F 等十六进制字母在标准/科学模式无对应按键
        return false;
    }
  }

  /** 程序员模式快捷键分发（数字按当前进制过滤，A-F 仅 HEX 下有效） */
  private dispatchProgrammerShortcut(action: string): boolean {
    switch (action) {
      case 'MS':
        this.memoryStore();
        return true;
      case 'MR':
        this.recallMemory();
        return true;
      case 'M+':
        this.memoryAdd();
        return true;
      case 'M-':
        this.memorySubtract();
        return true;
      case 'MC':
        this.clearMemory();
        return true;
      case 'history':
        this.toggleHistoryPanel();
        return true;
      case '=':
        this.handleProgrammerKey('=', 'equals');
        return true;
      case '⌫':
        this.handleProgrammerKey('⌫', 'operator');
        return true;
      case 'C':
        this.handleProgrammerKey('C', 'operator');
        return true;
      case 'CE':
        this.handleProgrammerKey('CE', 'operator');
        return true;
      case '±':
        this.handleProgrammerKey('±', 'operator');
        return true;
      case '%':
        this.handleProgrammerKey('mod', 'operator');
        return true;
      case '+':
      case '−':
      case '×':
      case '÷':
        this.handleProgrammerKey(action, 'operator');
        return true;
      case '.':
        return false;
      default:
        if (this.programmerController.isInputEnabled(action)) {
          this.handleProgrammerKey(action, 'number');
          return true;
        }
        return false;
    }
  }

  /** 转换器/货币模式快捷键分发（数字输入面板） */
  private dispatchNumericInputShortcut(action: string): boolean {
    const isConverter = this.currentMode === MODE_CONVERTER;
    switch (action) {
      case '⌫':
      case 'C':
      case 'CE':
      case '±':
        if (isConverter) {
          this.handleUnitKey(action, 'operator');
        } else {
          this.handleCurrencyKey(action, 'operator');
        }
        return true;
      default:
        if (isDigitAction(action) || action === '.') {
          if (isConverter) {
            this.handleUnitKey(action, 'number');
          } else {
            this.handleCurrencyKey(action, 'number');
          }
          return true;
        }
        return false;
    }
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
            ForEach(MODE_DESCRIPTORS, (mode: ModeDescriptor) => {
              this.sideBarButton(mode);
            }, (mode: ModeDescriptor) => mode.key)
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
        this.sideBarButton(SETTINGS_DESCRIPTOR);
      }
      .width(280)
      .height('100%')
      .backgroundColor($r('app.color.sidebar_background'))
      .backdropBlur(100)
      .padding({ bottom: 16 });

      Stack() {
      Row() {
      Column() {
        Row({ space: 8 }) {
          if (this.showSettings) {
            // 设置页是独立页面：2in1 下返回按钮置于标题栏图标左侧、贴窗口左上角
            Row() {
              SymbolGlyph($r('sys.symbol.arrow_left'))
                .fontSize(18)
                .fontColor([$r('app.color.secondary_text')]);
            }
            .backgroundColor(this.isBackOnHover ? $r('app.color.function_background') : Color.Transparent)
            .justifyContent(FlexAlign.Center)
            .width(48)
            .height(36)
            .borderRadius(6)
            .onClick(() => { this.exitSettings(); })
            .onHover((event) => {
              this.isBackOnHover = event;
            })
            .accessibilityText($r('app.string.a11y_back'));
          }
          Row({ space: 8 }){
            Image($r('app.media.foreground'))
              .height(24)
              .width(24);
            Text($r('app.string.EntryAbility_label'))
              .layoutWeight(1)
              .textAlign(TextAlign.Start)
          }
          .align(Alignment.Center)
          .justifyContent(FlexAlign.Center)
          .padding({left: this.showSettings ? 0 : 20, top:6})
        }
        .alignItems(VerticalAlign.Top)
        .align(Alignment.Center)
        .justifyContent(FlexAlign.Center)
        .visibility(deviceInfo.deviceType == '2in1' && !this.keepOnTop ? Visibility.Visible : Visibility.None)
        Row() {
          if (this.showSettings && !this.keepOnTop && deviceInfo.deviceType != '2in1') {
            // 设置页（手机/平板）：左上角模式切换改为返回按钮，返回进入前的模式
            Row() {
              SymbolGlyph($r('sys.symbol.chevron_left'))
                .fontSize(22)
                .fontColor([$r('app.color.secondary_text')]);
            }
            .justifyContent(FlexAlign.Center)
            .width(36)
            .height(30)
            .borderRadius(6)
            .onClick(() => { this.exitSettings(); })
            .accessibilityText($r('app.string.a11y_back'));
          } else if (!this.showSettings && !this.keepOnTop) {
            Text('󰄿')
              .fontSize(24)
              .fontColor($r('app.color.secondary_text'))
              .width(36)
              .textAlign(TextAlign.Center)
              .onClick(() => { this.showSideBar = !this.showSideBar; })
              .accessibilityText(this.showSideBar ? $r('app.string.a11y_close_sidebar') : $r('app.string.a11y_open_sidebar'));
          }
          Text(this.showSettings ? $r('app.string.settings_title') : (this.currentMode === MODE_CURRENCY ? $r('app.string.mode_currency') : (this.currentMode === MODE_CONVERTER ? this.currentUnitCategoryLabel() : this.currentModeLabel())))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.primary_text'))
            .margin({ left: 8 })
            .visibility(this.keepOnTop ? Visibility.None : Visibility.Visible);
          // 2in1 标准模式：置顶简洁模式切换（对齐 Windows 计算器「置顶」按钮）
          if (deviceInfo.deviceType === '2in1' && this.currentMode === MODE_STANDARD && !this.showSettings) {
            Row() {
              SymbolGlyph(this.keepOnTop ? $r('sys.symbol.enlarge_window'): $r('sys.symbol.arrow_right_up_and_square'))
                .fontSize(18)
                .fontColor([$r('app.color.secondary_text')]);
            }
            .justifyContent(FlexAlign.Center)
            .width(36)
            .height(30)
            .borderRadius(6)
            .backgroundColor(Color.Transparent)
            .onClick(() => this.toggleKeepOnTop())
            .bindTips(this.keepOnTop ? $r('app.string.tooltip_exit_keep_on_top') : $r('app.string.tooltip_keep_on_top'), TIPS_NO_ARROW)
            .accessibilityText(this.keepOnTop ? $r('app.string.index_exit_keep_on_top') : $r('app.string.index_keep_on_top'));
          }
          Blank();
          // 绘图模式：窄屏下显示视图切换按钮（进入设置等非绘图页面时隐藏）
          if (this.currentMode === MODE_GRAPHING && !this.isDocked && !this.showSettings) {
            Row({ space: 0 }) {
              Row() {
                SymbolGlyph($r('sys.symbol.twist_transformation'))
                  .fontSize(18)
                  .fontColor([this.graphViewMode === 'graph' ? Color.White : $r('app.color.secondary_text')]);
              }
              .width(36)
              .height(30)
              .borderRadius(6)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.graphViewMode === 'graph' ? $r('app.color.accent_color') : $r('app.color.function_background'))
              .onClick(() => { this.graphViewMode = 'graph'; })
              .bindTips($r('app.string.tooltip_switch_to_graph'), TIPS_NO_ARROW)
              .accessibilityText($r('app.string.index_graph_view'));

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
                .bindTips($r('app.string.tooltip_switch_to_equation'), TIPS_NO_ARROW)
                .accessibilityText($r('app.string.index_expression_view'));
            }
            .borderRadius(6)
            .borderWidth(1)
            .borderColor($r('app.color.accent_color'))
          }
          if (this.currentSupportsHistoryPane() && !this.isDocked && !this.keepOnTop) {
            Text('󰏕')
              .fontSize(23)
              .fontColor(this.history.length > 0 ? $r('app.color.primary_text') : $r('app.color.muted_text'))
              .width(40)
              .textAlign(TextAlign.Center)
              .onClick(() => this.toggleHistoryPanel())
              .bindTips($r('app.string.tooltip_history'), TIPS_NO_ARROW);
          }
        }
        .height(54)
        .width('100%')
        .padding({ left: 12, right: 8, top: 10 });

        if (this.showSettings) {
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
        } else if (this.currentMode === MODE_GRAPHING) {
        GraphingView({ isDocked: this.isDocked, viewMode: this.graphViewMode, appTheme: this.appTheme, onToggleViewMode: (mode: string) => { this.graphViewMode = mode; }, zoomRequest: this.graphZoomRequest })
          .layoutWeight(1)
      } else if (this.currentMode === MODE_CURRENCY) {
        CurrencyConverterView({
          fromCurrencyCode: this.fromCurrencyCode,
          toCurrencyCode: this.toCurrencyCode,
          currencyInput: this.currencyInput,
          currencyOutput: this.currencyOutput,
          exchangeRateText: this.exchangeRateText,
          currencyUpdatedAt: this.currencyUpdatedAt,
          isCurrencyOffline: this.isCurrencyOffline,
          isRateOld: this.isRateOld,
          showFromPicker: this.showFromPicker,
          showToPicker: this.showToPicker,
          isDocked: this.isDocked,
          isRefreshing: this.currencyRefreshing,
          onRefreshRates: () => { this.refreshCurrencyRates(); },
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
      } else if (this.currentMode === MODE_PROGRAMMER) {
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
          onToggleBit: (bitPos: number) => this.toggleProgBit(bitPos),
          progHexValue: this.progHexValue,
          progDecValue: this.progDecValue,
          progOctValue: this.progOctValue,
          progBinValue: this.progBinValue,
          progHistory: this.progHistory,
          progMemoryStack: this.progMemoryStack,
          hasMemory: this.progHasMemory,
          isDocked: this.isDocked,
          isHistorySheetOpen: this.isHistorySheetOpen,
          sidePaneTab: this.sidePaneTab,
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
      } else if (this.currentMode === MODE_CONVERTER) {
        ConverterView({
          unitCategory: this.unitCategory,
          allowNegative: this.unitController.category.allowNegative,
          unitFrom: this.unitFrom,
          unitTo: this.unitTo,
          unitInput: this.unitInput,
          unitOutput: this.unitOutput,
          unitSuggested: this.unitSuggested,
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
            this.unitController.setActiveSide(side);
          }
        })
      } else if (this.currentMode === MODE_DATE) {
        DateCalcView({
          dateCalcType: this.dateCalcType,
          dateFrom: this.dateFrom,
          dateTo: this.dateTo,
          dateOffsetFrom: this.dateOffsetFrom,
          dateYearOffset: this.dateYearOffset,
          dateMonthOffset: this.dateMonthOffset,
          dateDayOffset: this.dateDayOffset,
          dateIsAdd: this.dateIsAdd,
          dateDiffYears: this.dateDiffYears,
          dateDiffMonths: this.dateDiffMonths,
          dateDiffWeeks: this.dateDiffWeeks,
          dateDiffDays: this.dateDiffDays,
          dateDiffSame: this.dateDiffSame,
          dateDiffTotalDays: this.dateDiffTotalDays,
          dateOffsetResultY: this.dateOffsetResultY,
          dateOffsetResultM: this.dateOffsetResultM,
          dateOffsetResultD: this.dateOffsetResultD,
          dateOffsetOutOfBound: this.dateOffsetOutOfBound,
                    onSetCalcType: (type: string) => {
            if (this.dateCalcType !== type) {
              this.dateCalcType = type;
              this.syncDateState();
            }
          },
          onSetFrom: (d: Date) => {
            this.dateController.setFromDate(d);
            this.dateFrom = d;
            this.syncDateState();
          },
          onSetTo: (d: Date) => {
            this.dateController.setToDate(d);
            this.dateTo = d;
            this.syncDateState();
          },
          onSetOffsetFrom: (d: Date) => {
            this.dateController.setOffsetFromDate(d);
            this.dateOffsetFrom = d;
            this.syncDateState();
          },
          onSetYearOffset: (v: number) => { this.dateController.setYearOffset(v); this.syncDateState(); },
          onSetMonthOffset: (v: number) => { this.dateController.setMonthOffset(v); this.syncDateState(); },
          onSetDayOffset: (v: number) => { this.dateController.setDayOffset(v); this.syncDateState(); },
          onSetAdd: (isAdd: boolean) => {
            this.dateController.setAddDirection(isAdd);
            this.dateIsAdd = isAdd;
            this.syncDateState();
          }
        }).layoutWeight(1)
      } else if (this.currentMode === MODE_SCIENTIFIC) {
        ScientificView({
          display: this.display,
          expression: this.expression,
          hasMemory: this.hasMemory,
          isDocked: this.isDocked,
          isUltraWide: this.isUltraWide,
          angleMode: this.angleMode,
          fEActive: this.isScientificNotation,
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
          compactMode: this.keepOnTop,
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
      .width(this.isDocked && this.currentSupportsHistoryPane() && !this.keepOnTop ? (this.isUltraWide ? '68%' : '60%') : '100%')
      .height('100%')
      .padding({ top: 0 });
      if (this.isDocked && this.currentSupportsHistoryPane() && !this.keepOnTop) {
        HistoryPanel({
          sidePaneTab: this.sidePaneTab,
          history: this.currentMode === MODE_PROGRAMMER ? this.progHistory : this.history,
          memoryStack: this.currentMode === MODE_PROGRAMMER ? this.progMemoryStack : this.memoryStack,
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
    // 键盘快捷键：根容器持焦并接收冒泡按键事件（2in1/键盘设备）
    .focusable(true)
    .defaultFocus(true)
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down && event.source === SourceType.TouchScreen) {
        markTouchInput();
      }
    })
    .onKeyEvent((event: KeyEvent) => this.handleShortcutKeyEvent(event))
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
    this.activeCalculator().handleKey(label, '');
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
    this.activeCalculator().handleKey(label, kind);
    this.syncEngineState();
  }

  private toggleAngleMode(): void {
    this.angleMode = this.activeCalculator().cycleAngleMode();
  }

  private toggleScientificNotation(): void {
    this.activeCalculator().toggleScientificNotation();
    this.syncEngineState();
  }

  private syncEngineState(): void {
    const snapshot = this.activeCalculator().getSnapshot();
    this.display = snapshot.display;
    this.expression = snapshot.expression;
    this.history = snapshot.history;
    this.memoryStack = snapshot.memoryStack.map((v: number): string => groupDecimalDigits(v.toString()));
    this.hasMemory = snapshot.hasMemory;
    this.isScientificNotation = snapshot.scientificNotation;
  }

  private memoryStore(): void {
    this.activeHistoryTarget().memoryStore();
    this.syncActiveHistoryState();
  }

  private openMemoryPanel(): void {
    this.sidePaneTab = 'memory';
    if (this.isDocked) {
      this.showHistoryPanel = true;
    } else {
      this.isHistorySheetOpen = true;
    }
  }

  private memoryAdd(): void {
    this.activeHistoryTarget().memoryAdd();
    this.syncActiveHistoryState();
  }

  private memorySubtract(): void {
    this.activeHistoryTarget().memorySubtract();
    this.syncActiveHistoryState();
  }

  private recallMemory(): void {
    this.activeHistoryTarget().memoryRecall();
    this.syncActiveHistoryState();
  }
  private toggleHistoryPanel(): void {
    if (this.isDocked) {
      this.showHistoryPanel = !this.showHistoryPanel;
    } else {
      this.sidePaneTab = 'history';
      this.isHistorySheetOpen = true;
    }
  }

  private toggleKeepOnTop(): void {
    this.keepOnTop = !this.keepOnTop;
    if (this.keepOnTop) {
      this.showSideBar = false;
      this.isHistorySheetOpen = false;
    }
    this.applyKeepOnTopWindow();
  }

  /** 绘图模式快捷键分发：Ctrl+加/减号画布视口缩放（对齐原版） */
  private dispatchGraphShortcut(action: string): boolean {
    if (action === 'graph-zoom-in') {
      this.requestGraphZoom('in');
      return true;
    }
    if (action === 'graph-zoom-out') {
      this.requestGraphZoom('out');
      return true;
    }
    return false;
  }

  /** 请求绘图缩放：每次生成唯一请求串（方向+序号），避免多 prop 同步时序导致方向滞后 */
  private requestGraphZoom(direction: string): void {
    this.graphZoomSeq++;
    this.graphZoomRequest = direction + '-' + this.graphZoomSeq.toString();
  }

  /** 置顶窗口的 resize/move/topmost/标题栏控制见 WindowTopMostController.apply */
  private applyKeepOnTopWindow(): void {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.windowController.apply(ctx, this.keepOnTop);
  }

  private clearHistory(): void {
    this.activeHistoryTarget().clearHistory();
    this.syncActiveHistoryState();
  }

  private restoreHistoryItem(index: number): void {
    this.activeHistoryTarget().restoreHistoryItem(index);
    this.syncActiveHistoryState();
    this.showHistoryPanel = false;
  }

  private clearMemory(): void {
    this.activeHistoryTarget().memoryClear();
    this.syncActiveHistoryState();
  }

  /** 按当前模式同步对应控制器快照到 @State（历史/记忆操作后刷新面板数据） */
  private syncActiveHistoryState(): void {
    if (this.currentMode === MODE_PROGRAMMER) {
      this.syncProgrammerState();
    } else {
      this.syncEngineState();
    }
  }

  @Builder
  sideBarButton(mode: ModeDescriptor) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.modeIsActive(mode.key) ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(mode.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(mode.label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.modeIsActive(mode.key) ? $r('app.color.active_bar_item_background') : Color.Transparent)
    .borderRadius(6)
    .onClick(() => { this.enterMode(mode.key); })
    .accessibilityText(mode.a11yLabel);
  }

  @Builder
  currencyEntryItem() {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.modeIsActive(MODE_CURRENCY) ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(CURRENCY_DESCRIPTOR.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(CURRENCY_DESCRIPTOR.label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.modeIsActive(MODE_CURRENCY) ? '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => { this.enterMode(MODE_CURRENCY); })
    .accessibilityText(CURRENCY_DESCRIPTOR.a11yLabel);
  }

  @Builder
  unitCategoryItem(cat: UnitCategory) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.currentMode === MODE_CONVERTER && !this.showSettings && this.unitCategory === cat.key ?
          $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(cat.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(UNIT_CATEGORY_RES.get(cat.key) ?? cat.key)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.currentMode === MODE_CONVERTER && !this.showSettings && this.unitCategory === cat.key ?
      '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => {
      this.enterMode(MODE_CONVERTER);
      if (this.unitController.category.key !== cat.key) {
        this.setUnitCategory(cat.key);
      }
      this.showUnitFromPicker = false;
      this.showUnitToPicker = false;
    });
  }

  private modeIsActive(key: string): boolean {
    if (key === MODE_SETTINGS) return this.showSettings;
    return !this.showSettings && this.currentMode === key;
  }

  /** 转换器标题栏分类显示名：unitCategory 存 key，资源化显示；未命中回退原值。 */
  private currentUnitCategoryLabel(): ResourceStr {
    return UNIT_CATEGORY_RES.get(this.unitCategory) ?? this.unitCategory;
  }

  private currentSupportsHistoryPane(): boolean {
    return !this.showSettings && supportsHistoryPane(this.currentMode);
  }

  private currentModeLabel(): ResourceStr {
    return modeTitle(this.currentMode);
  }

  private enterMode(key: string): void {
    this.showSideBar = false;
    if (key === MODE_SETTINGS) {
      this.showSettings = true;
      return;
    }
    this.showSettings = false;
    this.currentMode = key;
    if (key === MODE_CONVERTER) {
      this.syncUnitState();
    }
    if (key === MODE_DATE) {
      this.syncDateState();
    }
    if (key === MODE_CURRENCY) {
      this.syncCurrencyState();
    }
    // 标准/科学切换时同步显示状态，使历史与记忆反映对应引擎
    if (key === MODE_STANDARD || key === MODE_SCIENTIFIC) {
      this.syncEngineState();
    }
    // 切换模式时收起所有临时浮层，避免切回科学模式时旧浮层状态残留导致重新弹出
    this.showTrigFlyout = false;
    this.showFuncFlyout = false;
    this.showFromPicker = false;
    this.showToPicker = false;
    this.showUnitFromPicker = false;
    this.showUnitToPicker = false;
    this.showHistoryPanel = false;
    this.persistUiState();
  }

  /** 关闭设置页：设置页为独立覆盖页，返回即回到进入前的模式（模式状态未变） */
  private exitSettings(): void {
    this.showSettings = false;
    this.showSideBar = false;
  }

  private handleProgrammerKey(label: string, kind: string): void {
    this.programmerController.handleKey(label, kind);
    this.syncProgrammerState();
  }

  private syncProgrammerState(): void {
    const snapshot = this.programmerController.getSnapshot();
    this.progDisplay = snapshot.display;
    this.progExpression = snapshot.expression;
    this.progHistory = snapshot.history;
    this.progRadix = snapshot.radix;
    this.progBitWidth = snapshot.bitWidth;
    this.progHexEnabled = snapshot.hexEnabled;
    this.progBits = snapshot.bits;
    this.progHexValue = snapshot.hexValue;
    this.progDecValue = snapshot.decValue;
    this.progOctValue = snapshot.octValue;
    this.progBinValue = snapshot.binValue;
    this.progMemoryStack = snapshot.memoryStack;
    this.progHasMemory = snapshot.hasMemory;
  }

  private setProgRadix(radix: number): void {
    this.programmerController.setRadix(radix);
    this.syncProgrammerState();
  }

  private setProgBitWidth(width: number): void {
    this.programmerController.setBitWidth(width);
    this.syncProgrammerState();
  }

  private toggleProgBit(bitPos: number): void {
    this.programmerController.toggleBit(bitPos);
    this.syncProgrammerState();
  }

  private handleUnitKey(label: string, kind: string): void {
    this.unitController.handleKey(label, kind);
    this.syncUnitState();
  }

  private syncUnitState(): void {
    const snapshot = this.unitController.getSnapshot();
    this.unitCategory = snapshot.categoryKey;
    this.unitFrom = snapshot.fromKey;
    this.unitTo = snapshot.toKey;
    this.unitInput = snapshot.input;
    this.unitOutput = snapshot.output;
    this.unitSuggested = snapshot.suggested;
  }

  private syncDateState(): void {
    const diff = this.dateController.getDiffResult();
    this.dateDiffYears = diff.years;
    this.dateDiffMonths = diff.months;
    this.dateDiffWeeks = diff.weeks;
    this.dateDiffDays = diff.days;
    this.dateDiffTotalDays = diff.totalDays;
    this.dateDiffSame = diff.sameDates;
    const offset = this.dateController.getOffsetResult();
    this.dateOffsetOutOfBound = offset.outOfBound;
    if (offset.resultDate !== null) {
      this.dateOffsetResultY = offset.resultDate.getFullYear();
      this.dateOffsetResultM = offset.resultDate.getMonth() + 1;
      this.dateOffsetResultD = offset.resultDate.getDate();
    }
  }

  private setUnitCategory(key: string): void {
    this.unitController.selectCategory(key);
    this.syncUnitState();
    this.persistUiState();
  }

  private setUnitFrom(key: string): void {
    this.unitController.selectFromUnit(key);
    this.syncUnitState();
    this.showUnitFromPicker = false;
  }

  private setUnitTo(key: string): void {
    this.unitController.selectToUnit(key);
    this.syncUnitState();
    this.showUnitToPicker = false;
  }

  private handleCurrencyKey(label: string, kind: string): void {
    this.currencyController.handleKey(label, kind);
    this.syncCurrencyState();
  }

  private syncCurrencyState(): void {
    const snapshot = this.currencyController.getSnapshot();
    this.fromCurrencyCode = snapshot.fromCurrency.code;
    this.toCurrencyCode = snapshot.toCurrency.code;
    this.currencyInput = snapshot.input;
    this.currencyOutput = snapshot.output;
    this.exchangeRateText = this.currencyController.exchangeRateText();
    this.currencyUpdatedAt = this.currencyController.formattedTimestamp();
    this.isCurrencyOffline = snapshot.isOffline;
    this.isRateOld = this.currencyController.isRateOlderThanWeek();
  }

  /** 货币：拉取在线汇率（固定默认源），成功后应用、缓存并重算 */
  private async refreshCurrencyRates(): Promise<void> {
    if (this.currencyRefreshing) return;
    this.currencyRefreshing = true;
    try {
      const result = await fetchRatesFrom(DEFAULT_RATE_SOURCE_URL);
      const mgr = getContext(this).resourceManager;
      if (result.ok && result.rates !== null) {
        this.currencyController.applyRates(result.rates, result.updatedAt);
        this.syncCurrencyState();
        try {
          const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
          AppPreferences.saveRateCache(ctx, this.currencyController.exportRatesJson(), result.updatedAt);
        } catch (cacheErr) {
          console.error(`Failed to cache rates: ${cacheErr}`);
        }
        this.getUIContext().getPromptAction().showToast({
          message: resStr(mgr, $r('app.string.currency_refresh_ok'))
        });
      } else {
        this.getUIContext().getPromptAction().showToast({
          message: resStr(mgr, $r('app.string.currency_refresh_fail'))
        });
      }
    } finally {
      this.currencyRefreshing = false;
    }
  }

  private setFromCurrency(code: string): void {
    this.currencyController.selectFromCurrency(code);
    this.syncCurrencyState();
    this.persistUiState();
    this.showFromPicker = false;
  }

  private setToCurrency(code: string): void {
    this.currencyController.selectToCurrency(code);
    this.syncCurrencyState();
    this.persistUiState();
    this.showToPicker = false;
  }
}

