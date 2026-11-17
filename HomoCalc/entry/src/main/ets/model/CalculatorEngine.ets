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
}

export class CalculatorEngine {
  private displayValue: string = '0';
  private currentNumber: number = 0;
  private expressionValue: string = '';
  private historyValues: string[] = [];
  private memoryValues: number[] = [];
  private hasMemoryValue: boolean = false;
  private pendingOperatorValue: string = '';
  private storedValueValue: number = 0;
  private waitingForOperandValue: boolean = true;
  private angleModeValue: string = 'DEG';
  private scientificNotationValue: boolean = false;
  private exprTokens: string[] = [];
  private exprMode: boolean = false;
  private openGroups: number = 0;

  get angleMode(): string {
    return this.angleModeValue;
  }

  getSnapshot(): CalculatorSnapshot {
    return {
      display: this.displayValue,
      expression: this.expressionValue,
      history: this.historyValues.slice(),
      memory: this.memoryValues.length > 0 ? this.memoryValues[this.memoryValues.length - 1] : 0,
      memoryStack: this.memoryValues.slice(),
      hasMemory: this.hasMemoryValue,
      pendingOperator: this.pendingOperatorValue,
      storedValue: this.storedValueValue,
      waitingForOperand: this.waitingForOperandValue
    };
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
    if (label === 'π') {
      this.displayValue = this.format(Math.PI);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'e') {
      this.displayValue = this.format(Math.E);
      this.waitingForOperandValue = true;
      return;
    }
    const value: number = this.currentNumber;
    if (label === 'nPr') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'nPr';
      this.expressionValue = this.displayValue + ' nPr';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'nCr') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'nCr';
      this.expressionValue = this.displayValue + ' nCr';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'sinh' || label === 'cosh' || label === 'tanh' ||
        label === 'sech' || label === 'csch' || label === 'coth' ||
        label === 'sinh⁻¹' || label === 'cosh⁻¹' || label === 'tanh⁻¹' ||
        label === 'sech⁻¹' || label === 'csch⁻¹' || label === 'coth⁻¹') {
      this.currentNumber = this.hyperbolic(label, value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'floor' || label === 'ceil' || label === 'rand') {
      if (label === 'floor') this.currentNumber = Math.floor(value);
      if (label === 'ceil') this.currentNumber = Math.ceil(value);
      if (label === 'rand') this.currentNumber = Math.random();
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '2ˣ') {
      this.currentNumber = Math.pow(2, value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'xʸ') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'xʸ';
      this.expressionValue = this.displayValue + ' xʸ';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'mod') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'mod';
      this.expressionValue = this.displayValue + ' mod';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'ʸ√x') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'ʸ√x';
      this.expressionValue = this.displayValue + ' ʸ√x';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'logᵧ') {
      this.storedValueValue = value;
      this.pendingOperatorValue = 'logᵧ';
      this.expressionValue = this.displayValue + ' logᵧ';
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'sin' || label === 'cos' || label === 'tan' ||
        label === 'sec' || label === 'csc' || label === 'cot' ||
        label === 'sin⁻¹' || label === 'cos⁻¹' || label === 'tan⁻¹' ||
        label === 'sec⁻¹' || label === 'csc⁻¹' || label === 'cot⁻¹') {
      this.currentNumber = this.trigonometric(label, value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'ln') {
      this.currentNumber = value > 0 ? Math.log(value) : NaN;
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'log') {
      this.currentNumber = value > 0 ? Math.log10(value) : NaN;
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'x²' || label === 'x³' || label === '√x' || label === '∛x' || label === '1/x') {
      if (label === 'x²') this.currentNumber = value * value;
      if (label === 'x³') this.currentNumber = value * value * value;
      if (label === '√x') this.currentNumber = value < 0 ? NaN : Math.sqrt(value);
      if (label === '∛x') this.currentNumber = Math.cbrt(value);
      if (label === '1/x') this.currentNumber = value === 0 ? NaN : 1 / value;
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'x!') {
      if (value < 0 || !Number.isInteger(value) || value > 170) {
        this.displayValue = '无效输入';
        this.currentNumber = NaN;
      } else {
        let factorial: number = 1;
        for (let i = 2; i <= value; i++) factorial *= i;
        this.currentNumber = factorial;
        this.displayValue = this.format(factorial);
      }
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '10ˣ') {
      this.currentNumber = Math.pow(10, value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'eˣ') {
      this.currentNumber = Math.exp(value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'abs') {
      this.currentNumber = Math.abs(value);
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
    }
  }

  pressParenthesis(open: boolean): void {
    if (open) this.openParenthesis();
    else this.closeParenthesis();
  }

  private openParenthesis(): void {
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
      const firstOperand: string = this.displayValue;
      const operator: string = this.pendingOperatorValue;
      this.exprTokens = [firstOperand, operator, '('];
      this.expressionValue = firstOperand + ' ' + operator + ' (';
      this.openGroups = 1;
      this.exprMode = true;
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.currentNumber = 0;
      this.waitingForOperandValue = true;
      this.displayValue = '0';
      return;
    }
    if (this.displayValue !== '0' && this.displayValue !== '' && !this.waitingForOperandValue) {
      this.exprTokens = [this.displayValue, '×', '('];
      this.expressionValue = this.displayValue + ' × (';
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
    if (label >= '0' && label <= '9') {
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
    if (label === '÷' || label === '×' || label === '−' || label === '+' || label === 'xʸ' || label === 'mod') {
      this.exprTokens.push(label);
      this.expressionValue = this.exprTokens.join(' ');
      this.waitingForOperandValue = false;
      return;
    }
    if (label === '1/x' || label === 'x²' || label === '√x') {
      this.applyExprUnaryStandard(label);
      return;
    }
    this.applyExprUnaryScientific(label);
  }

  private appendExprChar(ch: string): void {
    if (this.exprTokens.length === 0) {
      this.exprTokens.push(ch);
    } else {
      const last: string = this.exprTokens[this.exprTokens.length - 1];
      if (this.isNumberToken(last)) {
        if (ch === '.' && last.includes('.')) return;
        this.exprTokens[this.exprTokens.length - 1] = last + ch;
      } else {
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

  private applyExprUnaryStandard(label: string): void {
    const value: number = Number(this.currentExprToken());
    let result: number = value;
    if (label === '1/x') result = value === 0 ? NaN : 1 / value;
    if (label === 'x²') result = value * value;
    if (label === '√x') result = value < 0 ? NaN : Math.sqrt(value);
    this.exprTokens.push(this.format(result));
    this.displayValue = this.currentExprToken();
    this.expressionValue = this.exprTokens.join(' ');
    this.waitingForOperandValue = true;
  }

  private applyExprUnaryScientific(label: string): void {
    const value: number = Number(this.currentExprToken());
    let result: number = value;
    if (label === 'x³') result = value * value * value;
    if (label === '∛x') result = Math.cbrt(value);
    if (label === 'sin' || label === 'cos' || label === 'tan' ||
        label === 'sec' || label === 'csc' || label === 'cot' ||
        label === 'sin⁻¹' || label === 'cos⁻¹' || label === 'tan⁻¹' ||
        label === 'sec⁻¹' || label === 'csc⁻¹' || label === 'cot⁻¹') {
      result = this.trigonometric(label, value);
    }
    if (label === 'sinh' || label === 'cosh' || label === 'tanh' ||
        label === 'sech' || label === 'csch' || label === 'coth' ||
        label === 'sinh⁻¹' || label === 'cosh⁻¹' || label === 'tanh⁻¹' ||
        label === 'sech⁻¹' || label === 'csch⁻¹' || label === 'coth⁻¹') {
      result = this.hyperbolic(label, value);
    }
    if (label === 'ln') result = value > 0 ? Math.log(value) : NaN;
    if (label === 'log') result = value > 0 ? Math.log10(value) : NaN;
    if (label === '10ˣ') result = Math.pow(10, value);
    if (label === 'eˣ') result = Math.exp(value);
    if (label === '2ˣ') result = Math.pow(2, value);
    if (label === 'abs') result = Math.abs(value);
    if (label === 'x!') {
      if (value < 0 || !Number.isInteger(value) || value > 170) result = NaN;
      else result = this.factorialOf(value);
    }
    this.exprTokens.push(this.format(result));
    this.displayValue = this.currentExprToken();
    this.expressionValue = this.exprTokens.join(' ');
    this.waitingForOperandValue = true;
  }

  private evaluateExpression(): void {
    const tokens: string[] = this.exprTokens.slice();
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    const evaluator: ExprEvaluator = new ExprEvaluator(tokens);
    const result: number = evaluator.evaluate();
    const formatted: string = isNaN(result) ? '无法除以零' : this.format(result);
    const expressionText: string = tokens.join(' ');
    this.displayValue = formatted;
    this.historyValues = [expressionText + ' = ' + formatted, ...this.historyValues].slice(0, 20);
    this.expressionValue = '';
    this.pendingOperatorValue = '';
    this.storedValueValue = 0;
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
    if (label >= '0' && label <= '9') {
      this.displayValue = this.waitingForOperandValue || this.displayValue === '0' ? label : this.displayValue + label;
      this.currentNumber = Number(this.displayValue);
      this.waitingForOperandValue = false;
      return;
    }
    if (label === '.') {
      if (this.waitingForOperandValue) {
        this.displayValue = '0.';
        this.currentNumber = 0;
        this.waitingForOperandValue = false;
      } else if (!this.displayValue.includes('.')) {
        this.displayValue += '.';
      }
      return;
    }
    if (label === 'C') {
      this.displayValue = '0';
      this.currentNumber = 0;
      this.expressionValue = '';
      this.pendingOperatorValue = '';
      this.storedValueValue = 0;
      this.waitingForOperandValue = true;
      return;
    }
    if (label === 'CE') {
      this.displayValue = '0';
      this.currentNumber = 0;
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '⌫') {
      this.displayValue = !this.waitingForOperandValue && this.displayValue.length > 1 ?
        this.displayValue.substring(0, this.displayValue.length - 1) : '0';
      this.currentNumber = Number(this.displayValue);
      return;
    }
    if (label === '±') {
      if (this.displayValue !== '0') {
        this.displayValue = this.displayValue.startsWith('-') ? this.displayValue.substring(1) : '-' + this.displayValue;
        this.currentNumber = Number(this.displayValue);
      }
      return;
    }
    if (label === '%') {
      this.currentNumber = Number(this.displayValue) / 100;
      this.displayValue = this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '1/x' || label === 'x²' || label === '√x') {
      if (label === '1/x') this.currentNumber = this.currentNumber === 0 ? NaN : 1 / this.currentNumber;
      if (label === 'x²') this.currentNumber = this.currentNumber * this.currentNumber;
      if (label === '√x') this.currentNumber = this.currentNumber < 0 ? NaN : Math.sqrt(this.currentNumber);
      this.displayValue = isNaN(this.currentNumber) ? '无法除以零' : this.format(this.currentNumber);
      this.waitingForOperandValue = true;
      return;
    }
    if (label === '=') {
      this.calculate();
      return;
    }
    if (label === '÷' || label === '×' || label === '−' || label === '+') {
      if (this.pendingOperatorValue !== '' && !this.waitingForOperandValue) this.calculate();
      this.storedValueValue = this.currentNumber;
      this.pendingOperatorValue = label;
      this.expressionValue = this.displayValue + ' ' + label;
      this.waitingForOperandValue = true;
    }
  }

  toggleScientificNotation(): void {
    this.scientificNotationValue = !this.scientificNotationValue;
    this.displayValue = this.format(this.currentNumber);
  }

  memoryStore(): void {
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
      const value: number = this.memoryValues[this.memoryValues.length - 1];
      this.currentNumber = value;
      this.displayValue = this.format(value);
      this.waitingForOperandValue = true;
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
    const separator: string = ' = ';
    const separatorIndex: number = entry.lastIndexOf(separator);
    if (separatorIndex >= 0) {
      this.displayValue = entry.substring(separatorIndex + separator.length);
      this.expressionValue = entry.substring(0, separatorIndex);
      this.waitingForOperandValue = true;
    }
  }

  private calculate(): void {
    if (this.pendingOperatorValue === '') return;
    const right: number = this.currentNumber;
    let result: number = this.storedValueValue;
    if (this.pendingOperatorValue === '+') result = this.storedValueValue + right;
    if (this.pendingOperatorValue === '−') result = this.storedValueValue - right;
    if (this.pendingOperatorValue === '×') result = this.storedValueValue * right;
    if (this.pendingOperatorValue === 'xʸ') result = Math.pow(this.storedValueValue, right);
    if (this.pendingOperatorValue === 'mod') result = right === 0 ? NaN : this.storedValueValue % right;
    if (this.pendingOperatorValue === 'nPr') result = right > this.storedValueValue ? NaN : this.permutation(this.storedValueValue, right);
    if (this.pendingOperatorValue === 'nCr') result = right > this.storedValueValue ? NaN : this.combination(this.storedValueValue, right);
    if (this.pendingOperatorValue === 'ʸ√x') result = right === 0 ? NaN : Math.pow(this.storedValueValue, 1 / right);
    if (this.pendingOperatorValue === 'logᵧ') result = this.storedValueValue <= 0 || right <= 0 || this.storedValueValue === 1 ? NaN : Math.log(this.storedValueValue) / Math.log(right);
    if (this.pendingOperatorValue === '÷') result = right === 0 ? NaN : this.storedValueValue / right;
    this.currentNumber = result;
    this.displayValue = isNaN(result) ? '无法除以零' : this.format(result);
    this.historyValues = [this.expressionValue + ' ' + this.format(right) + ' = ' + this.displayValue, ...this.historyValues].slice(0, 20);
    this.expressionValue = '';
    this.pendingOperatorValue = '';
    this.waitingForOperandValue = true;
  }

  private format(value: number): string {
    if (this.scientificNotationValue && value !== 0) return value.toExponential(6);
    if (!isFinite(value)) return '无效输入';
    if (Number.isInteger(value)) return value.toString();
    // 15位有效数字消除 IEEE754 浮点尾数（0.1+0.2=0.30000000000000004 → 0.3）
    const p = parseFloat(value.toPrecision(15));
    if (Number.isInteger(p)) return p.toString();
    const s = p.toFixed(10);
    return s.replace(/0+$/, '').replace(/\.$/, '');
  }

}

class ExprEvaluator {
  private tokens: string[] = [];
  private pos: number = 0;

  constructor(tokens: string[]) {
    this.tokens = tokens;
  }

  evaluate(): number {
    if (this.tokens.length === 0) return NaN;
    const result: number = this.evalAddSub();
    return result;
  }

  private evalAddSub(): number {
    let left: number = this.evalMulDiv();
    while (this.pos < this.tokens.length && (this.tokens[this.pos] === '+' || this.tokens[this.pos] === '−')) {
      const op: string = this.tokens[this.pos];
      this.pos++;
      const right: number = this.evalMulDiv();
      if (op === '+') left = left + right;
      else left = left - right;
    }
    return left;
  }

  private evalMulDiv(): number {
    let left: number = this.evalPowerMod();
    while (this.pos < this.tokens.length && (this.tokens[this.pos] === '×' || this.tokens[this.pos] === '÷')) {
      const op: string = this.tokens[this.pos];
      this.pos++;
      const right: number = this.evalPowerMod();
      if (op === '×') left = left * right;
      else left = right === 0 ? NaN : left / right;
    }
    return left;
  }

  private evalPowerMod(): number {
    let left: number = this.evalAtom();
    while (this.pos < this.tokens.length && (this.tokens[this.pos] === 'xʸ' || this.tokens[this.pos] === 'mod')) {
      const op: string = this.tokens[this.pos];
      this.pos++;
      const right: number = this.evalAtom();
      if (op === 'xʸ') left = Math.pow(left, right);
      else left = right === 0 ? NaN : left % right;
    }
    return left;
  }

  private evalAtom(): number {
    if (this.pos >= this.tokens.length) return NaN;
    const token: string = this.tokens[this.pos];
    if (token === '(') {
      this.pos++;
      const value: number = this.evalAddSub();
      if (this.pos < this.tokens.length && this.tokens[this.pos] === ')') this.pos++;
      return value;
    }
    if (token === '−') {
      this.pos++;
      return -this.evalAtom();
    }
    this.pos++;
    return Number(token);
  }
}
