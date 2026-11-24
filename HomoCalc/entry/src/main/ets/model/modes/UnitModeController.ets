import { UnitConverterEngine, UnitCategory, UnitSnapshot } from '../UnitConverterEngine';

/**
 * 单位转换模式控制器：持有 UnitConverterEngine，
 * 负责按键语义、分类/单位选择与当前侧切换。Index 只投影快照。
 *
 * ArkTS 是名义类型（不支持结构类型），所以按键语义在单位/货币两个控制器里
 * 各自实现一份；差别只有 ± 的门禁（单位按类别 allowNegative，货币恒可）。
 */
export class UnitModeController {
  private engine: UnitConverterEngine = new UnitConverterEngine();

  handleKey(label: string, kind: string): void {
    if (label === '⌫') {
      this.engine.backspace();
      return;
    }
    if (label === 'C' || label === 'CE') {
      this.engine.clearInput();
      return;
    }
    if (label === '±') {
      if (this.engine.canNegate()) {
        this.engine.negate();
      }
      return;
    }
    if (kind === 'number') {
      this.engine.pressDigit(label);
    }
  }

  selectCategory(key: string): void {
    this.engine.selectCategory(key);
  }

  selectFromUnit(key: string): void {
    this.engine.selectFromUnit(key);
  }

  selectToUnit(key: string): void {
    this.engine.selectToUnit(key);
  }

  setActiveSide(side: string): void {
    this.engine.setActiveSide(side);
  }

  get category(): UnitCategory {
    return this.engine.category;
  }

  getSnapshot(): UnitSnapshot {
    return this.engine.getSnapshot();
  }
}
