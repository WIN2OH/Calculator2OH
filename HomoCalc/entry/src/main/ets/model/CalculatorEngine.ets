import { Decimal, decimalApply } from './Decimal';

export interface CalculatorSnapshot {
  display: string;
  expression: string;
  history: string[];
  memory: number;
  memoryStack: number[];
  hasMemory: boolean;
  pendingOperator: string;
  storedValue: number;
  waitingForOperand: boolean;
  scientificNotation: boolean;
}

type UnaryOp = (value: number) => number;
type BinaryOp = (left: number, right: number) => number;

// 显示层精度：double 保证约 15~17 位十进制有效数字，取 15 位以消除 IEEE754 尾数
const DISPLAY_SIG_DIGITS: number = 15;
const MAX_INPUT_SIGNIFICANT_DIGITS: number = 16;
const MAX_INPUT_LENGTH: number = 64;

function canAppendNumericText(text: string): boolean {
  if (text.length > MAX_INPUT_LENGTH) return false;
  const exponentIndex: number = text.search(/[eE]/);
  const mantissa: string = exponentIndex >= 0 ? text.substring(0, exponentIndex) : text;
  let firstSignificant: number = -1;
  let digitIndex: number = 0;
  for (let i = 0; i < mantissa.length; i++) {
    const ch: string = mantissa.charAt(i);
    if (ch >= '0' && ch <= '9') {
      if (ch !== '0' && firstSignificant < 0) firstSignificant = digitIndex;
      digitIndex++;
    }
  }
  return firstSignificant < 0 || digitIndex - firstSignificant <= MAX_INPUT_SIGNIFICANT_DIGITS;
}

// 表达式模式二元运算符优先级，由低到高，对齐 Windows Calculator 的 NPrecedenceOfOp
const EXPR_PRECEDENCE_LEVELS: string[][] = [
  ['+', '−'],
  ['×', '÷', 'mod'],
  ['xʸ'],
];

function exprPrecedence(label: string): number {
  for (let level = 0; level < EXPR_PRECEDENCE_LEVELS.length; level++) {
    if (EXPR_PRECEDENCE_LEVELS[level].includes(label)) return level;
  }
  return -1;
}

const TRIG_LABELS: string[] = [
  'sin', 'cos', 'tan', 'sec', 'csc', 'cot',
  'sin⁻¹', 'cos⁻¹', 'tan⁻¹', 'sec⁻¹', 'csc⁻¹', 'cot⁻¹'
];

const HYPERBOLIC_LABELS: string[] = [
  'sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth',
  'sinh⁻¹', 'cosh⁻¹', 'tanh⁻¹', 'sech⁻¹', 'csch⁻¹', 'coth⁻¹'
];

export class CalculatorEngine {
  private readonly unaryOps: Map<string, UnaryOp> = new Map<string, UnaryOp>();
  private readonly binaryOps: Map<string, BinaryOp> = new Map<string, BinaryOp>();
  private displayValue: string = '0';
  private currentNumber: number = 0;
  private exactValue: Decimal = Decimal.zero();
  private storedExactValue: Decimal = Decimal.zero();
  private expressionValue: string = '';
  private historyValues: string[] = [];
  private memoryValues: number[] = [];
  private hasMemoryValue: boolean = false;
  private pendingOperatorValue: string = '';
  private storedValueValue: number = 0;
  private waitingForOperandValue: boolean = true;
  private lastPressWasOperatorValue: boolean = false;
  private lastPressWasUnaryValue: boolean = false;
  private unaryExprValue: string = '';
  private angleModeValue: string = 'DEG';
  private scientificNotationValue: boolean = false;
  // exp 键：进入指数录入状态后，后续数字编辑指数部分（对齐 Windows 计算器）
  private expEnteringValue: boolean = false;
  private expMantissaValue: string = '';
  private expExponentDigitsValue: string = '';
  private expExponentNegativeValue: boolean = false;
  private exprTokens: string[] = [];
  private exprMode: boolean = false;
  private openGroups: number = 0;

  constructor() {
    this.registerOperations();
  }

