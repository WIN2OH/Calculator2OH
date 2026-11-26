import { InputBuffer, NegateGate } from './InputBuffer';

export interface UnitCategory {
  key: string;
  icon: Resource;
  allowNegative: boolean;
  units: UnitDefinition[];
}

export interface UnitDefinition {
  key: string;
  // factor to base unit: value_in_base = value_in_unit * factor
  factor: number;
  // affine offset applied after scaling: value_in_base = value_in_unit * factor + offset
  offset: number;
  // 趣味单位（whimsical）：仅用于「约等于」补充结果行展示，不出现在单位选择器
  whim?: boolean;
}

function unit(key: string, factor: number, offset: number = 0, whim: boolean = false): UnitDefinition {
  return { key, factor, offset, whim };
}

const lengthUnits: UnitDefinition[] = [
  unit('nm', 1e-9),
  unit('um', 1e-6),
  unit('mm', 0.001),
  unit('cm', 0.01),
  unit('m', 1),
  unit('km', 1000),
  unit('in', 0.0254),
  unit('ft', 0.3048),
  unit('yd', 0.9144),
  unit('mi', 1609.344),
  unit('nmi', 1852),
  unit('paperclip', 0.035052, 0, true),
  unit('hand', 0.18669, 0, true),
  unit('jumbojet', 76, 0, true)
];

const areaUnits: UnitDefinition[] = [
  unit('mm2', 1e-6),
  unit('cm2', 1e-4),
  unit('m2', 1),
  unit('ha', 10000),
  unit('km2', 1e6),
  unit('in2', 0.00064516),
  unit('ft2', 0.09290304),
  unit('yd2', 0.83612736),
  unit('acre', 4046.8564224),
  unit('mi2', 2589988.110336),
  unit('hand2', 0.012516104, 0, true),
  unit('sheet', 0.06032246, 0, true),
  unit('soccerfield', 10869.66, 0, true),
  unit('castle', 100000, 0, true)
];

const volumeUnits: UnitDefinition[] = [
  unit('ml', 1e-6),
  unit('l', 0.001),
  unit('m3', 1),
  unit('tsp', 4.92892159375e-6),
  unit('tbsp', 1.478676478125e-5),
  unit('floz', 2.95735295625e-5),
  unit('cup', 2.365882365e-4),
  unit('pt', 4.73176473e-4),
  unit('qt', 9.46352946e-4),
  unit('gal', 0.003785411784),
  unit('in3', 1.6387064e-5),
  unit('ft3', 0.028316846592),
  unit('coffeecup', 2.365882e-4, 0, true),
  unit('bathtub', 0.3785412, 0, true),
  unit('pool', 3750, 0, true)
];

const weightUnits: UnitDefinition[] = [
  unit('mg', 1e-6),
  unit('g', 0.001),
  unit('kg', 1),
  unit('t', 1000),
  unit('oz', 0.028349523125),
  unit('lb', 0.45359237),
  unit('st', 6.35029318),
  unit('ton', 907.18474),
  unit('snowflake', 2e-6, 0, true),
  unit('soccerball', 0.4325, 0, true),
  unit('elephant', 4000, 0, true),
  unit('whale', 90000, 0, true)
];

const temperatureUnits: UnitDefinition[] = [
  unit('c', 1, 0),
  unit('f', 0.5555555555555556, -17.77777777777778),
  unit('k', 1, -273.15),
];

const energyUnits: UnitDefinition[] = [
  unit('j', 1),
  unit('kj', 1000),
  unit('cal', 4.184),
  unit('kcal', 4184),
  unit('wh', 3600),
  unit('kwh', 3.6e6),
  unit('btu', 1055.05585262),
  unit('battery', 9000, 0, true),
  unit('banana', 439614, 0, true),
  unit('cake', 1046700, 0, true)
];

const speedUnits: UnitDefinition[] = [
  unit('mps', 1),
  unit('kph', 0.2777777777777778),
  unit('mph', 0.44704),
  unit('knot', 0.5144444444444445),
  unit('fts', 0.3048),
  unit('turtle', 0.0894, 0, true),
  unit('horse', 20.115, 0, true),
  unit('jet', 245.85, 0, true)
];

