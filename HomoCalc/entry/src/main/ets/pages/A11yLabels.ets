import { LanguageManager } from '../utils/LanguageManager';

export interface MemoryLabels {
  clear: string;
  recall: string;
  add: string;
  subtract: string;
  store: string;
  openPanel: string;
  empty: string;
}

// zh / en 双语键位 a11y 表。keyAccessibilityLabel(label) 签名不变：
// 内部按 LanguageManager.getCurrentLanguage() 选表；缺省回退 zh 表。
const STANDARD_KEY_LABELS_ZH: Map<string, string> = new Map<string, string>([
  ['%', '百分比'], ['CE', '清除当前输入'], ['C', '全部清除'], ['⌫', '退格'],
  ['1/x', '倒数'], ['x²', '平方'], ['x³', '立方'], ['√x', '平方根'], ['∛x', '立方根'],
  ['÷', '除以'], ['×', '乘以'], ['−', '减去'], ['+', '加上'], ['=', '等于'],
  ['±', '正负号切换'], ['.', '小数点'], ['(', '左括号'], [')', '右括号'],
  ['x!', '阶乘'], ['xʸ', 'x 的 y 次方'], ['ʸ√x', 'y 次根号 x'], ['mod', '取模'],
  ['abs', '绝对值'], ['floor', '向下取整'], ['ceil', '向上取整'], ['exp', '指数'],
  ['ln', '自然对数'], ['log', '常用对数'], ['logᵧ', '以 y 为底的对数'],
  ['10ˣ', '10 的 x 次方'], ['2ˣ', '2 的 x 次方'], ['eˣ', 'e 的 x 次方'],
  ['π', '圆周率'], ['e', '自然常数'], ['nPr', '排列'], ['nCr', '组合'],
  ['DEG', '角度模式'], ['RAD', '弧度模式'], ['GRAD', '梯度模式'],
  ['F-E', '科学记数法切换'], ['2nd', '第二功能'], ['⁻¹', '反函数'], ['hyp', '双曲函数'],
  ['DMS', '度分秒'], ['sin', '正弦'], ['cos', '余弦'], ['tan', '正切'],
  ['sec', '正割'], ['csc', '余割'], ['cot', '余切'],
  ['sinh', '双曲正弦'], ['cosh', '双曲余弦'], ['tanh', '双曲正切'],
  ['sech', '双曲正割'], ['csch', '双曲余割'], ['coth', '双曲余切']
]);

const STANDARD_KEY_LABELS_EN: Map<string, string> = new Map<string, string>([
  ['%', 'percent'], ['CE', 'Clear current entry'], ['C', 'Clear all'], ['⌫', 'Backspace'],
  ['1/x', 'reciprocal'], ['x²', 'squared'], ['x³', 'cubed'], ['√x', 'square root'], ['∛x', 'cube root'],
  ['÷', 'divided by'], ['×', 'multiplied by'], ['−', 'minus'], ['+', 'plus'], ['=', 'equals'],
  ['±', 'plus/minus toggle'], ['.', 'decimal point'], ['(', 'left parenthesis'], [')', 'right parenthesis'],
  ['x!', 'factorial'], ['xʸ', 'x to the power of y'], ['ʸ√x', 'y-th root of x'], ['mod', 'modulo'],
  ['abs', 'absolute value'], ['floor', 'floor'], ['ceil', 'ceiling'], ['exp', 'exponential'],
  ['ln', 'natural logarithm'], ['log', 'common logarithm'], ['logᵧ', 'logarithm base y'],
  ['10ˣ', '10 to the power x'], ['2ˣ', '2 to the power x'], ['eˣ', 'e to the power x'],
  ['π', 'pi'], ['e', "Euler's number"], ['nPr', 'permutation'], ['nCr', 'combination'],
  ['DEG', 'degrees mode'], ['RAD', 'radians mode'], ['GRAD', 'gradients mode'],
  ['F-E', 'toggle scientific notation'], ['2nd', 'second function'], ['⁻¹', 'inverse functions'], ['hyp', 'hyperbolic functions'],
  ['DMS', 'degrees minutes seconds'], ['sin', 'sine'], ['cos', 'cosine'], ['tan', 'tangent'],
  ['sec', 'secant'], ['csc', 'cosecant'], ['cot', 'cotangent'],
  ['sinh', 'hyperbolic sine'], ['cosh', 'hyperbolic cosine'], ['tanh', 'hyperbolic tangent'],
  ['sech', 'hyperbolic secant'], ['csch', 'hyperbolic cosecant'], ['coth', 'hyperbolic cotangent']
]);

export function keyAccessibilityLabel(label: string): string {
  const lang: string = LanguageManager.getInstance().getCurrentLanguage();
  const table = lang === 'en' ? STANDARD_KEY_LABELS_EN : STANDARD_KEY_LABELS_ZH;
  // 反函数键：'sin⁻¹' / 'sinh⁻¹' 由基础函数名 + 后缀拼出读名
  if (label.length > 2 && label.endsWith('⁻¹')) {
    const base: string = label.slice(0, label.length - 2);
    const baseLabel: string = table.get(base) || STANDARD_KEY_LABELS_ZH.get(base) || base;
    return lang === 'en' ? 'inverse ' + baseLabel : baseLabel + ' 的反函数';
  }
  return table.get(label) || STANDARD_KEY_LABELS_ZH.get(label) || label;
}

