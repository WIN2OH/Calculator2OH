import { Decimal, decimalApply } from './Decimal';
import { formatExact } from './cas/Format';
import { HistoryMemoryCapable } from './HistoryMemoryCapable';
import { HistoryEntry } from './HistoryEntry';
import { HistoryCollector, HistoryToken } from './HistoryCollector';

export interface CalculatorSnapshot {
  display: string;
  expression: string;
  history: HistoryEntry[];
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

class ExprGroupMark {
  evalIndex: number;
  displayIndex: number;

  constructor(evalIndex: number, displayIndex: number) {
    this.evalIndex = evalIndex;
    this.displayIndex = displayIndex;
  }
}

export class CalculatorEngine implements HistoryMemoryCapable {
  private readonly unaryOps: Map<string, UnaryOp> = new Map<string, UnaryOp>();
  private readonly binaryOps: Map<string, BinaryOp> = new Map<string, BinaryOp>();
  private displayValue: string = '0';
  private currentNumber: number = 0;
  private exactValue: Decimal = Decimal.zero();
  private storedExactValue: Decimal = Decimal.zero();
  private storedValueValue: number = 0;
  private storedDisplayText: string = '0';
  private historyEntries: HistoryEntry[] = [];
  private memoryValues: number[] = [];
  private hasMemoryValue: boolean = false;
  private pendingOperatorValue: string = '';
  private waitingForOperandValue: boolean = true;
  private lastPressWasOperatorValue: boolean = false;
  private lastPressWasUnaryValue: boolean = false;
  private angleModeValue: string = 'DEG';
  private scientificNotationValue: boolean = false;
  // exp 键：进入指数录入状态后，后续数字编辑指数部分（对齐 Windows 计算器）
  private expEnteringValue: boolean = false;
  private expMantissaValue: string = '';
  private expExponentDigitsValue: string = '';
  private expExponentNegativeValue: boolean = false;
  // 标准模式按输入顺序即时求值，并像原版一样在连算时中途落一条历史；
  // 科学模式沿用同一求值模型，但整条算式只在等号时结算。
  private readonly standardMode: boolean;
  // 运行中的算式行（对齐 CHistoryCollector）：操作数在结算边界才入行，
  // 正在输入的数字只更新主显示。
  private line: HistoryCollector = new HistoryCollector();
  // 已结算算式的表达式行（等号结算后保留到下一次输入）
  private expressionShown: string = '';
  // true 时新的数字输入保留 expressionShown（隐式结算 / 历史恢复）
  private expressionSticky: boolean = false;
  // 连续按等号时重复最近一次二元运算
  private repeatOperator: string = '';
  private repeatOperand: string = '';
  // 表达式（括号）模式
  private exprTokens: string[] = [];
  private exprMode: boolean = false;
  private openGroups: number = 0;
  private exprGroupStarts: ExprGroupMark[] = [];
  private exprOperandInLine: boolean = false;
  private exprInvalid: boolean = false;

  constructor(standardMode: boolean = true) {
    this.standardMode = standardMode;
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
      history: this.historyEntries.slice(),
      memory: this.memoryValues.length > 0 ? this.memoryValues[this.memoryValues.length - 1] : 0,
      memoryStack: this.memoryValues.slice(),
      hasMemory: this.hasMemoryValue,
      pendingOperator: this.pendingOperatorValue,
      storedValue: this.storedValueValue,
      waitingForOperand: this.waitingForOperandValue,
      scientificNotation: this.scientificNotationValue
    };
  }

  /**
   * 表达式行：运行中的算式由 token 行给出；结算后保留已结算表达式（含 "="）。
   */
  private expressionDisplay(): string {
    const lineText: string = this.line.expressionText();
    if (lineText !== '') return lineText;
    return this.expressionShown;
  }

  setAngleMode(mode: string): void {
    if (mode === 'DEG' || mode === 'RAD' || mode === 'GRAD') this.angleModeValue = mode;
  }

