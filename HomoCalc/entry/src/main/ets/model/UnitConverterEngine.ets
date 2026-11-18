export interface UnitCategory {
  key: string;
  label: string;
  icon: Resource;
  allowNegative: boolean;
  units: UnitDefinition[];
}

export interface UnitDefinition {
  key: string;
  label: string;
  // factor to base unit: value_in_base = value_in_unit * factor
  factor: number;
  // affine offset applied after scaling: value_in_base = value_in_unit * factor + offset
  offset: number;
}

function unit(key: string, label: string, factor: number, offset: number = 0): UnitDefinition {
  return { key, label, factor, offset };
}

const lengthUnits: UnitDefinition[] = [
  unit('nm', '纳米', 1e-9),
  unit('um', '微米', 1e-6),
  unit('mm', '毫米', 0.001),
  unit('cm', '厘米', 0.01),
  unit('m', '米', 1),
  unit('km', '千米', 1000),
  unit('in', '英寸', 0.0254),
  unit('ft', '英尺', 0.3048),
  unit('yd', '码', 0.9144),
  unit('mi', '英里', 1609.344),
  unit('nmi', '海里', 1852),
];

const areaUnits: UnitDefinition[] = [
  unit('mm2', '平方毫米', 1e-6),
  unit('cm2', '平方厘米', 1e-4),
  unit('m2', '平方米', 1),
  unit('ha', '公顷', 10000),
  unit('km2', '平方千米', 1e6),
  unit('in2', '平方英寸', 0.00064516),
  unit('ft2', '平方英尺', 0.09290304),
  unit('yd2', '平方码', 0.83612736),
  unit('acre', '英亩', 4046.8564224),
  unit('mi2', '平方英里', 2589988.110336),
];

const volumeUnits: UnitDefinition[] = [
  unit('ml', '毫升', 1e-6),
  unit('l', '升', 0.001),
  unit('m3', '立方米', 1),
  unit('tsp', '茶匙', 4.92892159375e-6),
  unit('tbsp', '汤匙', 1.478676478125e-5),
  unit('floz', '液量盎司', 2.95735295625e-5),
  unit('cup', '杯', 2.365882365e-4),
  unit('pt', '品脱', 4.73176473e-4),
  unit('qt', '夸脱', 9.46352946e-4),
  unit('gal', '加仑', 0.003785411784),
  unit('in3', '立方英寸', 1.6387064e-5),
  unit('ft3', '立方英尺', 0.028316846592),
];

const weightUnits: UnitDefinition[] = [
  unit('mg', '毫克', 1e-6),
  unit('g', '克', 0.001),
  unit('kg', '千克', 1),
  unit('t', '吨', 1000),
  unit('oz', '盎司', 0.028349523125),
  unit('lb', '磅', 0.45359237),
  unit('st', '英石', 6.35029318),
  unit('ton', '短吨', 907.18474),
];

const temperatureUnits: UnitDefinition[] = [
  unit('c', '摄氏度', 1, 0),
  unit('f', '华氏度', 0.5555555555555556, -17.77777777777778),
  unit('k', '开尔文', 1, -273.15),
];

const energyUnits: UnitDefinition[] = [
  unit('j', '焦耳', 1),
  unit('kj', '千焦', 1000),
  unit('cal', '卡路里', 4.184),
  unit('kcal', '千卡', 4184),
  unit('wh', '瓦时', 3600),
  unit('kwh', '千瓦时', 3.6e6),
  unit('btu', '英热单位', 1055.05585262),
];

const speedUnits: UnitDefinition[] = [
  unit('mps', '米/秒', 1),
  unit('kph', '千米/时', 0.2777777777777778),
  unit('mph', '英里/时', 0.44704),
  unit('knot', '节', 0.5144444444444445),
  unit('fts', '英尺/秒', 0.3048),
];

const powerUnits: UnitDefinition[] = [
  unit('w', '瓦', 1),
  unit('kw', '千瓦', 1000),
  unit('mw', '兆瓦', 1e6),
  unit('hp', '马力', 745.6998715822702),
];

const timeUnits: UnitDefinition[] = [
  unit('ns', '纳秒', 1e-9),
  unit('us', '微秒', 1e-6),
  unit('ms', '毫秒', 0.001),
  unit('s', '秒', 1),
  unit('min', '分钟', 60),
  unit('h', '小时', 3600),
  unit('d', '天', 86400),
  unit('week', '周', 604800),
];

const dataUnits: UnitDefinition[] = [
  unit('bit', '位', 1),
  unit('byte', '字节', 8),
  unit('kb', '千位', 1000),
  unit('kib', '千字节', 1024 * 8),
  unit('mb', '兆位', 1e6),
  unit('mib', '兆字节', 1048576 * 8),
  unit('gb', '吉位', 1e9),
  unit('gib', '吉字节', 1073741824 * 8),
];

const pressureUnits: UnitDefinition[] = [
  unit('pa', '帕斯卡', 1),
  unit('kpa', '千帕', 1000),
  unit('bar', '巴', 100000),
  unit('atm', '标准大气压', 101325),
  unit('psi', '磅力/平方英寸', 6894.757293168),
  unit('torr', '托', 133.32236842105263),
];

const angleUnits: UnitDefinition[] = [
  unit('deg', '度', 1),
  unit('rad', '弧度', 57.29577951308232),
  unit('grad', '梯度', 0.9),
];