// 绘图键盘 / 程序员键盘的补充键位（标准键表之外的特殊令牌：变量、绘图专用键、
// 位运算与移位操作）。这两张表只被 graph/programmer 的键盘 builder 使用。
const EXTRA_KEY_LABELS_ZH: Map<string, string> = new Map<string, string>([
  ['2ⁿᵈ', '第二功能'], ['|x|', '绝对值'], ['x', '变量 x'], ['y', '变量 y'],
  ['√', '平方根'], ['(−)', '负号'], ['↵', '确认表达式'],
  ['³√', '立方根'], ['ˣ√', 'x 次根号'], ['logᵧx', '以 y 为底 x 的对数'],
  ['And', '按位与'], ['Or', '按位或'], ['Xor', '按位异或'], ['Not', '按位取反'],
  ['Nand', '按位与非'], ['Nor', '按位或非'],
  ['Lsh', '左移'], ['Rsh', '右移'], ['LshL', '逻辑左移'], ['RshL', '逻辑右移'],
  ['Rol', '循环左移'], ['Ror', '循环右移'], ['RolC', '带进位循环左移'], ['RorC', '带进位循环右移']
]);

const EXTRA_KEY_LABELS_EN: Map<string, string> = new Map<string, string>([
  ['2ⁿᵈ', 'second function'], ['|x|', 'absolute value'], ['x', 'variable x'], ['y', 'variable y'],
  ['√', 'square root'], ['(−)', 'negate'], ['↵', 'commit expression'],
  ['³√', 'cube root'], ['ˣ√', 'x-th root'], ['logᵧx', 'logarithm base y of x'],
  ['And', 'bitwise and'], ['Or', 'bitwise or'], ['Xor', 'bitwise exclusive or'], ['Not', 'bitwise not'],
  ['Nand', 'bitwise nand'], ['Nor', 'bitwise nor'],
  ['Lsh', 'shift left'], ['Rsh', 'shift right'], ['LshL', 'logical shift left'], ['RshL', 'logical shift right'],
  ['Rol', 'rotate left'], ['Ror', 'rotate right'], ['RolC', 'rotate left with carry'], ['RorC', 'rotate right with carry']
]);

function extraKeyLabel(label: string): string {
  const lang: string = LanguageManager.getInstance().getCurrentLanguage();
  const table = lang === 'en' ? EXTRA_KEY_LABELS_EN : EXTRA_KEY_LABELS_ZH;
  return table.get(label) || EXTRA_KEY_LABELS_ZH.get(label) || '';
}

/** 绘图键盘按键朗读文本：先查补充表，再落到标准键表，最后回退原标签 */
export function graphKeyAccessibilityLabel(label: string): string {
  const extra: string = extraKeyLabel(label);
  return extra.length > 0 ? extra : keyAccessibilityLabel(label);
}

/** 程序员键盘朗读文本：发送令牌优先（移位键显示的是图标字形），回退显示文本 */
export function programmerKeyAccessibilityLabel(send: string, display: string): string {
  const extra: string = extraKeyLabel(send);
  if (extra.length > 0) return extra;
  const standard: string = keyAccessibilityLabel(send);
  if (standard !== send) return standard;
  return display.length > 0 ? display : send;
}

const MEMORY_LABELS_ZH: Map<string, string> = new Map<string, string>([
  ['clear', '清除记忆'], ['recall', '读取记忆'], ['add', '加到记忆'],
  ['subtract', '从记忆减去'], ['store', '存入记忆'], ['openPanel', '打开记忆面板'],
  ['empty', '记忆为空']
]);
const MEMORY_LABELS_EN: Map<string, string> = new Map<string, string>([
  ['clear', 'Clear memory'], ['recall', 'Recall memory'], ['add', 'Add to memory'],
  ['subtract', 'Subtract from memory'], ['store', 'Store in memory'], ['openPanel', 'Open memory panel'],
  ['empty', 'Memory is empty']
]);

// 记忆键 a11y 文案：getter 每次访问时按当前语言解析，保持
// MEMORY_ACCESSIBILITY.clear 等既有调用形态不变（调用方无需修改）。
class MemoryAccessibilityText implements MemoryLabels {
  get clear(): string { return memoryLabel('clear'); }
  get recall(): string { return memoryLabel('recall'); }
  get add(): string { return memoryLabel('add'); }
  get subtract(): string { return memoryLabel('subtract'); }
  get store(): string { return memoryLabel('store'); }
  get openPanel(): string { return memoryLabel('openPanel'); }
  get empty(): string { return memoryLabel('empty'); }
}

function memoryLabel(field: string): string {
  const lang: string = LanguageManager.getInstance().getCurrentLanguage();
  const table = lang === 'en' ? MEMORY_LABELS_EN : MEMORY_LABELS_ZH;
  return table.get(field) || MEMORY_LABELS_ZH.get(field) || field;
}

export const MEMORY_ACCESSIBILITY: MemoryLabels = new MemoryAccessibilityText();
