import { UnitSuggestion } from '../../model/UnitConverterEngine';
import { UnitModeController } from '../../model/modes/UnitModeController';
import { ConverterView } from '../ConverterView';

/**
 * 转换器模式面板（阶段 3C-2）。
 *
 * 持有单位转换的渲染镜像 @State；控制器（引擎）由 Index 传入并在
 * aboutToAppear / syncTick 变化时重读快照，所以切走再切回不会丢输入。
 * 侧边栏分类选中与快捷键输入都经控制器 + syncTick 进来。
 */
@Component
export struct UnitPane {
  @Prop isDocked: boolean = false;
  /** 外部（快捷键/侧边栏分类）改动控制器后的重同步计数 */
  @Prop @Watch('onSyncTick') syncTick: number = 0;
  controller: UnitModeController = new UnitModeController();

  @State unitCategory: string = 'length';
  @State unitFrom: string = 'm';
  @State unitTo: string = 'ft';
  @State unitInput: string = '0';
  @State unitOutput: string = '0';
  @State unitSuggested: UnitSuggestion[] = [];
  @State showUnitFromPicker: boolean = false;
  @State showUnitToPicker: boolean = false;
  @State unitActiveSide: string = 'from';

  aboutToAppear(): void {
    this.syncFromController();
  }

  private onSyncTick(): void {
    this.syncFromController();
  }

  /** 控制器快照 → 渲染镜像（引擎/控制器保存会话状态，面板只负责显示） */
  private syncFromController(): void {
    const snapshot = this.controller.getSnapshot();
    this.unitCategory = snapshot.categoryKey;
    this.unitFrom = snapshot.fromKey;
    this.unitTo = snapshot.toKey;
    this.unitInput = snapshot.input;
    this.unitOutput = snapshot.output;
    this.unitSuggested = snapshot.suggested;
    // 活跃输入侧也属于会话状态：切走再回来要保持粗体侧与换算方向一致
    this.unitActiveSide = snapshot.activeSide;
  }

  private handleKey(label: string, kind: string): void {
    this.controller.handleKey(label, kind);
    this.syncFromController();
  }

  build() {
    ConverterView({
      unitCategory: this.unitCategory,
      allowNegative: this.controller.category.allowNegative,
      unitFrom: this.unitFrom,
      unitTo: this.unitTo,
      unitInput: this.unitInput,
      unitOutput: this.unitOutput,
      unitSuggested: this.unitSuggested,
      showUnitFromPicker: this.showUnitFromPicker,
      showUnitToPicker: this.showUnitToPicker,
      activeSide: this.unitActiveSide,
      isDocked: this.isDocked,
      onUnitKey: (label: string, kind: string) => this.handleKey(label, kind),
      onSetUnitFrom: (key: string) => {
        this.controller.selectFromUnit(key);
        this.syncFromController();
        this.showUnitFromPicker = false;
      },
      onSetUnitTo: (key: string) => {
        this.controller.selectToUnit(key);
        this.syncFromController();
        this.showUnitToPicker = false;
      },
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
        this.controller.setActiveSide(side);
        this.syncFromController();
      }
    })
  }
}