  /**
   * 运算注册表：新增一元/二元运算只需在此登记，按键派发与表达式求值自动支持。
   */
  private registerOperations(): void {
    for (const label of TRIG_LABELS) {
      this.unaryOps.set(label, (value: number): number => this.trigonometric(label, value));
    }
    for (const label of HYPERBOLIC_LABELS) {
      this.unaryOps.set(label, (value: number): number => this.hyperbolic(label, value));
    }
    this.unaryOps.set('x²', (value: number): number => value * value);
    this.unaryOps.set('x³', (value: number): number => value * value * value);
    this.unaryOps.set('√x', (value: number): number => value < 0 ? NaN : Math.sqrt(value));
    this.unaryOps.set('∛x', (value: number): number => Math.cbrt(value));
    this.unaryOps.set('1/x', (value: number): number => value === 0 ? NaN : 1 / value);
    this.unaryOps.set('ln', (value: number): number => value > 0 ? Math.log(value) : NaN);
    this.unaryOps.set('log', (value: number): number => value > 0 ? Math.log10(value) : NaN);
    this.unaryOps.set('10ˣ', (value: number): number => Math.pow(10, value));
    this.unaryOps.set('eˣ', (value: number): number => Math.exp(value));
    this.unaryOps.set('2ˣ', (value: number): number => Math.pow(2, value));
    this.unaryOps.set('abs', (value: number): number => Math.abs(value));
    this.unaryOps.set('x!', (value: number): number => this.factorialResult(value));
    this.unaryOps.set('floor', (value: number): number => Math.floor(value));
    this.unaryOps.set('ceil', (value: number): number => Math.ceil(value));
    this.unaryOps.set('rand', (_value: number): number => Math.random());

    this.binaryOps.set('+', (left: number, right: number): number => left + right);
    this.binaryOps.set('−', (left: number, right: number): number => left - right);
    this.binaryOps.set('×', (left: number, right: number): number => left * right);
    this.binaryOps.set('÷', (left: number, right: number): number => right === 0 ? NaN : left / right);
    this.binaryOps.set('xʸ', (left: number, right: number): number => Math.pow(left, right));
    this.binaryOps.set('mod', (left: number, right: number): number => right === 0 ? NaN : left % right);
    this.binaryOps.set('nPr', (left: number, right: number): number => right > left ? NaN : this.permutation(left, right));
    this.binaryOps.set('nCr', (left: number, right: number): number => right > left ? NaN : this.combination(left, right));
    this.binaryOps.set('ʸ√x', (left: number, right: number): number => right === 0 ? NaN : Math.pow(left, 1 / right));
    this.binaryOps.set('logᵧ', (left: number, right: number): number =>
      left <= 0 || right <= 0 || left === 1 ? NaN : Math.log(left) / Math.log(right));
  }

  private factorialResult(value: number): number {
    if (value < 0 || !Number.isInteger(value) || value > 170) return NaN;
    return this.factorialOf(value);
  }

  get angleMode(): string {
    return this.angleModeValue;
  }

  getSnapshot(): CalculatorSnapshot {
    return {
      display: this.displayValue,
      expression: this.expressionDisplay(),
      history: this.historyValues.slice(),
      memory: this.memoryValues.length > 0 ? this.memoryValues[this.memoryValues.length - 1] : 0,
      memoryStack: this.memoryValues.slice(),
      hasMemory: this.hasMemoryValue,
      pendingOperator: this.pendingOperatorValue,
      storedValue: this.storedValueValue,
      waitingForOperand: this.waitingForOperandValue,
      scientificNotation: this.scientificNotationValue
    };
  }

  /** 一元运算后把完整算式拼接到表达式行，保持“公式 + 结果”同时可见 */
  private expressionDisplay(): string {
    if (!this.lastPressWasUnaryValue || this.unaryExprValue === '') return this.expressionValue;
    return this.expressionValue === '' ? this.unaryExprValue : this.expressionValue + ' ' + this.unaryExprValue;
  }

  setAngleMode(mode: string): void {
    if (mode === 'DEG' || mode === 'RAD' || mode === 'GRAD') this.angleModeValue = mode;
  }

