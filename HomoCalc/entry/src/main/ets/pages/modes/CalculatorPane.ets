import { CalculatorModeController } from '../../model/modes/CalculatorModeController';
import { HistoryEntry } from '../../model/HistoryEntry';
import { groupDecimalDigits } from '../../model/NumberDisplay';
import { MODE_SCIENTIFIC } from '../../model/ModeKeys';
import { StandardView } from '../StandardView';
import { ScientificView } from '../ScientificView';

/**
 * 标准/科学模式面板（阶段 3C-3）。
 *
 * 持有显示/表达式/历史/记忆的渲染镜像与科学键的视图偏好。
 * 标准与科学共用一个面板位置（同一 struct 实例会被复用），所以两个控制器
 * 都作为普通参数传入，按 @Prop mode 选择——不能用「传一个 controller + 切模式」，
 * 普通参数在实例复用后不会更新。mode 变化时 @Watch 重新同步。
 * 停靠历史面板在 Index，因此每次同步后把 history/memoryStack/hasMemory 上报给页面。
 */
@Component
export struct CalculatorPane {
  @Prop @Watch('onModeChanged') mode: string = '';
  @Prop isDocked: boolean = false;
  @Prop isUltraWide: boolean = false;
  @Prop compactMode: boolean = false;
  /** 外部（快捷键/历史面板操作）改动控制器后的重同步计数 */
  @Prop @Watch('onSyncTick') syncTick: number = 0;
  @Link isHistorySheetOpen: boolean;
  @Link sidePaneTab: string;
  standardController: CalculatorModeController = new CalculatorModeController(true);
  scientificController: CalculatorModeController = new CalculatorModeController(false);
  onSessionChanged: (history: HistoryEntry[], memoryStack: string[], hasMemory: boolean) => void =
    (_history: HistoryEntry[], _memoryStack: string[], _hasMemory: boolean) => {};

  @State display: string = '0';
  @State expression: string = '';
  @State history: HistoryEntry[] = [];
  @State memoryStack: string[] = [];
  @State hasMemory: boolean = false;
  @State isScientificNotation: boolean = false;
  @State angleMode: string = 'DEG';
  @State scientificShift: boolean = false;
  @State trigShift: boolean = false;
  @State trigHyp: boolean = false;
  @State showTrigFlyout: boolean = false;
  @State showFuncFlyout: boolean = false;

  private activeController(): CalculatorModeController {
    return this.mode === MODE_SCIENTIFIC ? this.scientificController : this.standardController;
  }

  aboutToAppear(): void {
    this.syncFromController();
  }

  private onModeChanged(): void {
    this.syncFromController();
  }

  private onSyncTick(): void {
    this.syncFromController();
  }

  /** 控制器快照 → 渲染镜像，并上报给停靠历史面板 */
  private syncFromController(): void {
    const snapshot = this.activeController().getSnapshot();
    this.display = snapshot.display;
    this.expression = snapshot.expression;
    this.history = snapshot.history;
    this.memoryStack = snapshot.memoryStack.map((v: number): string => groupDecimalDigits(v.toString()));
    this.hasMemory = snapshot.hasMemory;
    this.isScientificNotation = snapshot.scientificNotation;
    this.angleMode = this.activeController().getAngleMode();
    this.onSessionChanged(snapshot.history, this.memoryStack, snapshot.hasMemory);
  }

  private handleKey(label: string): void {
    this.activeController().handleKey(label, '');
    this.syncFromController();
  }

  private handleScientificRowKey(label: string, kind: string): void {
    // 选中科学函数后收起浮层（对齐原版：三角/函数下拉选择后立即关闭）
    this.showTrigFlyout = false;
    this.showFuncFlyout = false;
    this.activeController().handleKey(label, kind);
    this.syncFromController();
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

  private toggleAngleMode(): void {
    this.angleMode = this.activeController().cycleAngleMode();
  }

  private toggleScientificNotation(): void {
    this.activeController().toggleScientificNotation();
    this.syncFromController();
  }

  private memoryStore(): void {
    this.activeController().memoryStore();
    this.syncFromController();
  }

  private memoryAdd(): void {
    this.activeController().memoryAdd();
    this.syncFromController();
  }

  private memorySubtract(): void {
    this.activeController().memorySubtract();
    this.syncFromController();
  }

  private recallMemory(): void {
    this.activeController().memoryRecall();
    this.syncFromController();
  }

  private clearMemory(): void {
    this.activeController().memoryClear();
    this.syncFromController();
  }

  private clearHistory(): void {
    this.activeController().clearHistory();
    this.syncFromController();
  }

  private restoreHistoryItem(index: number): void {
    this.activeController().restoreHistoryItem(index);
    this.syncFromController();
  }

  private openMemoryPanel(): void {
    this.sidePaneTab = 'memory';
    if (!this.isDocked) {
      this.isHistorySheetOpen = true;
    }
  }

  build() {
    if (this.mode === MODE_SCIENTIFIC) {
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
        isHistorySheetOpen: $isHistorySheetOpen,
        sidePaneTab: $sidePaneTab,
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
        compactMode: this.compactMode,
        isHistorySheetOpen: $isHistorySheetOpen,
        sidePaneTab: $sidePaneTab,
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
}