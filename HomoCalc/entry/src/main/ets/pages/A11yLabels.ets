interface MemoryLabels {
  clear: string;
  recall: string;
  add: string;
  subtract: string;
  store: string;
  openPanel: string;
  empty: string;
}

const STANDARD_KEY_LABELS: Map<string, string> = new Map<string, string>([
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

export function keyAccessibilityLabel(label: string): string {
  return STANDARD_KEY_LABELS.get(label) || label;
}

export const MEMORY_ACCESSIBILITY: MemoryLabels = {
  clear: '清除记忆',
  recall: '读取记忆',
  add: '加到记忆',
  subtract: '从记忆减去',
  store: '存入记忆',
  openPanel: '打开记忆面板',
  empty: '记忆为空'
};