const powerUnits: UnitDefinition[] = [
  unit('w', 1),
  unit('kw', 1000),
  unit('mw', 1e6),
  unit('hp', 745.6998715822702),
  unit('lightbulb', 60, 0, true),
  unit('horsepower2', 745.7, 0, true),
  unit('trainengine', 2982799.486329081, 0, true)
];

const timeUnits: UnitDefinition[] = [
  unit('ns', 1e-9),
  unit('us', 1e-6),
  unit('ms', 0.001),
  unit('s', 1),
  unit('min', 60),
  unit('h', 3600),
  unit('d', 86400),
  unit('week', 604800),
];

const dataUnits: UnitDefinition[] = [
  unit('bit', 1),
  unit('byte', 8),
  unit('kb', 1000),
  unit('kib', 1024 * 8),
  unit('mb', 1e6),
  unit('mib', 1048576 * 8),
  unit('gb', 1e9),
  unit('gib', 1073741824 * 8),
  unit('floppy', 1.47456e6 * 8, 0, true),
  unit('cd', 700e6 * 8, 0, true),
  unit('dvd', 4700e6 * 8, 0, true)
];

const pressureUnits: UnitDefinition[] = [
  unit('pa', 1),
  unit('kpa', 1000),
  unit('bar', 100000),
  unit('atm', 101325),
  unit('psi', 6894.757293168),
  unit('torr', 133.32236842105263),
];

const angleUnits: UnitDefinition[] = [
  unit('deg', 1),
  unit('rad', 57.29577951308232),
  unit('grad', 0.9),
];

export const UNIT_CATEGORIES: UnitCategory[] = [
  { key: 'volume', icon: $r('sys.symbol.search_things'), allowNegative: false, units: volumeUnits },
  { key: 'length', icon: $r('sys.symbol.ruler'), allowNegative: false, units: lengthUnits },
  { key: 'weight', icon: $r('sys.symbol.weight_unit'), allowNegative: false, units: weightUnits },
  { key: 'temperature', icon: $r('sys.symbol.thermometer'), allowNegative: true, units: temperatureUnits },
  { key: 'energy', icon: $r('sys.symbol.flame'), allowNegative: false, units: energyUnits },
  { key: 'area', icon: $r('sys.symbol.grid'), allowNegative: false, units: areaUnits },
  { key: 'speed', icon: $r('sys.symbol.figure_run_1'), allowNegative: false, units: speedUnits },
  { key: 'time', icon: $r('sys.symbol.clock'), allowNegative: false, units: timeUnits },
  { key: 'power', icon: $r('sys.symbol.bolt'), allowNegative: true, units: powerUnits },
  { key: 'data', icon: $r('sys.symbol.externaldrive'), allowNegative: false, units: dataUnits },
  { key: 'pressure', icon: $r('sys.symbol.gauge_with_dots_needle_33percent'), allowNegative: false, units: pressureUnits },
  { key: 'angle', icon: $r('sys.symbol.triangleshape'), allowNegative: true, units: angleUnits },
];

export interface UnitSuggestion {
  key: string;
  value: string;
  /** 排序用：未取整换算值的 log10 量级（不进入显示） */
  magnitude: number;
}

export interface UnitSnapshot {
  categoryKey: string;
  fromKey: string;
  toKey: string;
  input: string;
  output: string;
  /** 当前正在编辑的一侧：'from'（上方）或 'to'（下方） */
  activeSide: string;
  suggested: UnitSuggestion[];
}

export class UnitConverterEngine implements NegateGate {
  private categoryValue: UnitCategory = UNIT_CATEGORIES[1];
  private fromUnitValue: UnitDefinition = lengthUnits[4];
  private toUnitValue: UnitDefinition = lengthUnits[6];
  private inputBuffer: InputBuffer;
  private outputValue: string = '0';
  private activeSideValue: string = 'from';

  constructor() {
    this.inputBuffer = new InputBuffer(this);
  }