export const UNIT_CATEGORIES: UnitCategory[] = [
  { key: 'volume', label: '体积', icon: $r('sys.symbol.search_things'), allowNegative: false, units: volumeUnits },
  { key: 'length', label: '长度', icon: $r('sys.symbol.ruler'), allowNegative: false, units: lengthUnits },
  { key: 'weight', label: '重量', icon: $r('sys.symbol.weight_unit'), allowNegative: false, units: weightUnits },
  { key: 'temperature', label: '温度', icon: $r('sys.symbol.thermometer'), allowNegative: true, units: temperatureUnits },
  { key: 'energy', label: '能量', icon: $r('sys.symbol.flame'), allowNegative: false, units: energyUnits },
  { key: 'area', label: '面积', icon: $r('sys.symbol.grid'), allowNegative: false, units: areaUnits },
  { key: 'speed', label: '速度', icon: $r('sys.symbol.figure_run_1'), allowNegative: false, units: speedUnits },
  { key: 'time', label: '时间', icon: $r('sys.symbol.clock'), allowNegative: false, units: timeUnits },
  { key: 'power', label: '功率', icon: $r('sys.symbol.bolt'), allowNegative: true, units: powerUnits },
  { key: 'data', label: '数据', icon: $r('sys.symbol.externaldrive'), allowNegative: false, units: dataUnits },
  { key: 'pressure', label: '压力', icon: $r('sys.symbol.gauge_with_dots_needle_33percent'), allowNegative: false, units: pressureUnits },
  { key: 'angle', label: '角度', icon: $r('sys.symbol.triangleshape'), allowNegative: true, units: angleUnits },
];

export interface UnitSnapshot {
  category: string;
  fromUnit: string;
  toUnit: string;
  input: string;
  output: string;
}

export class UnitConverterEngine {
  private categoryValue: UnitCategory = UNIT_CATEGORIES[1];
  private fromUnitValue: UnitDefinition = lengthUnits[4];
  private toUnitValue: UnitDefinition = lengthUnits[6];
  private inputValue: string = '0';
  private outputValue: string = '0';
  private activeSideValue: string = 'from';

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
    return this.inputValue;
  }

  get output(): string {
    return this.outputValue;
  }

  getSnapshot(): UnitSnapshot {
    return {
      category: this.categoryValue.label,
      fromUnit: this.fromUnitValue.label,
      toUnit: this.toUnitValue.label,
      input: this.inputValue,
      output: this.outputValue,
    };
  }

  selectCategory(key: string): void {
    const found = UNIT_CATEGORIES.find((c) => c.key === key);
    if (!found) return;
    this.categoryValue = found;
    this.fromUnitValue = found.units[Math.floor(found.units.length / 2)];
    this.toUnitValue = found.units[Math.min(found.units.length - 1, Math.floor(found.units.length / 2) + 1)];
    this.inputValue = '0';
    this.convert();
  }

  selectFromUnit(key: string): void {
    const found = this.categoryValue.units.find((u) => u.key === key);
    if (!found) return;
    this.fromUnitValue = found;
    this.convert();
  }

  selectToUnit(key: string): void {
    const found = this.categoryValue.units.find((u) => u.key === key);
    if (!found) return;
    this.toUnitValue = found;
    this.convert();
  }

  pressDigit(digit: string): void {
    if (this.activeSideValue === 'to') {
      // 编辑 to 值，反向换算 from
      if (this.outputValue === '0') {
        this.outputValue = digit === '.' ? '0.' : digit;
      } else {
        if (digit === '.' && this.outputValue.includes('.')) return;
        this.outputValue += digit;
      }
      this.convertBack();
    } else {
      if (this.inputValue === '0') {
        this.inputValue = digit === '.' ? '0.' : digit;
      } else {
        if (digit === '.' && this.inputValue.includes('.')) return;
        this.inputValue += digit;
      }
      this.convert();
    }
  }

  backspace(): void {
    if (this.activeSideValue === 'to') {
      if (this.outputValue.length <= 1) {
        this.outputValue = '0';
      } else {
        this.outputValue = this.outputValue.slice(0, -1);
        if (this.outputValue === '-') this.outputValue = '0';
      }
      this.convertBack();
    } else {
      if (this.inputValue.length <= 1) {
        this.inputValue = '0';
      } else {
        this.inputValue = this.inputValue.slice(0, -1);
        if (this.inputValue === '-') this.inputValue = '0';
      }
      this.convert();
    }
  }

  clearInput(): void {
    this.inputValue = '0';
    this.outputValue = '0';
  }

  negate(): void {
    if (this.activeSideValue === 'to') {
      if (this.outputValue === '0') return;
      if (this.outputValue.startsWith('-')) {
        this.outputValue = this.outputValue.slice(1);
      } else {
        this.outputValue = '-' + this.outputValue;
      }
      this.convertBack();
    } else {
      if (this.inputValue === '0') return;
      if (this.inputValue.startsWith('-')) {
        this.inputValue = this.inputValue.slice(1);
      } else {
        this.inputValue = '-' + this.inputValue;
      }
      this.convert();
    }
  }

  private convert(): void {
    const value = Number(this.inputValue);
    if (isNaN(value)) {
      this.outputValue = '无效输入';
      return;
    }
    const inBase = value * this.fromUnitValue.factor + this.fromUnitValue.offset;
    const result = (inBase - this.toUnitValue.offset) / this.toUnitValue.factor;
    if (!isFinite(result)) {
      this.outputValue = '无效输入';
      return;
    }
    this.outputValue = this.format(result);
  }

  private convertBack(): void {
    const value = Number(this.outputValue);
    if (isNaN(value)) {
      this.inputValue = '无效输入';
      return;
    }
    const inBase = value * this.toUnitValue.factor + this.toUnitValue.offset;
    const result = (inBase - this.fromUnitValue.offset) / this.fromUnitValue.factor;
    if (!isFinite(result)) {
      this.inputValue = '无效输入';
      return;
    }
    this.inputValue = this.format(result);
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
