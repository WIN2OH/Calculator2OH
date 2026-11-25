import { HistoryMemoryCapable } from '../model/HistoryMemoryCapable';
import { UNIT_CATEGORIES, UnitCategory } from '../model/UnitConverterEngine';
import { UNIT_CATEGORY_RES } from './UnitResources';
import { groupDecimalDigits } from '../model/NumberDisplay';
import { SettingsView } from './SettingsView';
import { HistoryPanel } from './HistoryPanel';
import { StandardView } from './StandardView';
import { ScientificView } from './ScientificView';
import { ProgrammerView } from './ProgrammerView';
import { UnitPane } from './modes/UnitPane';
import { DatePane } from './modes/DatePane';
import { CurrencyPane } from './modes/CurrencyPane';
import { GraphingView } from './GraphingView';
import { AppSideBar } from './shell/AppSideBar';
import { AppHeader } from './shell/AppHeader';
import { findCurrencyByCode } from '../model/CurrencyData';
import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';
import { resStr } from '../utils/ResourceText';
import { markTouchInput } from '../utils/InputMode';
import { resolveShortcut, isDigitAction, CALC_KEY_ACTIONS } from '../utils/KeyboardShortcuts';
import { CalculatorModeController } from '../model/modes/CalculatorModeController';
import { ProgrammerModeController } from '../model/modes/ProgrammerModeController';
import { UnitModeController } from '../model/modes/UnitModeController';
import { DateModeController } from '../model/modes/DateModeController';
import { CurrencyModeController } from '../model/modes/CurrencyModeController';
import { ShortcutTargets, routeShortcut } from '../model/modes/ShortcutRouter';
import {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_DATE,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_SETTINGS,
  CURRENCY_DESCRIPTOR,
  isRestorableMode,
  supportsHistoryPane,
  modeTitle
} from './shell/ModeCatalog';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { AppSettingsData, SavedPage } from './AppPreferences';
import { UiStateStore } from './shell/UiStateStore';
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
  /** 转换器分类 key：仅侧边栏高亮/标题使用；面板内部持有其余渲染镜像 */
  @State unitCategory: string = 'length';
  /** 外部（快捷键/侧边栏）改动控制器后的面板重同步计数 */
  @State unitSyncTick: number = 0;
  @State currencySyncTick: number = 0;
  @State showSideBar: boolean = false;
  @State appTheme: string = 'system';
  @State appLanguage: LanguageSetting = 'auto';

  private standardController: CalculatorModeController = new CalculatorModeController();
  private scientificController: CalculatorModeController = new CalculatorModeController();
  private programmerController: ProgrammerModeController = new ProgrammerModeController();
  private unitController: UnitModeController = new UnitModeController();
  private dateController: DateModeController = new DateModeController();
  private currencyController: CurrencyModeController = new CurrencyModeController();
  private uiStateStore: UiStateStore = new UiStateStore();
  /** 快捷键落点表：路由（model/modes/ShortcutRouter）只调用这些闭包 */
  private shortcutTargets: ShortcutTargets = new ShortcutTargets();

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
      const settings: AppSettingsData = await this.uiStateStore.loadSettings(ctx);
      this.appTheme = settings.theme;
      this.applyColorMode(settings.theme);

      // 货币汇率：读取上次在线缓存（CurrencyPane 挂载时按控制器快照渲染）
      if (settings.rateCacheJson.length > 0 && settings.rateCacheUpdatedAt.length > 0) {
        this.currencyController.applyRatesFromJson(settings.rateCacheJson, settings.rateCacheUpdatedAt);
      }
    } catch (err) {
      console.error(`Failed to load theme setting: ${err}`);
    }
  }

  private async saveThemeSetting(theme: string): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await this.uiStateStore.saveTheme(ctx, theme);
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

    // 快捷键落点表（路由在 model/modes/ShortcutRouter）
    this.bindShortcutTargets();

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

  /** 恢复上次所在页面：同步读 Preferences（aboutToAppear 阶段，先于首帧渲染）。
   *  仅恢复模式 + 转换器类别 + 货币币种对；会话内容（输入/历史/记忆）不在范围内。
   *  恢复期间 UiStateStore 抑制持久化，避免 enterMode 用默认值覆盖存储。 */
  private restoreLastPage(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.uiStateStore.restorePage(ctx, (saved: SavedPage) => {
        if (isRestorableMode(saved.mode)) {
          // enterMode 会做对应模式的引擎状态同步；设置页是临时覆盖层，不持久化
          this.enterMode(saved.mode);
        }
        if (saved.unitCategory.length > 0 && UNIT_CATEGORIES.some((c: UnitCategory): boolean => c.key === saved.unitCategory)) {
          this.unitController.selectCategory(saved.unitCategory);
          this.unitCategory = this.unitController.category.key;
        }
        // 货币币种对直接写回控制器；CurrencyPane 挂载时按快照恢复
        if (findCurrencyByCode(saved.currencyFrom) !== undefined) {
          this.currencyController.selectFromCurrency(saved.currencyFrom);
        }
        if (findCurrencyByCode(saved.currencyTo) !== undefined) {
          this.currencyController.selectToCurrency(saved.currencyTo);
        }
      });
    } catch (err) {
      console.error(`Failed to restore last page: ${err}`);
    }
  }

  /** 保存当前页面状态（模式/类别/币种对），供下次启动恢复。仅在导航与选择变更时调用。 */
  private persistUiState(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const currency = this.currencyController.getSnapshot();
      this.uiStateStore.persistPage(ctx, this.currentMode, this.unitCategory,
        currency.fromCurrency.code, currency.toCurrency.code);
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

  /** 键盘快捷键入口：解析物理按键并交给路由；已处理的按键阻断冒泡 */
  private handleShortcutKeyEvent(event: KeyEvent): void {
    const action = resolveShortcut(event);
    if (action === null) {
      return;
    }
    const blocked: boolean = this.showSettings || this.showSideBar;
    if (routeShortcut(action, this.currentMode, blocked, this.shortcutTargets)) {
      event.stopPropagation();
    }
  }

  /** 绑定快捷键落点：路由只管动作分派，具体执行仍是 Index 的既有方法 */
  private bindShortcutTargets(): void {
    const targets = this.shortcutTargets;
    targets.memoryStore = () => { this.memoryStore(); };
    targets.recallMemory = () => { this.recallMemory(); };
    targets.memoryAdd = () => { this.memoryAdd(); };
    targets.memorySubtract = () => { this.memorySubtract(); };
    targets.clearMemory = () => { this.clearMemory(); };
    targets.toggleHistoryPanel = () => { this.toggleHistoryPanel(); };
    targets.calculatorKey = (label: string, kind: string) => { this.handleScientificRowKey(label, kind); };
    targets.isCalculatorAction = (action: string) => isDigitAction(action) || CALC_KEY_ACTIONS.has(action);
    targets.programmerKey = (label: string, kind: string) => { this.handleProgrammerKey(label, kind); };
    targets.isProgrammerInput = (action: string) => this.programmerController.isInputEnabled(action);
    targets.unitKey = (label: string, kind: string) => { this.handleUnitKey(label, kind); };
    targets.currencyKey = (label: string, kind: string) => { this.handleCurrencyKey(label, kind); };
    targets.graphZoom = (direction: string) => { this.requestGraphZoom(direction); };
  }

  build() {
    SideBarContainer(SideBarContainerType.Overlay) {
      AppSideBar({
        currentMode: this.currentMode,
        showSettings: this.showSettings,
        unitCategory: this.unitCategory,
        onCloseSidebar: () => { this.showSideBar = false; },
        onSelectMode: (key: string) => { this.enterMode(key); },
        onSelectUnitCategory: (key: string) => { this.selectUnitCategory(key); }
      })

      Stack() {
      Row() {
      Column() {
        AppHeader({
          title: this.headerTitle(),
          showSettings: this.showSettings,
          showSideBar: this.showSideBar,
          keepOnTop: this.keepOnTop,
          currentMode: this.currentMode,
          graphViewMode: this.graphViewMode,
          isDocked: this.isDocked,
          supportsHistory: this.currentSupportsHistoryPane(),
          hasHistory: this.history.length > 0,
          onBack: () => { this.exitSettings(); },
          onToggleSideBar: () => { this.showSideBar = !this.showSideBar; },
          onToggleKeepOnTop: () => { this.toggleKeepOnTop(); },
          onSetGraphViewMode: (mode: string) => { this.graphViewMode = mode; },
          onToggleHistory: () => { this.toggleHistoryPanel(); }
        })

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
        CurrencyPane({
          isDocked: this.isDocked,
          syncTick: this.currencySyncTick,
          controller: this.currencyController,
          onPersistNeeded: () => { this.persistUiState(); }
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
        UnitPane({
          isDocked: this.isDocked,
          syncTick: this.unitSyncTick,
          controller: this.unitController
        })
      } else if (this.currentMode === MODE_DATE) {
        DatePane({ controller: this.dateController })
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

  /** 标题栏文本：设置页优先；转换器显示当前分类名；其余走模式目录 */
  private headerTitle(): ResourceStr {
    if (this.showSettings) return $r('app.string.settings_title');
    if (this.currentMode === MODE_CURRENCY) return CURRENCY_DESCRIPTOR.label;
    if (this.currentMode === MODE_CONVERTER) return this.currentUnitCategoryLabel();
    return this.currentModeLabel();
  }

  /** 侧边栏转换器分类选择：控制器先行，再切模式并让面板重同步 */
  private selectUnitCategory(key: string): void {
    if (this.unitController.category.key !== key) {
      this.unitController.selectCategory(key);
      this.unitCategory = this.unitController.category.key;
      this.unitSyncTick++;
    }
    this.enterMode(MODE_CONVERTER);
    this.persistUiState();
  }

  private enterMode(key: string): void {
    this.showSideBar = false;
    if (key === MODE_SETTINGS) {
      this.showSettings = true;
      return;
    }
    this.showSettings = false;
    this.currentMode = key;
    // 标准/科学切换时同步显示状态，使历史与记忆反映对应引擎（面板抽出后移除）
    if (key === MODE_STANDARD || key === MODE_SCIENTIFIC) {
      this.syncEngineState();
    }
    // 切换模式时收起所有临时浮层，避免切回科学模式时旧浮层状态残留导致重新弹出
    this.showTrigFlyout = false;
    this.showFuncFlyout = false;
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

  /** 快捷键路径：控制器变更后让已挂载的转换器面板重读快照 */
  private handleUnitKey(label: string, kind: string): void {
    this.unitController.handleKey(label, kind);
    this.unitSyncTick++;
  }

  /** 快捷键路径：货币面板重读快照 */
  private handleCurrencyKey(label: string, kind: string): void {
    this.currencyController.handleKey(label, kind);
    this.currencySyncTick++;
  }
}