  canNegate(): boolean {
    // from 侧 ± 仅在类别允许负数时可用（to 侧编辑不经过缓冲，无此门槛）
    return this.categoryValue.allowNegative;
  }

  setActiveSide(side: string): void {
    this.activeSideValue = side;
  }

  get activeSide(): string {
    return this.activeSideValue;
  }

  get category(): UnitCategory {
    return this.categoryValue;
  }

  get fromUnit(): UnitDefinition {
    return this.fromUnitValue;
  }

  get toUnit(): UnitDefinition {
    return this.toUnitValue;
  }

  get input(): string {
    return this.inputBuffer.value;
  }

  get output(): string {
    return this.outputValue;
  }

  getSnapshot(): UnitSnapshot {
    return {
      categoryKey: this.categoryValue.key,
      fromKey: this.fromUnitValue.key,
      toKey: this.toUnitValue.key,
      input: this.inputBuffer.value,
      output: this.outputValue,
      activeSide: this.activeSideValue,
      suggested: this.buildSuggested()
    };
  }

  /**
   * 「约等于」补充结果（移植 UnitConverter::CalculateSuggested）：
   * 以当前活跃输入侧的数值为源（活跃侧决定换算方向），除源/目标单位外逐个换算，
   * 按 |log10| 距离排序（贴近当前值数量级的在前），
   * 数值按视口量级取 2/1/0 位小数并去尾零，四舍五入为 0 且类别不支持负数时跳过；
   * 趣味（whim）单位单独排序后取第一个追加在末尾。
   */
  private buildSuggested(): UnitSuggestion[] {
    const activeIsTo: boolean = this.activeSideValue === 'to';
    const sourceUnit: UnitDefinition = activeIsTo ? this.toUnitValue : this.fromUnitValue;
    const value = Number(activeIsTo ? this.outputValue : this.inputBuffer.value);
    const result: UnitSuggestion[] = [];
    if (isNaN(value) || !isFinite(value)) return result;
    const fromBase = value * sourceUnit.factor + sourceUnit.offset;
    const normal: UnitSuggestion[] = [];
    const whimsical: UnitSuggestion[] = [];
    this.categoryValue.units.forEach((u: UnitDefinition) => {
      if (u === this.fromUnitValue || u === this.toUnitValue) return;
      const converted = (fromBase - u.offset) / u.factor;
      if (!isFinite(converted) || converted === 0) return;
      const abs = Math.abs(converted);
      let decimals = 0;
      if (abs < 100) decimals = 2;
      else if (abs < 1000) decimals = 1;
      let text = converted.toFixed(decimals);
      if (text.includes('.')) {
        text = text.replace(/0+$/, '').replace(/\.$/, '');
      }
      if (parseFloat(text) === 0 && !this.categoryValue.allowNegative) return;
      const entry: UnitSuggestion = { key: u.key, value: text, magnitude: Math.log10(abs) };
      if (u.whim === true) {
        whimsical.push(entry);
      } else {
        normal.push(entry);
      }
    });
    const byCloseness = (a: UnitSuggestion, b: UnitSuggestion): number => {
      if (Math.abs(a.magnitude - b.magnitude) < 1e-12) {
        return b.magnitude - a.magnitude;
      }
      return Math.abs(a.magnitude) - Math.abs(b.magnitude);
    };
    normal.sort(byCloseness);
    whimsical.sort(byCloseness);
    normal.forEach((e: UnitSuggestion) => result.push(e));
    if (whimsical.length > 0) {
      result.push(whimsical[0]);
    }
    return result;
  }

  selectCategory(key: string): void {
    const found = UNIT_CATEGORIES.find((c) => c.key === key);
    if (!found) return;
    this.categoryValue = found;
    this.fromUnitValue = found.units[Math.floor(found.units.length / 2)];
    this.toUnitValue = found.units[Math.min(found.units.length - 1, Math.floor(found.units.length / 2) + 1)];
    this.inputBuffer.clear();
    this.convert();
  }

