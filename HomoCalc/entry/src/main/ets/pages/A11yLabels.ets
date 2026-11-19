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
  return table.get(label) || STANDARD_KEY_LABELS_ZH.get(label) || label;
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