  pressScientific(label: string): void {
    if (this.exprMode && label !== 'DEG' && label !== 'RAD' && label !== 'GRAD' && label !== 'F-E') {
      if (label === 'π') {
        this.exprTokens.push(this.format(Math.PI));
        this.displayValue = this.currentExprToken();
        return;
      }
      if (label === 'e') {
        this.exprTokens.push(this.format(Math.E));
        this.displayValue = this.currentExprToken();
        return;
      }
      this.handleExprPress(label);
      return;
    }
    if (label === 'DEG' || label === 'RAD' || label === 'GRAD') {
      this.setAngleMode(label);
      return;
    }
    if (label === 'exp') {
      this.beginExpEntry();
      return;
    }
    this.commitExpEntry();
    if (label === 'π') {
      this.setNumberResult(Math.PI);
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === 'e') {
      this.setNumberResult(Math.E);
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (this.binaryOps.has(label)) {
      this.beginOperator(label);
      return;
    }
    const unary = this.unaryOps.get(label);
    if (unary !== undefined) {
      this.applyUnary(label, unary);
    }
  }

  pressParenthesis(open: boolean): void {
    if (open) this.openParenthesis();
    else this.closeParenthesis();
  }

  private openParenthesis(): void {
    this.commitExpEntry();
    this.clearUnaryRecord();
    if (this.exprMode) {
      const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
      if (this.isNumberToken(last)) this.exprTokens.push('×');
      this.exprTokens.push('(');
      this.openGroups++;
      this.expressionValue = this.exprTokens.join(' ');
      return;
    }
    // 按过运算符后，把之前的操作数和运算符都带入括号表达式
    if (this.pendingOperatorValue !== '') {
      const firstOperand: string = this.exactValue.toInternalString();
      const operator: string = this.pendingOperatorValue;
      this.exprTokens = [firstOperand, operator, '('];
      this.expressionValue = firstOperand + ' ' + operator + ' (';
      this.openGroups = 1;
      this.exprMode = true;
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.storedExactValue = Decimal.zero();
      this.exactValue = Decimal.zero();
      this.currentNumber = 0;
      this.waitingForOperandValue = true;
      this.displayValue = '0';
      return;
    }
    if (!this.exactValue.isZero() && !this.waitingForOperandValue) {
      const operand: string = this.exactValue.toInternalString();
      this.exprTokens = [operand, '×', '('];
      this.expressionValue = operand + ' × (';
    } else {
      this.exprTokens = ['('];
      this.expressionValue = '(';
    }
    this.openGroups = 1;
    this.exprMode = true;
    this.waitingForOperandValue = true;
    this.displayValue = '0';
  }

  private closeParenthesis(): void {
    if (!this.exprMode || this.openGroups <= 0) return;
    this.exprTokens.push(')');
    this.openGroups--;
    this.expressionValue = this.exprTokens.join(' ');
  }

  private handleExprPress(label: string): void {
    if (label.length === 1 && label >= '0' && label <= '9') {
      this.appendExprChar(label);
      return;
    }
    if (label === '.') {
      this.appendExprChar('.');
      return;
    }
    if (label === 'C') {
      this.exprTokens = [];
      this.exprMode = false;
      this.openGroups = 0;
      this.displayValue = '0';
      this.expressionValue = '';
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.storedExactValue = Decimal.zero();
      this.exactValue = Decimal.zero();
      this.currentNumber = 0;
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'CE') {
      this.displayValue = '0';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '⌫') {
      this.popExprChar();
      return;
    }
    if (label === '±') {
      const current: string = this.currentExprToken();
      if (current !== '0') {
        this.exprTokens[this.exprTokens.length - 1] = current.startsWith('-') ? current.substring(1) : '-' + current;
        this.displayValue = this.currentExprToken();
      }
      return;
    }
    if (label === '=') {
      while (this.openGroups > 0) {
        this.exprTokens.push(')');
        this.openGroups--;
      }
      this.evaluateExpression();
      return;
    }
    if (label === '(') {
      this.openParenthesis();
      return;
    }
    if (label === ')') {
      this.closeParenthesis();
      return;
    }
    if (exprPrecedence(label) >= 0 && this.binaryOps.has(label)) {
      this.exprTokens.push(label);
      this.expressionValue = this.exprTokens.join(' ');
      this.waitingForOperandValue = false;
      return;
    }
    this.applyExprUnary(label);
  }

  private appendExprChar(ch: string): void {
    if (this.exprTokens.length === 0) {
      this.exprTokens.push(ch);
    } else {
      const last: string = this.exprTokens[this.exprTokens.length - 1];
      if (this.isNumberToken(last)) {
        if (ch === '.' && last.includes('.')) return;
        const candidate: string = last + ch;
        if (!canAppendNumericText(candidate)) return;
        this.exprTokens[this.exprTokens.length - 1] = candidate;
      } else {
        if (!canAppendNumericText(ch)) return;
        this.exprTokens.push(ch);
      }
    }
    this.displayValue = this.currentExprToken();
    this.expressionValue = this.exprTokens.join(' ');
    this.waitingForOperandValue = false;
  }

  private popExprChar(): void {
    if (this.exprTokens.length === 0) {
      this.exprMode = false;
      return;
    }
    const last: string = this.exprTokens[this.exprTokens.length - 1];
    if (last.length > 1 && this.isNumberToken(last)) {
      this.exprTokens[this.exprTokens.length - 1] = last.substring(0, last.length - 1);
    } else {
      this.exprTokens.pop();
    }
    this.displayValue = this.currentExprToken();
    this.expressionValue = this.exprTokens.join(' ');
  }

  private currentExprToken(): string {
    if (this.exprTokens.length === 0) return '0';
    const last: string = this.exprTokens[this.exprTokens.length - 1];
    if (this.isNumberToken(last)) return last;
    return '0';
  }

  private isNumberToken(token: string): boolean {
    if (token === '') return false;
    if (token === '.') return true;
    const first: string = token.charAt(0);
    if (first === '-' || (first >= '0' && first <= '9') || first === '.') return true;
    return false;
  }

  private applyExprUnary(label: string): void {
    const op = this.unaryOps.get(label);
    if (op === undefined) return;
    const result: number = op(Number(this.currentExprToken()));
    const formatted: string = this.format(result);
    if (this.exprTokens.length > 0 && this.isNumberToken(this.exprTokens[this.exprTokens.length - 1])) {
      this.exprTokens[this.exprTokens.length - 1] = formatted;
    } else {
      this.exprTokens.push(formatted);
    }
    this.displayValue = this.currentExprToken();
    this.expressionValue = this.exprTokens.join(' ');
    this.waitingForOperandValue = true;
  }

  private evaluateExpression(): void {
    const tokens: string[] = this.exprTokens.slice();
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    const evaluator: ExprEvaluator = new ExprEvaluator(tokens, this.binaryOps);
    const result: Decimal | null = evaluator.evaluate();
    const formatted: string = result === null ? 'ERR_DIV_BY_ZERO' : this.formatDecimal(result);
    const expressionText: string = tokens.join(' ');
    this.displayValue = formatted;
    if (result !== null) {
      this.exactValue = result;
      this.currentNumber = result.toNumber();
    } else {
      this.exactValue = Decimal.zero();
      this.currentNumber = NaN;
    }
    this.historyValues = [expressionText + ' = ' + this.localized(formatted), ...this.historyValues].slice(0, 20);
    this.expressionValue = '';
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.waitingForOperandValue = true;
  }

  private trigonometric(label: string, value: number): number {
    if (label === 'sin⁻¹') return this.fromRadians(Math.asin(value));
    if (label === 'cos⁻¹') return this.fromRadians(Math.acos(value));
    if (label === 'tan⁻¹') return this.fromRadians(Math.atan(value));
    if (label === 'sec⁻¹') return this.fromRadians(Math.acos(1 / value));
    if (label === 'csc⁻¹') return this.fromRadians(Math.asin(1 / value));
    if (label === 'cot⁻¹') {
      // 返回 (0, π) 区间，保证与 Math.atan 的主值区间一致
      const base: number = Math.atan(1 / value);
      return this.fromRadians(base < 0 ? base + Math.PI : base);
    }
    const radians: number = this.toRadians(value);
    if (label === 'sin') return Math.sin(radians);
    if (label === 'cos') return Math.cos(radians);
    if (label === 'tan') return Math.tan(radians);
    if (label === 'sec') return 1 / Math.cos(radians);
    if (label === 'csc') return 1 / Math.sin(radians);
    if (label === 'cot') return 1 / Math.tan(radians);
    return NaN;
  }

  /**
   * 双曲函数与反双曲函数。
   * 双曲函数本身无量纲，不按角度单位换算（与 Windows 一致）。
   */
  private hyperbolic(label: string, value: number): number {
    if (label === 'sinh') return Math.sinh(value);
    if (label === 'cosh') return Math.cosh(value);
    if (label === 'tanh') return Math.tanh(value);
    if (label === 'sech') return 1 / Math.cosh(value);
    if (label === 'csch') return value === 0 ? NaN : 1 / Math.sinh(value);
    if (label === 'coth') return value === 0 ? NaN : 1 / Math.tanh(value);
    if (label === 'sinh⁻¹') return Math.asinh(value);
    if (label === 'cosh⁻¹') return Math.acosh(value);
    if (label === 'tanh⁻¹') return Math.atanh(value);
    if (label === 'sech⁻¹') {
      const r: number = 1 / value;
      return (r > 0 && r <= 1) ? Math.acosh(r) : NaN;
    }
    if (label === 'csch⁻¹') return value === 0 ? NaN : Math.asinh(1 / value);
    if (label === 'coth⁻¹') return Math.atanh(1 / value);
    return NaN;
  }

  private toRadians(value: number): number {
    if (this.angleModeValue === 'RAD') return value;
    if (this.angleModeValue === 'GRAD') return value * Math.PI / 200;
    return value * Math.PI / 180;
  }

  private permutation(total: number, picked: number): number {
    return this.factorialOf(total) / this.factorialOf(total - picked);
  }

  private combination(total: number, picked: number): number {
    return this.factorialOf(total) / (this.factorialOf(picked) * this.factorialOf(total - picked));
  }

  private factorialOf(value: number): number {
    let result: number = 1;
    for (let i = 2; i <= value; i++) result *= i;
    return result;
  }

  private fromRadians(value: number): number {
    if (this.angleModeValue === 'RAD') return value;
    if (this.angleModeValue === 'GRAD') return value * 200 / Math.PI;
    return value * 180 / Math.PI;
  }

  press(label: string): void {
    if (this.exprMode) {
      this.handleExprPress(label);
      return;
    }
    if (this.expEnteringValue && label !== 'C' && label !== 'CE' && label !== '±' && label !== '⌫' && label !== '.') {
      if (label.length === 1 && label >= '0' && label <= '9') {
        this.pressExpDigit(label);
        return;
      }
      this.commitExpEntry();
    }
    if (label.length === 1 && label >= '0' && label <= '9') {
      const nextDisplay: string = this.waitingForOperandValue || this.displayValue === '0' ? label : this.displayValue + label;
      if (!canAppendNumericText(nextDisplay)) return;
      this.displayValue = nextDisplay;
      this.currentNumber = Number(this.displayValue);
      this.syncExactFromDisplay();
      this.waitingForOperandValue = false;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === '.') {
      if (this.expEnteringValue) return;
      if (this.waitingForOperandValue) {
        if (!canAppendNumericText('0.')) return;
        this.displayValue = '0.';
        this.currentNumber = 0;
        this.waitingForOperandValue = false;
      } else if (!this.displayValue.includes('.') && canAppendNumericText(this.displayValue + '.')) {
        this.displayValue += '.';
      }
      this.syncExactFromDisplay();
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === 'C') {
      // 最后一步是一元运算时，先把结算结果记入历史再清零
      this.commitUnaryHistory();
      this.expEnteringValue = false;
      this.displayValue = '0';
      this.currentNumber = 0;
      this.exactValue = Decimal.zero();
      this.expressionValue = '';
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.storedExactValue = Decimal.zero();
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === 'CE') {
      this.exitExpEntry();
      this.displayValue = '0';
      this.currentNumber = 0;
      this.exactValue = Decimal.zero();
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === '⌫') {
      if (this.expEnteringValue) {
        if (this.expExponentDigitsValue.length > 0) {
          this.expExponentDigitsValue = this.expExponentDigitsValue.substring(0, this.expExponentDigitsValue.length - 1);
          this.expCommitDisplay();
        } else {
          this.exitExpEntry();
        }
        return;
      }
      this.displayValue = !this.waitingForOperandValue && this.displayValue.length > 1 ?
        this.displayValue.substring(0, this.displayValue.length - 1) : '0';
      this.currentNumber = Number(this.displayValue);
      this.syncExactFromDisplay();
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === '±') {
      if (this.expEnteringValue) {
        this.expExponentNegativeValue = !this.expExponentNegativeValue;
        this.expCommitDisplay();
        return;
      }
      if (this.displayValue !== '0') {
        this.displayValue = this.displayValue.startsWith('-') ? this.displayValue.substring(1) : '-' + this.displayValue;
        this.currentNumber = Number(this.displayValue);
        this.syncExactFromDisplay();
      }
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (label === '%') {
      const hundred: Decimal | null = Decimal.fromString('100');
      const percent: Decimal | null = hundred === null ? null : Decimal.divide(this.exactValue, hundred);
      if (percent !== null) {
        this.setDecimalResult(percent);
      } else {
        this.currentNumber = Number(this.displayValue) / 100;
        this.displayValue = this.format(this.currentNumber);
      }
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    const unary = this.unaryOps.get(label);
    if (unary !== undefined) {
      this.applyUnary(label, unary);
      return;
    }
    if (label === '=') {
      if (this.pendingOperatorValue !== '') {
        this.calculate();
      } else if (this.lastPressWasUnaryValue && this.unaryExprValue !== '') {
        this.recordHistory(this.unaryExprValue, this.displayValue);
        this.clearUnaryRecord();
      }
      return;
    }
    if (label === '÷' || label === '×' || label === '−' || label === '+') {
      this.beginOperator(label);
    }
  }

  toggleScientificNotation(): void {
    this.scientificNotationValue = !this.scientificNotationValue;
    this.displayValue = this.formatDecimal(this.exactValue);
  }

  private beginExpEntry(): void {
    this.commitExpEntry();
    this.expMantissaValue = this.exactValue.toPlainString();
    if (!this.expMantissaValue.includes('.')) {
      this.expMantissaValue += '.';
    }
    this.expExponentDigitsValue = '';
    this.expExponentNegativeValue = false;
    this.expEnteringValue = true;
    this.expCommitDisplay();
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private expCommitDisplay(): void {
    const sign: string = this.expExponentNegativeValue ? '-' : '+';
    this.displayValue = this.expMantissaValue + 'e' + sign +
      (this.expExponentDigitsValue === '' ? '0' : this.expExponentDigitsValue);
  }

  /** 结束指数录入：把 mantissa e exponent 结算为数值。未在录入状态时为空操作。 */
  private commitExpEntry(): void {
    if (!this.expEnteringValue) return;
    // 先按录入文本拼出精确值，再清理录入状态
    const typed: Decimal | null = Decimal.fromString(
      this.expMantissaValue + 'e' + (this.expExponentNegativeValue ? '-' : '+') +
      (this.expExponentDigitsValue === '' ? '0' : this.expExponentDigitsValue)
    );
    this.expEnteringValue = false;
    this.expMantissaValue = '';
    this.expExponentDigitsValue = '';
    this.expExponentNegativeValue = false;
    if (typed !== null) {
      this.setDecimalResult(typed);
    } else {
      const mantissa: number = Number(this.displayValue);
      this.currentNumber = Number(this.expMantissaValue) || mantissa;
      this.displayValue = this.format(this.currentNumber);
      this.syncExactFromDisplay();
    }
    this.waitingForOperandValue = true;
  }

  /** 退出指数录入但不结算，恢复为尾数原值。 */
  private exitExpEntry(): void {
    if (!this.expEnteringValue) return;
    this.expEnteringValue = false;
    this.displayValue = this.expMantissaValue.replace(/\.$/, '');
    this.currentNumber = Number(this.displayValue);
    this.syncExactFromDisplay();
    this.expMantissaValue = '';
    this.expExponentDigitsValue = '';
    this.expExponentNegativeValue = false;
    this.waitingForOperandValue = false;
  }

  private pressExpDigit(label: string): boolean {
    if (!this.expEnteringValue) return false;
    if (this.expExponentDigitsValue.length < 4) {
      this.expExponentDigitsValue += label;
      this.expCommitDisplay();
    }
    return true;
  }

  memoryStore(): void {
    this.commitExpEntry();
    const value: number = Number(this.displayValue);
    if (!isNaN(value)) {
      this.memoryValues.push(value);
      this.hasMemoryValue = true;
    }
  }

  memoryClear(): void {
    this.memoryValues = [];
    this.hasMemoryValue = false;
  }

  removeMemoryAt(index: number): void {
    if (index >= 0 && index < this.memoryValues.length) {
      this.memoryValues.splice(index, 1);
    }
    this.hasMemoryValue = this.memoryValues.length > 0;
  }

  memoryAdd(): void {
    this.commitExpEntry();
    const value: number = Number(this.displayValue);
    if (!isNaN(value)) {
      if (this.memoryValues.length === 0) {
        this.memoryValues.push(value);
      } else {
        this.memoryValues[this.memoryValues.length - 1] += value;
      }
      this.hasMemoryValue = true;
    }
  }

  memorySubtract(): void {
    this.commitExpEntry();
    const value: number = Number(this.displayValue);
    if (!isNaN(value)) {
      if (this.memoryValues.length === 0) {
        this.memoryValues.push(-value);
      } else {
        this.memoryValues[this.memoryValues.length - 1] -= value;
      }
      this.hasMemoryValue = true;
    }
  }

  memoryRecall(): void {
    if (this.hasMemoryValue && this.memoryValues.length > 0) {
      this.commitExpEntry();
      const value: number = this.memoryValues[this.memoryValues.length - 1];
      this.setNumberResult(value);
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
    }
  }

  clearMemory(): void {
    if (this.memoryValues.length > 0) {
      this.memoryValues.pop();
    }
    this.hasMemoryValue = this.memoryValues.length > 0;
  }

  clearHistory(): void {
    this.historyValues = [];
  }

  removeHistoryAt(index: number): void {
    if (index >= 0 && index < this.historyValues.length) {
      this.historyValues.splice(index, 1);
    }
  }

  restoreHistoryItem(index: number): void {
    const entry: string = this.historyValues[index];
    if (entry === undefined) return;
    this.commitExpEntry();
    const separator: string = ' = ';
    const separatorIndex: number = entry.lastIndexOf(separator);
    if (separatorIndex >= 0) {
      this.displayValue = entry.substring(separatorIndex + separator.length);
      this.expressionValue = entry.substring(0, separatorIndex);
      this.currentNumber = Number(this.displayValue);
      this.syncExactFromDisplay();
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
    }
  }

  /**
   * 一元运算：记录完整算式（如 sin(30)），供等号或清零时写入历史。
   */
  private applyUnary(label: string, unary: UnaryOp): void {
    const operand: string = this.operandExprText() !== '' ? this.operandExprText() : this.displayValue;
    // 平方、立方、倒数可在十进制下精确完成，避免 double 尾数
    const exactResult: Decimal | null = this.exactUnary(label, this.exactValue);
    if (exactResult !== null) {
      this.setDecimalResult(exactResult);
      this.unaryExprValue = label + '(' + operand + ')';
      this.lastPressWasUnaryValue = true;
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      return;
    }
    this.currentNumber = unary(this.currentNumber);
    const valid: boolean = isFinite(this.currentNumber) && !isNaN(this.currentNumber);
    this.displayValue = isNaN(this.currentNumber) ? 'ERR_DIV_BY_ZERO' : this.format(this.currentNumber);
    const exact: Decimal | null = Decimal.fromNumber(this.currentNumber);
    this.exactValue = exact === null ? Decimal.zero() : exact;
    this.unaryExprValue = valid ? label + '(' + operand + ')' : '';
    this.lastPressWasUnaryValue = valid;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
  }

  private operandExprText(): string {
    return this.lastPressWasUnaryValue && this.unaryExprValue !== '' ? this.unaryExprValue : '';
  }

  private clearUnaryRecord(): void {
    this.lastPressWasUnaryValue = false;
    this.unaryExprValue = '';
  }

  private recordHistory(expression: string, result: string): void {
    const resultText: string = this.localized(result);
    this.historyValues = [expression + ' = ' + resultText, ...this.historyValues].slice(0, 20);
  }

  /**
   * 本地化回调：由视图层注入（引擎保持纯 TS，不依赖资源系统）。
   * 用于历史记录、表达式行等复合字符串中错误令牌的本地化。
   * 未注入或令牌不识别时原样返回。
   */
  setLocalizer(fn: ((token: string) => string) | null): void {
    this.localizer = fn;
  }

  private localizer: ((token: string) => string) | null = null;

  private localized(token: string): string {
    if (this.localizer === null) return token;
    return this.localizer(token);
  }

  private commitUnaryHistory(): void {
    if (!this.lastPressWasUnaryValue || this.unaryExprValue === '') return;
    if (this.pendingOperatorValue !== '') return;
    this.recordHistory(this.unaryExprValue, this.displayValue);
  }

  /**
   * 运算符按下：累计表达式并在后台结算上一步，历史仅在按下等号时写入。
   */
  private beginOperator(label: string): void {
    if (this.pendingOperatorValue === '') {
      const head: string = this.operandExprText() !== '' ? this.operandExprText() : this.localized(this.displayValue);
      this.expressionValue = head + ' ' + label;
    } else if (this.lastPressWasOperatorValue) {
      // 连按运算符：替换上一个运算符，不引入新操作数
      const pending: string = this.pendingOperatorValue;
      const head: string = this.expressionValue.substring(0, this.expressionValue.length - pending.length).trim();
      this.expressionValue = head + ' ' + label;
    } else {
      const operand: string = this.operandExprText() !== '' ? this.operandExprText() : this.displayValue;
      this.applyPending();
      this.expressionValue = this.expressionValue + ' ' + operand + ' ' + label;
    }
    this.storedValueValue = this.currentNumber;
    this.storedExactValue = this.exactValue;
    this.pendingOperatorValue = label;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = true;
    this.clearUnaryRecord();
  }

  private applyPending(): void {
    const operator: string = this.pendingOperatorValue;
    const left: Decimal = this.storedExactValue;
    const right: Decimal = this.exactValue;
    const exact: Decimal | null = decimalApply(operator, left, right);
    if (exact !== null) {
      this.setDecimalResult(exact);
      this.pendingOperatorValue = '';
      this.waitingForOperandValue = true;
      return;
    }
    if (operator === '÷' && right.isZero()) {
      this.currentNumber = NaN;
      this.displayValue = 'ERR_DIV_BY_ZERO';
      this.exactValue = Decimal.zero();
      this.pendingOperatorValue = '';
      this.waitingForOperandValue = true;
      return;
    }
    const op = this.binaryOps.get(operator);
    if (op === undefined) return;
    this.setNumberResult(op(this.storedValueValue, this.currentNumber));
    this.pendingOperatorValue = '';
    this.waitingForOperandValue = true;
  }

  private calculate(): void {
    if (this.pendingOperatorValue === '') return;
    const operand: string = this.operandExprText() !== '' ? this.operandExprText() : this.displayValue;
    this.applyPending();
    const expression: string = (this.expressionValue + ' ' + operand).trim();
    this.recordHistory(expression, this.displayValue);
    this.expressionValue = '';
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private format(value: number): string {
    const exact: Decimal | null = Decimal.fromNumber(value);
    if (exact === null) return 'ERR_INVALID_INPUT';
    return this.formatDecimal(exact);
  }

  /** 十进制值的显示表示；F-E 模式下强制科学计数法 */
  private formatDecimal(value: Decimal): string {
    if (value.isZero()) return '0';
    if (this.scientificNotationValue) {
      return Decimal.roundTo(value, DISPLAY_SIG_DIGITS).toExponentialString();
    }
    return value.toDisplayString(DISPLAY_SIG_DIGITS);
  }

  /** 用十进制结果更新状态（四则运算、可精确完成的一元运算） */
  private setDecimalResult(value: Decimal): void {
    this.exactValue = value;
    this.currentNumber = value.toNumber();
    this.displayValue = this.formatDecimal(value);
  }

  /** 用 double 结果更新状态（超越函数），并保留其最短往返的精确表示 */
  private setNumberResult(value: number): void {
    this.currentNumber = value;
    this.displayValue = isNaN(value) ? 'ERR_DIV_BY_ZERO' : this.format(value);
    const exact: Decimal | null = Decimal.fromNumber(value);
    this.exactValue = exact === null ? Decimal.zero() : exact;
  }

  /** 手工输入、退格、正负号后，用当前显示文本重建精确值 */
  private syncExactFromDisplay(): void {
    const parsed: Decimal | null = Decimal.fromString(this.displayValue);
    this.exactValue = parsed === null ? Decimal.zero() : parsed;
  }

  /** 可在十进制下精确完成的一元运算；不属于此类时返回 null */
  private exactUnary(label: string, value: Decimal): Decimal | null {
    if (label === 'x²') return Decimal.multiply(value, value);
    if (label === 'x³') return Decimal.multiply(Decimal.multiply(value, value), value);
    if (label === '1/x') return value.isZero() ? null : Decimal.divide(Decimal.one(), value);
    return null;
  }

}

class ExprEvaluator {
  private tokens: string[] = [];
  private pos: number = 0;
  private readonly ops: Map<string, BinaryOp>;

  constructor(tokens: string[], ops: Map<string, BinaryOp>) {
    this.tokens = tokens;
    this.ops = ops;
  }

  evaluate(): Decimal | null {
    if (this.tokens.length === 0) return null;
    const result: Decimal | null = this.evalLevel(0);
    if (result === null) return null;
    return this.pos === this.tokens.length ? result : null;
  }

  /** 优先级爬升：第 level 层只消费本层运算符，操作数交给下一层，括号进入 evalAtom */
  private evalLevel(level: number): Decimal | null {
    if (level >= EXPR_PRECEDENCE_LEVELS.length) return this.evalAtom();
    let left: Decimal | null = this.evalLevel(level + 1);
    while (left !== null && this.pos < this.tokens.length && exprPrecedence(this.tokens[this.pos]) === level) {
      const op: string = this.tokens[this.pos];
      this.pos++;
      const right: Decimal | null = this.evalLevel(level + 1);
      if (right === null) return null;
      const exact: Decimal | null = decimalApply(op, left, right);
      if (exact !== null) {
        left = exact;
      } else {
        // xʸ、mod 等以 double 计算后再回到十进制
        const apply: BinaryOp | undefined = this.ops.get(op);
        if (apply === undefined) return null;
        left = Decimal.fromNumber(apply(left.toNumber(), right.toNumber()));
      }
    }
    return left;
  }

  private evalAtom(): Decimal | null {
    if (this.pos >= this.tokens.length) return null;
    const token: string = this.tokens[this.pos];
    if (token === '(') {
      this.pos++;
      const value: Decimal | null = this.evalLevel(0);
      if (value === null) return null;
      if (this.pos < this.tokens.length && this.tokens[this.pos] === ')') this.pos++;
      return value;
    }
    if (token === '−') {
      this.pos++;
      const value: Decimal | null = this.evalAtom();
      return value === null ? null : value.negated();
    }
    this.pos++;
    return Decimal.fromString(token);
  }
}