  selectFromUnit(key: string): void {
    const found = this.categoryValue.units.find((u) => u.key === key);
    if (!found) return;
    this.fromUnitValue = found;
    // 与 Windows 一致：换单位不改变当前活跃输入侧的数值，只重算另一侧。
    // 底部激活时 from（上方）是结果侧，改它要反算回上方；否则保持上方、正算下方。
    this.recalculateFromActiveSide();
  }

  selectToUnit(key: string): void {
    const found = this.categoryValue.units.find((u) => u.key === key);
    if (!found) return;
    this.toUnitValue = found;
    this.recalculateFromActiveSide();
  }

  /** 按活跃输入侧重算：active='to' 时以底部值为源反算，否则以顶部值为源正算 */
  private recalculateFromActiveSide(): void {
    if (this.activeSideValue === 'to') {
      this.convertBack();
    } else {
      this.convert();
    }
  }

  pressDigit(digit: string): void {
    if (this.activeSideValue === 'to') {
      // 编辑 to 值，反向换算 from
      this.applyToSideEdit(digit);
    } else {
      this.inputBuffer.pressDigit(digit);
      this.convert();
    }
  }

  /** to 侧编辑：以 output 为被编辑串按同一套规则变更，再反向换算写回 from */
  private applyToSideEdit(action: string): void {
    let next = this.outputValue;
    if (action === 'backspace') {
      if (next.length <= 1) {
        next = '0';
      } else {
        next = next.slice(0, -1);
        if (next === '-') next = '0';
      }
    } else if (action === 'negate') {
      if (next === '0') return;
      next = next.startsWith('-') ? next.slice(1) : '-' + next;
    } else {
      // 数字输入
      if (next === '0') {
        next = action === '.' ? '0.' : action;
      } else {
        if (action === '.' && next.includes('.')) return;
        next += action;
      }
    }
    this.outputValue = next;
    this.convertBack();
  }

  backspace(): void {
    if (this.activeSideValue === 'to') {
      this.applyToSideEdit('backspace');
    } else {
      this.inputBuffer.backspace();
      this.convert();
    }
  }

  clearInput(): void {
    this.inputBuffer.clear();
    this.outputValue = '0';
  }

  negate(): void {
    if (this.activeSideValue === 'to') {
      this.applyToSideEdit('negate');
    } else {
      this.inputBuffer.negate();
      this.convert();
    }
  }

  private convert(): void {
    const value = Number(this.inputBuffer.value);
    if (isNaN(value)) {
      this.outputValue = 'ERR_INVALID_INPUT';
      return;
    }
    const inBase = value * this.fromUnitValue.factor + this.fromUnitValue.offset;
    const result = (inBase - this.toUnitValue.offset) / this.toUnitValue.factor;
    if (!isFinite(result)) {
      this.outputValue = 'ERR_INVALID_INPUT';
      return;
    }
    this.outputValue = this.format(result);
  }

  private convertBack(): void {
    const value = Number(this.outputValue);
    if (isNaN(value)) {
      this.inputBuffer.set('ERR_INVALID_INPUT');
      return;
    }
    const inBase = value * this.toUnitValue.factor + this.toUnitValue.offset;
    const result = (inBase - this.fromUnitValue.offset) / this.fromUnitValue.factor;
    if (!isFinite(result)) {
      this.inputBuffer.set('ERR_INVALID_INPUT');
      return;
    }
    this.inputBuffer.set(this.format(result));
  }

  private format(value: number): string {
    if (value === 0) return '0';
    const abs = Math.abs(value);
    if (abs < 1e-10 || abs >= 1e16) return value.toExponential(6);
    const rounded = Math.round(value * 1e10) / 1e10;
    return rounded.toString();
  }

  convertDirect(value: number, fromKey: string, toKey: string, categoryKey: string): number {
    const category = UNIT_CATEGORIES.find((c) => c.key === categoryKey);
    if (!category) return NaN;
    const from = category.units.find((u) => u.key === fromKey);
    const to = category.units.find((u) => u.key === toKey);
    if (!from || !to) return NaN;
    const inBase = value * from.factor + from.offset;
    return (inBase - to.offset) / to.factor;
  }
}
