import { ProgrammerModeController } from '../../model/modes/ProgrammerModeController';
import { HistoryEntry } from '../../model/HistoryEntry';
import { ProgrammerView } from '../ProgrammerView';

/**
 * 程序员模式面板（阶段 3C-3）：持有显示/表达式/进制/位面板/历史/记忆的渲染镜像。
 * 控制器由 Index 传入，挂载与 syncTick 变化时按快照恢复；停靠历史面板数据上报给页面。
 */
@Component
export struct ProgrammerPane {
  @Prop isDocked: boolean = false;
  /** 外部（快捷键/历史面板操作）改动控制器后的重同步计数 */
  @Prop @Watch('onSyncTick') syncTick: number = 0;
  @Link isHistorySheetOpen: boolean;
  @Link sidePaneTab: string;
  controller: ProgrammerModeController = new ProgrammerModeController();
  onSessionChanged: (history: HistoryEntry[], memoryStack: string[], hasMemory: boolean) => void =
    (_history: HistoryEntry[], _memoryStack: string[], _hasMemory: boolean) => {};

  @State progDisplay: string = '0';
  @State progExpression: string = '';
  @State progHistory: HistoryEntry[] = [];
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

  aboutToAppear(): void {
    this.syncFromController();
  }

  private onSyncTick(): void {
    this.syncFromController();
  }

  private syncFromController(): void {
    const snapshot = this.controller.getSnapshot();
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
    this.onSessionChanged(snapshot.history, snapshot.memoryStack, snapshot.hasMemory);
  }

  private handleKey(label: string, kind: string): void {
    this.controller.handleKey(label, kind);
    this.syncFromController();
  }

  private setRadix(radix: number): void {
    this.controller.setRadix(radix);
    this.syncFromController();
  }

  private setBitWidth(width: number): void {
    this.controller.setBitWidth(width);
    this.syncFromController();
  }

  private toggleBit(bitIndex: number): void {
    this.controller.toggleBit(bitIndex);
    this.syncFromController();
  }

  private memoryStore(): void {
    this.controller.memoryStore();
    this.syncFromController();
  }

  private memoryAdd(): void {
    this.controller.memoryAdd();
    this.syncFromController();
  }

  private memorySubtract(): void {
    this.controller.memorySubtract();
    this.syncFromController();
  }

  private recallMemory(): void {
    this.controller.memoryRecall();
    this.syncFromController();
  }

  private clearMemory(): void {
    this.controller.memoryClear();
    this.syncFromController();
  }

  private clearHistory(): void {
    this.controller.clearHistory();
    this.syncFromController();
  }

  private restoreHistoryItem(index: number): void {
    this.controller.restoreHistoryItem(index);
    this.syncFromController();
  }

  private openMemoryPanel(): void {
    this.sidePaneTab = 'memory';
    if (!this.isDocked) {
      this.isHistorySheetOpen = true;
    }
  }

  build() {
    ProgrammerView({
      progDisplay: this.progDisplay,
      progExpression: this.progExpression,
      progRadix: this.progRadix,
      progBitWidth: this.progBitWidth,
      progHexEnabled: this.progHexEnabled,
      progBits: this.progBits,
      onKey: (label: string, kind: string) => this.handleKey(label, kind),
      onSetRadix: (radix: number) => this.setRadix(radix),
      onSetBitWidth: (width: number) => this.setBitWidth(width),
      onToggleBit: (bitPos: number) => this.toggleBit(bitPos),
      progHexValue: this.progHexValue,
      progDecValue: this.progDecValue,
      progOctValue: this.progOctValue,
      progBinValue: this.progBinValue,
      progHistory: this.progHistory,
      progMemoryStack: this.progMemoryStack,
      hasMemory: this.progHasMemory,
      isDocked: this.isDocked,
      isHistorySheetOpen: $isHistorySheetOpen,
      sidePaneTab: $sidePaneTab,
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