  pressScientific(label: string): void {
    if (this.exprMode && label !== 'DEG' && label !== 'RAD' && label !== 'GRAD' && label !== 'F-E') {
      if (label === 'π') {
        this.appendExprOperand(this.format(Math.PI));
        return;
      }
      if (label === 'e') {
        this.appendExprOperand(this.format(Math.E));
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
    if (label === 'π' || label === 'e') {
      this.prepareOperandInput();
      this.setNumberResult(label === 'π' ? Math.PI : Math.E);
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
    if (this.exprMode) {
      if (this.exprOperandInLine || this.hasTypedExprOperand()) {
        this.ensureExprOperandInLine();
        this.exprTokens.push('×');
        this.line.addBinOp('×');
        this.exprOperandInLine = false;
      }
      this.exprTokens.push('(');
      const evalIndex: number = this.exprTokens.length - 1;
      const displayIndex: number = this.line.openBrace();
      this.exprGroupStarts.push(new ExprGroupMark(evalIndex, displayIndex));
      this.openGroups++;
      this.displayValue = '0';
      this.waitingForOperandValue = true;
      this.expressionShown = '';
      this.expressionSticky = false;
      return;
    }
    // 已按下二元运算符时，括号算式承接该运算符：2 + ( ...
    if (this.pendingOperatorValue !== '') {
      this.exprTokens = [this.exactValue.toInternalString(), this.pendingOperatorValue, '('];
      const displayIndex: number = this.line.openBrace();
      this.exprGroupStarts = [new ExprGroupMark(2, displayIndex)];
    } else if (this.lastPressWasUnaryValue || this.line.hasOperand() ||
      (!this.waitingForOperandValue && !this.isErrorDisplay())) {
      // 括号前已有操作数：按原版插入隐式乘法（2 × ( ...）
      if (!this.line.hasOperand()) {
        this.line.addOperand(this.localized(this.displayValue));
      }
      this.line.addBinOp('×');
      const leftToken: string = this.exactValue.toInternalString();
      this.exprTokens = [leftToken, '×', '('];
      const displayIndex: number = this.line.openBrace();
      this.exprGroupStarts = [new ExprGroupMark(2, displayIndex)];
    } else {
      this.exprTokens = ['('];
      const displayIndex: number = this.line.openBrace();
      this.exprGroupStarts = [new ExprGroupMark(0, displayIndex)];
    }
    this.openGroups = 1;
    this.exprMode = true;
    this.exprOperandInLine = false;
    this.exprInvalid = false;
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.storedDisplayText = '0';
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.displayValue = '0';
    this.expressionShown = '';
    this.expressionSticky = false;
    this.clearUnaryRecord();
  }

  private closeParenthesis(): void {
    if (!this.exprMode || this.openGroups <= 0) return;
    this.ensureExprOperandInLine();
    this.exprTokens.push(')');
    const mark: ExprGroupMark | undefined = this.exprGroupStarts.pop();
    if (mark === undefined) return;
    this.openGroups--;
    const groupValue: Decimal | null = this.evaluateGroup(mark.evalIndex);
    this.line.closeBrace(mark.displayIndex);
    this.exprOperandInLine = true;
    this.waitingForOperandValue = true;
    this.expressionShown = '';
    this.expressionSticky = false;
    if (groupValue === null) {
      this.exprInvalid = true;
      return;
    }
    this.collapseGroup(mark.evalIndex, groupValue);
    this.displayValue = this.formatDecimal(groupValue);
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
      this.clearAll();
      return;
    }
    if (label === 'CE') {
      this.clearEntryInExprMode();
      return;
    }
    if (label === '⌫') {
      this.popExprChar();
      return;
    }
    if (label === '±') {
      this.toggleExprSign();
      return;
    }
    if (label === '=') {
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
      this.beginExprOperator(label);
      return;
    }
    this.applyExprUnary(label);
  }

  private appendExprOperand(text: string): void {
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (this.exprOperandInLine || this.isNumberToken(last)) {
      this.ensureExprOperandInLine();
      this.exprTokens.push('×');
      this.line.addBinOp('×');
      this.exprOperandInLine = false;
    }
    this.exprTokens.push(text);
    this.displayValue = text;
    this.waitingForOperandValue = false;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private appendExprChar(ch: string): void {
    if (this.exprOperandInLine) {
      this.exprTokens.push('×');
      this.line.addBinOp('×');
      this.exprOperandInLine = false;
    }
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
    this.waitingForOperandValue = false;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private beginExprOperator(label: string): void {
    this.commitExpEntry();
    if (this.exprTokens.length === 0) {
      this.exprTokens.push(label);
      this.line.addBinOp(label);
      this.exprOperandInLine = false;
      return;
    }
    const last: string = this.exprTokens[this.exprTokens.length - 1];
    if (exprPrecedence(last) >= 0) {
      this.exprTokens[this.exprTokens.length - 1] = label;
      this.line.replaceBinOp(label);
      return;
    }
    this.ensureExprOperandInLine();
    this.exprTokens.push(label);
    this.line.addBinOp(label);
    this.exprOperandInLine = false;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private popExprChar(): void {
    if (this.exprTokens.length === 0) {
      this.exprMode = false;
      this.openGroups = 0;
      this.exprGroupStarts = [];
      this.exprInvalid = false;
      this.line.clear();
      this.expressionShown = '';
      this.expressionSticky = false;
      return;
    }
    const last: string = this.exprTokens[this.exprTokens.length - 1];
    if (this.isNumberToken(last)) {
      if (last.length > 1) {
        this.exprTokens[this.exprTokens.length - 1] = last.substring(0, last.length - 1);
      } else {
        this.exprTokens.pop();
        if (this.exprOperandInLine) {
          this.line.removeOperand();
          this.exprOperandInLine = false;
        }
      }
      this.displayValue = this.currentExprToken();
      return;
    }
    if (exprPrecedence(last) >= 0) {
      this.exprTokens.pop();
      this.line.popToken();
      this.exprOperandInLine = true;
      this.displayValue = this.currentExprToken();
      return;
    }
    this.exprTokens.pop();
    this.line.popToken();
    if (last === '(') {
      this.openGroups = Math.max(0, this.openGroups - 1);
      this.exprGroupStarts.pop();
      this.exprOperandInLine = false;
    } else if (last === ')') {
      this.exprOperandInLine = false;
    }
    this.displayValue = this.currentExprToken();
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

  private hasTypedExprOperand(): boolean {
    if (this.exprTokens.length === 0) return false;
    return this.isNumberToken(this.exprTokens[this.exprTokens.length - 1]);
  }

  private ensureExprOperandInLine(): void {
    if (this.exprOperandInLine) return;
    if (!this.hasTypedExprOperand()) return;
    const operand: string = this.exprTokens[this.exprTokens.length - 1];
    this.line.addOperand(operand);
    this.exprOperandInLine = true;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private evaluateGroup(evalIndex: number): Decimal | null {
    const tokens: string[] = this.exprTokens.slice(evalIndex);
    const evaluator: ExprEvaluator = new ExprEvaluator(tokens, this.binaryOps);
    return evaluator.evaluate();
  }

  private collapseGroup(evalIndex: number, value: Decimal): void {
    const text: string = this.formatDecimal(value);
    this.exprTokens.splice(evalIndex, this.exprTokens.length - evalIndex, text);
  }

  private applyExprUnary(label: string): void {
    const op = this.unaryOps.get(label);
    if (op === undefined) return;
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (last === '' || exprPrecedence(last) >= 0 || last === '(') {
      if (this.isErrorDisplay()) return;
      this.line.addOperand(this.localized(this.displayValue));
      const result: number = op(Number(this.displayValue));
      const formatted: string = this.formatResultText(result);
      this.exprTokens.push(formatted);
      this.line.wrapOperand(this.unaryDisplayName(label));
      this.displayValue = formatted;
      this.exprOperandInLine = true;
      this.expressionShown = '';
      this.expressionSticky = false;
      return;
    }
    if (!this.exprOperandInLine) {
      this.line.addOperand(last);
      this.exprOperandInLine = true;
    }
    const result: number = op(Number(last));
    const formatted: string = this.formatResultText(result);
    this.exprTokens[this.exprTokens.length - 1] = formatted;
    this.line.wrapOperand(this.unaryDisplayName(label));
    this.displayValue = formatted;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private toggleExprSign(): void {
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (!this.isNumberToken(last)) return;
    const negated: number = -Number(last);
    const formatted: string = this.formatResultText(negated);
    this.exprTokens[this.exprTokens.length - 1] = formatted;
    if (this.exprOperandInLine) {
      this.line.prefixOperand('−');
      this.exprOperandInLine = true;
    }
    this.displayValue = formatted;
  }

  private evaluateExpression(): void {
    this.commitExpEntry();
    while (this.openGroups > 0) {
      this.ensureExprOperandInLine();
      this.exprTokens.push(')');
      const mark: ExprGroupMark | undefined = this.exprGroupStarts.pop();
      if (mark !== undefined) this.line.closeBrace(mark.displayIndex);
      this.openGroups--;
    }
    this.ensureExprOperandInLine();
    const tokens: string[] = this.exprTokens.slice();
    const evaluator: ExprEvaluator = new ExprEvaluator(tokens, this.binaryOps);
    const result: Decimal | null = evaluator.evaluate();
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    this.exprGroupStarts = [];
    this.exprOperandInLine = false;
    const invalid: boolean = this.exprInvalid;
    this.exprInvalid = false;
    if (result === null || invalid) {
      this.line.clear();
      this.failCalculation();
      return;
    }
    this.captureRepeatFromTokens(tokens);
    this.line.appendEquals();
    const expressionText: string = this.line.expressionText();
    this.line.clear();
    this.setDecimalResult(result);
    this.commitLine(expressionText, this.displayValue);
    this.showCommittedExpression(expressionText, false);
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.lastPressWasUnaryValue = false;
  }

  private captureRepeatFromTokens(tokens: string[]): void {
    let opIndex: number = -1;
    for (let i = tokens.length - 2; i >= 0; i--) {
      if (exprPrecedence(tokens[i]) >= 0) {
        opIndex = i;
        break;
      }
    }
    if (opIndex < 0) {
      this.repeatOperator = '';
      this.repeatOperand = '';
      return;
    }
    const rightTokens: string[] = tokens.slice(opIndex + 1);
    const evaluator: ExprEvaluator = new ExprEvaluator(rightTokens, this.binaryOps);
    const right: Decimal | null = evaluator.evaluate();
    if (right === null) {
      this.repeatOperator = '';
      this.repeatOperand = '';
      return;
    }
    this.repeatOperator = tokens[opIndex];
    this.repeatOperand = this.formatDecimal(right);
  }

  private clearEntryInExprMode(): void {
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (this.openGroups === 0 && this.exprOperandInLine && this.line.hasOperand() &&
      !this.lastPressWasOperatorValue) {
      const expressionText: string = this.line.expressionText();
      if (expressionText !== '' && !this.isErrorDisplay()) {
        this.commitLine(expressionText, this.displayValue);
        this.showCommittedExpression(expressionText, true);
      }
      this.line.clear();
      this.exprTokens = [];
      this.exprMode = false;
      this.exprGroupStarts = [];
      this.exprOperandInLine = false;
      this.displayValue = '0';
      this.currentNumber = 0;
      this.exactValue = Decimal.zero();
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.lastPressWasUnaryValue = false;
      return;
    }
    if (this.isNumberToken(last)) {
      this.exprTokens.pop();
      if (this.exprOperandInLine) {
        this.line.removeOperand();
        this.exprOperandInLine = false;
      }
    }
    this.displayValue = '0';
    this.currentNumber = 0;
    this.exactValue = Decimal.zero();
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.lastPressWasUnaryValue = false;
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
      this.prepareOperandInput();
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
      this.prepareOperandInput();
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
      this.clearAll();
      return;
    }
    if (label === 'CE') {
      this.clearEntry();
      return;
    }
    if (label === '⌫') {
      this.backspace();
      return;
    }
    if (label === '±') {
      this.toggleSign();
      return;
    }
    if (label === '%') {
      this.applyPercent();
      return;
    }
    const unary = this.unaryOps.get(label);
    if (unary !== undefined) {
      this.applyUnary(label, unary);
      return;
    }
    if (label === '=') {
      this.pressEquals();
      return;
    }
    if (label === '÷' || label === '×' || label === '−' || label === '+') {
      this.beginOperator(label);
    }
  }

  /**
   * 数字输入前的准备（对齐 CheckAndAddLastBinOpToHistory）：
   * 一元算式后直接输入新数字时先隐式结算（写入历史但不加 "="）；
   * 连算中的一元结果被新操作数替换时，从表达式行移除该操作数。
   */
  private prepareOperandInput(): void {
    this.commitExpEntry();
    if (this.lastPressWasUnaryValue) {
      if (this.pendingOperatorValue === '') {
        this.commitImplicitLine();
      } else {
        this.line.removeOperand();
      }
      this.clearUnaryRecord();
    }
    if (!this.expressionSticky) this.clearCommittedExpression();
  }

  private commitImplicitLine(): void {
    const expressionText: string = this.line.expressionText();
    if (expressionText === '' || this.isErrorDisplay()) {
      this.line.clear();
      return;
    }
    this.commitLine(expressionText, this.displayValue);
    this.showCommittedExpression(expressionText, true);
    this.line.clear();
  }

  private clearAll(): void {
    this.line.clear();
    this.clearCommittedExpression();
    this.expEnteringValue = false;
    this.expMantissaValue = '';
    this.expExponentDigitsValue = '';
    this.expExponentNegativeValue = false;
    this.displayValue = '0';
    this.currentNumber = 0;
    this.exactValue = Decimal.zero();
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.storedDisplayText = '0';
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
    this.repeatOperator = '';
    this.repeatOperand = '';
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    this.exprGroupStarts = [];
    this.exprOperandInLine = false;
    this.exprInvalid = false;
  }

  private clearEntry(): void {
    this.exitExpEntry();
    if (this.lastPressWasUnaryValue && this.pendingOperatorValue === '') {
      this.commitImplicitLine();
    } else if (this.line.hasOperand()) {
      this.line.removeOperand();
      if (this.line.isEmpty() && !this.expressionSticky) this.clearCommittedExpression();
    } else if (!this.expressionSticky) {
      this.clearCommittedExpression();
    }
    this.displayValue = '0';
    this.currentNumber = 0;
    this.exactValue = Decimal.zero();
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private backspace(): void {
    if (!this.expressionSticky) this.clearCommittedExpression();
    if (this.expEnteringValue) {
      if (this.expExponentDigitsValue.length > 0) {
        this.expExponentDigitsValue = this.expExponentDigitsValue.substring(0, this.expExponentDigitsValue.length - 1);
        this.expCommitDisplay();
      } else {
        this.exitExpEntry();
      }
      return;
    }
    if (this.lastPressWasUnaryValue && this.pendingOperatorValue === '') {
      this.line.removeOperand();
      this.displayValue = '0';
      this.currentNumber = 0;
      this.exactValue = Decimal.zero();
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.clearUnaryRecord();
      return;
    }
    if (this.line.hasOperand() && this.lastPressWasUnaryValue) {
      this.line.removeOperand();
      this.clearUnaryRecord();
    }
    this.displayValue = !this.waitingForOperandValue && this.displayValue.length > 1 ?
      this.displayValue.substring(0, this.displayValue.length - 1) : '0';
    this.currentNumber = Number(this.displayValue);
    this.syncExactFromDisplay();
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private toggleSign(): void {
    if (!this.expressionSticky) this.clearCommittedExpression();
    if (this.expEnteringValue) {
      this.expExponentNegativeValue = !this.expExponentNegativeValue;
      this.expCommitDisplay();
      return;
    }
    if (this.lastPressWasUnaryValue && this.line.hasOperand()) {
      this.line.prefixOperand('−');
      this.setDecimalResult(this.exactValue.negated());
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      return;
    }
    if (this.displayValue !== '0') {
      this.displayValue = this.displayValue.startsWith('-') ? this.displayValue.substring(1) : '-' + this.displayValue;
      this.currentNumber = Number(this.displayValue);
      this.syncExactFromDisplay();
    }
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  /**
   * 百分号（对齐原版）：
   * - 待定运算符为 + / − 时取左操作数的百分比（200 + 10% → 200 + 20）；
   * - 其余情况按除以 100 处理（200 × 10% → 200 × 0.1）；
   * 百分比值直接替换表达式行里的当前操作数。
   */
  private applyPercent(): void {
    this.commitExpEntry();
    const hundred: Decimal | null = Decimal.fromString('100');
    if (hundred === null) return;
    let percent: Decimal | null = null;
    if (this.pendingOperatorValue === '+' || this.pendingOperatorValue === '−') {
      percent = Decimal.divide(Decimal.multiply(this.storedExactValue, this.exactValue), hundred);
    } else {
      percent = Decimal.divide(this.exactValue, hundred);
    }
    if (percent !== null) {
      this.setDecimalResult(percent);
    } else {
      this.setNumberResult(this.currentNumber / 100);
    }
    if (this.line.hasOperand()) {
      this.line.setOperandText(this.displayValue);
    } else {
      this.line.addOperand(this.displayValue);
    }
    this.expressionShown = '';
    this.expressionSticky = false;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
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
      if (this.exprMode) {
        this.clearEntryInExprMode();
      } else {
        this.prepareOperandInput();
      }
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
    this.historyEntries = [];
  }

  removeHistoryAt(index: number): void {
    if (index >= 0 && index < this.historyEntries.length) {
      this.historyEntries.splice(index, 1);
    }
  }

  /**
   * 恢复历史条目（对齐原版）：主显示取结果，表达式行显示已结算表达式（含 "="），
   * 之后可直接按运算符继续计算，或输入数字开始新算式。
   */
  restoreHistoryItem(index: number): void {
    const entry: HistoryEntry = this.historyEntries[index];
    if (entry === undefined) return;
    this.commitExpEntry();
    this.line.clear();
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    this.exprGroupStarts = [];
    this.exprOperandInLine = false;
    this.exprInvalid = false;
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.storedDisplayText = '0';
    this.repeatOperator = '';
    this.repeatOperand = '';
    this.displayValue = entry.result;
    this.currentNumber = Number(entry.result);
    const parsed: Decimal | null = Decimal.fromString(entry.result);
    this.exactValue = parsed === null ? Decimal.zero() : parsed;
    this.expressionShown = entry.expression;
    this.expressionSticky = true;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  /** 一元运算的显示名（与按键标签可能不同：√x → √、1/x → 1/） */
  private unaryDisplayName(label: string): string {
    if (label === '√x') return '√';
    if (label === '∛x') return '∛';
    if (label === '1/x') return '1/';
    return label;
  }

  /**
   * 一元运算：把当前操作数加入表达式行并包裹成函数记法（sin(30)、x²(sin(30))），
   * 连续一元运算按原版继续向外嵌套。
   */
  private applyUnary(label: string, unary: UnaryOp): void {
    this.commitExpEntry();
    if (this.pendingOperatorValue !== '' && this.waitingForOperandValue && !this.line.hasOperand()) {
      // 运算符后直接按一元键：复制左操作数作为当前操作数（原版 5 + √ → 5 + √(5)）
      this.line.addOperand(this.localized(this.displayValue));
    }
    if (!this.line.hasOperand()) {
      if (this.isErrorDisplay()) return;
      this.line.addOperand(this.localized(this.displayValue));
    }
    const exactResult: Decimal | null = this.exactUnary(label, this.exactValue);
    if (exactResult !== null) {
      this.setDecimalResult(exactResult);
      this.line.wrapOperand(this.unaryDisplayName(label));
      this.lastPressWasUnaryValue = true;
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = false;
      this.expressionShown = '';
      this.expressionSticky = false;
      return;
    }
    this.currentNumber = unary(this.currentNumber);
    const valid: boolean = isFinite(this.currentNumber) && !isNaN(this.currentNumber);
    this.displayValue = this.formatResultText(this.currentNumber);
    const exact: Decimal | null = Decimal.fromNumber(this.currentNumber);
    this.exactValue = exact === null ? Decimal.zero() : exact;
    if (valid) {
      this.line.wrapOperand(this.unaryDisplayName(label));
    }
    this.lastPressWasUnaryValue = valid;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private clearUnaryRecord(): void {
    this.lastPressWasUnaryValue = false;
  }

  private isErrorDisplay(): boolean {
    return this.isErrorText(this.displayValue);
  }

  private isErrorText(text: string): boolean {
    return text === 'ERR_DIV_BY_ZERO' || text === 'ERR_INVALID_INPUT' || text === 'ERR_SYNTAX';
  }

  private showCommittedExpression(expression: string, sticky: boolean): void {
    this.expressionShown = expression;
    this.expressionSticky = sticky;
  }

  private clearCommittedExpression(): void {
    this.expressionShown = '';
    this.expressionSticky = false;
  }

  private commitLine(expression: string, result: string): void {
    if (this.isErrorText(result)) return;
    this.historyEntries = [new HistoryEntry(expression, this.localized(result)), ...this.historyEntries].slice(0, 20);
  }

  /** 本地化回调：由视图层注入（引擎保持纯 TS，不依赖资源系统）。
   * 用于历史记录、表达式行等复合字符串中错误令牌的本地化。
   * 未注入或令牌不识别时原样返回。 */
  setLocalizer(fn: ((token: string) => string) | null): void {
    this.localizer = fn;
  }

  private localizer: ((token: string) => string) | null = null;

  private localized(token: string): string {
    if (this.localizer === null) return token;
    return this.localizer(token);
  }

  /**
   * 二元运算符按下（对齐原版）：
   * - 标准模式在连算时结算上一步并落一条历史，随后以结果为新左操作数重新起行；
   * - 科学模式把操作数与运算符追加到同一算式，只在等号时结算。
   */
  private beginOperator(label: string): void {
    this.commitExpEntry();
    if (this.pendingOperatorValue === '') {
      if (!this.line.hasOperand() && !this.lastPressWasUnaryValue) {
        this.line.addOperand(this.localized(this.displayValue));
      }
      this.line.addBinOp(label);
      this.expressionShown = '';
      this.expressionSticky = false;
      this.storedValueValue = this.currentNumber;
      this.storedExactValue = this.exactValue;
      this.storedDisplayText = this.localized(this.displayValue);
      this.pendingOperatorValue = label;
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = true;
      this.clearUnaryRecord();
      return;
    }
    if (this.lastPressWasOperatorValue) {
      this.line.replaceBinOp(label);
      this.pendingOperatorValue = label;
      return;
    }
    if (!this.lastPressWasUnaryValue && !this.line.hasOperand()) {
      this.line.addOperand(this.localized(this.displayValue));
    }
    const operator: string = this.pendingOperatorValue;
    const rightExact: Decimal = this.exactValue;
    const rightValue: number = this.currentNumber;
    const exact: Decimal | null = this.computeResult(operator, this.storedExactValue, this.storedValueValue, rightExact, rightValue);
    if (exact === null) {
      this.failCalculation();
      return;
    }
    if (this.standardMode) {
      this.line.appendEquals();
      const expressionText: string = this.line.expressionText();
      this.line.clear();
      this.setDecimalResult(exact);
      this.commitLine(expressionText, this.displayValue);
      this.line.addOperand(this.localized(this.displayValue));
      this.line.addBinOp(label);
      this.expressionShown = '';
      this.expressionSticky = false;
      this.storedValueValue = this.currentNumber;
      this.storedExactValue = this.exactValue;
      this.storedDisplayText = this.localized(this.displayValue);
      this.pendingOperatorValue = label;
      this.waitingForOperandValue = true;
      this.lastPressWasOperatorValue = true;
      this.clearUnaryRecord();
      return;
    }
    this.setDecimalResult(exact);
    this.line.addBinOp(label);
    this.storedValueValue = this.currentNumber;
    this.storedExactValue = this.exactValue;
    this.storedDisplayText = this.localized(this.displayValue);
    this.pendingOperatorValue = label;
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = true;
    this.clearUnaryRecord();
  }

  private pressEquals(): void {
    this.commitExpEntry();
    if (this.pendingOperatorValue !== '') {
      this.finishPendingCalculation();
      return;
    }
    if (this.line.hasOperand()) {
      this.finishWithCurrentOperand();
      return;
    }
    if (this.repeatOperator !== '') {
      this.applyRepeatedOperation(false);
      return;
    }
    this.line.addOperand(this.localized(this.displayValue));
    this.finishWithCurrentOperand();
  }

  /** 有待定运算符的等号结算（含 2 + = 的重复左操作数语义） */
  private finishPendingCalculation(): void {
    const operator: string = this.pendingOperatorValue;
    let rightExact: Decimal = this.exactValue;
    let rightValue: number = this.currentNumber;
    if (!this.lastPressWasUnaryValue && !this.line.hasOperand()) {
      if (this.waitingForOperandValue) {
        rightExact = this.storedExactValue;
        rightValue = this.storedValueValue;
        this.line.addOperand(this.localized(this.storedDisplayText));
      } else {
        this.line.addOperand(this.localized(this.displayValue));
      }
    }
    const exact: Decimal | null = this.computeResult(operator, this.storedExactValue, this.storedValueValue, rightExact, rightValue);
    if (exact === null) {
      this.failCalculation();
      return;
    }
    this.line.appendEquals();
    const expressionText: string = this.line.expressionText();
    this.line.clear();
    this.setDecimalResult(exact);
    this.commitLine(expressionText, this.displayValue);
    this.showCommittedExpression(expressionText, false);
    this.repeatOperator = operator;
    this.repeatOperand = this.formatDecimal(rightExact);
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  /** 无待定运算符、表达式行已有操作数（一元算式 / 恢复的历史）时按等号结算 */
  private finishWithCurrentOperand(): void {
    if (this.repeatOperator !== '') {
      this.applyRepeatedOperation(true);
      return;
    }
    this.line.appendEquals();
    const expressionText: string = this.line.expressionText();
    this.line.clear();
    this.commitLine(expressionText, this.displayValue);
    this.showCommittedExpression(expressionText, false);
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  /** 连续等号：把最近一次二元运算重复作用在当前显示值上 */
  private applyRepeatedOperation(operandInLine: boolean): void {
    const rightExact: Decimal | null = Decimal.fromString(this.repeatOperand);
    if (rightExact === null) {
      this.line.appendEquals();
      const text: string = this.line.expressionText();
      this.line.clear();
      this.commitLine(text, this.displayValue);
      this.showCommittedExpression(text, false);
      return;
    }
    if (!operandInLine) {
      this.line.addOperand(this.localized(this.displayValue));
    }
    this.line.addBinOp(this.repeatOperator);
    this.line.addOperand(this.repeatOperand);
    const exact: Decimal | null = this.computeResult(this.repeatOperator, this.exactValue, this.currentNumber, rightExact, Number(this.repeatOperand));
    if (exact === null) {
      this.failCalculation();
      return;
    }
    this.line.appendEquals();
    const expressionText: string = this.line.expressionText();
    this.line.clear();
    this.setDecimalResult(exact);
    this.commitLine(expressionText, this.displayValue);
    this.showCommittedExpression(expressionText, false);
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private computeResult(operator: string, leftExact: Decimal, leftValue: number,
    rightExact: Decimal, rightValue: number): Decimal | null {
    const exact: Decimal | null = decimalApply(operator, leftExact, rightExact);
    if (exact !== null) return exact;
    if (operator === '÷' && rightExact.isZero()) return null;
    const op = this.binaryOps.get(operator);
    if (op === undefined) return null;
    const value: number = op(leftValue, rightValue);
    if (!isFinite(value) || isNaN(value)) return null;
    return Decimal.fromNumber(value);
  }

  private failCalculation(): void {
    this.displayValue = 'ERR_DIV_BY_ZERO';
    this.currentNumber = NaN;
    this.exactValue = Decimal.zero();
    this.line.clear();
    this.clearCommittedExpression();
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
    this.storedExactValue = Decimal.zero();
    this.waitingForOperandValue = true;
    this.lastPressWasOperatorValue = false;
    this.clearUnaryRecord();
  }

  private formatResultText(value: number): string {
    if (isNaN(value) || !isFinite(value)) return 'ERR_DIV_BY_ZERO';
    return this.format(value);
  }

  private format(value: number): string {
    const exact: Decimal | null = Decimal.fromNumber(value);
    if (exact === null) return 'ERR_INVALID_INPUT';
    return this.formatDecimal(exact);
  }

  /** 十进制值的显示表示；F-E 模式下强制科学计数法 */
  private formatDecimal(value: Decimal): string {
    return formatExact(value, this.scientificNotationValue);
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
