/**
 * 绘图键盘的标签表与 token 映射。
 *
 * 从 GraphingView 迁出（阶段 2 第二批）：纯查表，不依赖 ArkUI，可在 Node 下测试。
 * 科学键盘的 2ⁿᵈ 键在同一物理键上切换显示与 token，映射集中在这里。
 */

const TRIG_LABEL_ROWS: string[][] = [
  ['sin', 'cos', 'tan', 'sec', 'csc', 'cot'],
  ['sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth'],
  ['sin⁻¹', 'cos⁻¹', 'tan⁻¹', 'sec⁻¹', 'csc⁻¹', 'cot⁻¹'],
  ['sinh⁻¹', 'cosh⁻¹', 'tanh⁻¹', 'sech⁻¹', 'csch⁻¹', 'coth⁻¹']
];

const INEQ_LABELS: string[] = ['<', '≤', '=', '≥', '>'];
const FUNC_LABELS: string[] = ['|x|', '⌊x⌋', '⌈x⌉'];

/** 三角函数标签：2ⁿᵈ 切换反函数行，hyp 切换双曲行 */
export function trigLabel(index: number, trigShift: boolean, trigHyp: boolean): string {
  let row = 0;
  if (trigHyp) {
    row += 1;
  }
  if (trigShift) {
    row += 2;
  }
  return TRIG_LABEL_ROWS[row][index];
}

export function ineqLabel(index: number): string {
  return INEQ_LABELS[index];
}

export function funcLabel(index: number): string {
  return FUNC_LABELS[index];
}

/** 函数菜单标签 → 插入 token（|x| 等显示形式与引擎写法不同） */
export function funcToken(label: string): string {
  if (label === '|x|') {
    return 'abs(';
  }
  if (label === '⌊x⌋') {
    return 'floor(';
  }
  if (label === '⌈x⌉') {
    return 'ceil(';
  }
  return label;
}

/** 键盘显示标签 → 追加到表达式的引擎 token */
export function tokenFor(label: string): string {
  switch (label) {
    case 'x²': return '^2';
    case '1/x': return '1/';
    case '|x|': return 'abs(';
    case '√': return 'sqrt(';
    case 'xʸ': return '^';
    case '10ˣ': return '10^';
    case 'log': return 'log(';
    case 'ln': return 'ln(';
    case '(−)': return '-';
    case '=': return '=';
    case '×': return '*';
    case '÷': return '/';
    case '−': return '-';
    default: return label;
  }
}

/** 2ⁿᵈ 开启时同一按键显示的标签 */
export function keyboardDisplayLabel(label: string, secondActive: boolean): string {
  if (!secondActive) {
    return label;
  }
  switch (label) {
    case 'x²': return 'x³';
    case '√': return '³√';
    case 'xʸ': return 'ˣ√';
    case '10ˣ': return '2ˣ';
    case 'log': return 'logᵧx';
    case 'ln': return 'eˣ';
    default: return label;
  }
}

/** 2ⁿᵈ 开启时同一按键插入的 token */
export function keyboardTokenFor(label: string, secondActive: boolean): string {
  if (!secondActive) {
    return tokenFor(label);
  }
  switch (label) {
    case 'x²': return '^3';
    case '√': return '^(1/3)';
    case 'xʸ': return '^(1/';
    case '10ˣ': return '2^';
    case 'log': return 'log(';
    case 'ln': return 'exp(';
    default: return tokenFor(label);
  }
}
