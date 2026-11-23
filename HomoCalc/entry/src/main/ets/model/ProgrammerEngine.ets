import { HistoryMemoryCapable } from './HistoryMemoryCapable';

export interface ProgrammerSnapshot {
  display: string;
  expression: string;
  history: string[];
  radix: number;
  bitWidth: number;
  hexEnabled: boolean;
  bits: number[];
  hexValue: string;
  decValue: string;
  octValue: string;
  binValue: string;
  memoryStack: string[];
  hasMemory: boolean;
}

interface ProgToken {
  kind: string;
  num: bigint;
  op: string;
}

export class ProgrammerEngine implements HistoryMemoryCapable {
  private currentValue: bigint = 0n;
  private storedValue: bigint = 0n;
  private pendingOperatorValue: string = '';
  private waitingForOperand: boolean = true;
  private radixValue: number = 10;
  private bitWidthValue: number = 64;
  private historyValues: string[] = [];
  private expressionValue: string = '';
  private inputBuffer: string = '';
  private lastOperator: string = '';
  private lastOperand: bigint = 0n;
  private exprTokens: string[] = [];
  private exprMode: boolean = false;
  private openGroups: number = 0;
  private exprPos: number = 0;
  private waitingForExprOperand: boolean = false;
  // 记忆栈：与标准/科学模式语义一致，值按当前位宽掩码存储
  private memoryValues: bigint[] = [];
  // 进位标志：带进位旋转循环移位（RolC/RorC）使用并更新，C 键清零
  private carryValue: bigint = 0n;

  getSnapshot(): ProgrammerSnapshot {
    const value: bigint = this.currentDisplayValue();
    return {
      display: this.formatDisplay(),
      expression: this.expressionValue,
      history: this.historyValues.slice(),
      radix: this.radixValue,
      bitWidth: this.bitWidthValue,
      hexEnabled: this.radixValue === 16,
      bits: this.toBitArray(),
      hexValue: this.formatRadix(value, 16),
      decValue: this.formatRadix(value, 10),
      octValue: this.formatRadix(value, 8),
      binValue: this.formatRadix(value, 2),
      memoryStack: this.memoryDisplayStack(),
      hasMemory: this.memoryValues.length > 0
    };
  }

  private mask(): bigint {
    return (1n << BigInt(this.bitWidthValue)) - 1n;
  }

  private applyMask(value: bigint): bigint {
    return value & this.mask();
  }

  private toSigned(value: bigint): bigint {
    const masked: bigint = value & this.mask();
    const signBit: bigint = 1n << BigInt(this.bitWidthValue - 1);
    if (masked & signBit) {
      return masked - (this.mask() + 1n);
    }
    return masked;
  }

  private formatDisplay(): string {
    if (this.inputBuffer !== '') {
      return this.formatRadix(this.parseInput(), this.radixValue);
    }
    return this.formatRadix(this.currentValue & this.mask(), this.radixValue);
  }

  private formatRadix(value: bigint, radix: number): string {
    const masked: bigint = value & this.mask();
    if (radix === 10) {
      const signed: bigint = this.toSigned(masked);
      return signed.toString(10);
    }
    if (radix === 16) {
      return masked.toString(16).toUpperCase();
    }
    if (radix === 8) {
      return masked.toString(8);
    }
    if (radix === 2) {
      return masked.toString(2);
    }
    return masked.toString(10);
  }

  private parseInput(): bigint {
    if (this.inputBuffer === '') return 0n;
    const negative: boolean = this.inputBuffer.startsWith('-');
    const digits: string = negative ? this.inputBuffer.slice(1) : this.inputBuffer;
    if (digits === '') return 0n;
    let result: bigint = 0n;
    const base: bigint = BigInt(this.radixValue);
    for (let i = 0; i < digits.length; i++) {
      const digitVal: number = parseInt(digits[i], this.radixValue);
      if (isNaN(digitVal)) continue;
      result = result * base + BigInt(digitVal);
    }
    if (negative) result = -result;
    return this.applyMask(result);
  }

  private currentDisplayValue(): bigint {
    if (this.inputBuffer !== '') {
      return this.parseInput();
    }
    return this.currentValue & this.mask();
  }

  private digitValue(ch: string): number {
    let value: number = -1;
    if (ch >= '0' && ch <= '9') {
      value = ch.charCodeAt(0) - 48;
    } else if (ch >= 'a' && ch <= 'f') {
      value = ch.charCodeAt(0) - 87;
    } else if (ch >= 'A' && ch <= 'F') {
      value = ch.charCodeAt(0) - 55;
    }
    if (value >= this.radixValue) return -1;
    return value;
  }

  private parseRadixToken(token: string): bigint {
    const negative: boolean = token.startsWith('-');
    const digits: string = negative ? token.slice(1) : token;
    if (digits === '') return 0n;
    let result: bigint = 0n;
    const base: bigint = BigInt(this.radixValue);
    for (let i = 0; i < digits.length; i++) {
      const value: number = this.digitValue(digits[i]);
      if (value < 0) continue;
      result = result * base + BigInt(value);
    }
    if (negative) result = -result;
    return result;
  }

  private isNumberToken(token: string): boolean {
    if (token === '') return false;
    const body: string = token.startsWith('-') ? token.slice(1) : token;
    if (body === '') return false;
    for (let i = 0; i < body.length; i++) {
      if (this.digitValue(body[i]) < 0) return false;
    }
    return true;
  }

  private isProgOperator(token: string): boolean {
    return token === '+' || token === '−' || token === '×' || token === '÷' ||
      token === 'mod' || token === 'And' || token === 'Or' || token === 'Xor' ||
      token === 'Nand' || token === 'Nor' || token === 'Lsh' || token === 'Rsh' ||
      token === 'LshL' || token === 'RshL' ||
      token === 'Rol' || token === 'Ror' || token === 'RolC' || token === 'RorC';
  }

  inputDigit(digit: string): void {
    if (this.exprMode) {
      this.appendExprChar(digit);
      return;
    }
    if (this.waitingForOperand) {
      this.inputBuffer = digit;
      this.waitingForOperand = false;
      return;
    }
    if (this.inputBuffer === '0') {
      this.inputBuffer = digit;
    } else {
      this.inputBuffer += digit;
    }
    const parsed: bigint = this.parseInput();
    if (parsed > this.mask()) {
      this.inputBuffer = this.inputBuffer.slice(0, -1);
    }
  }

  setRadix(radix: number): void {
    if (radix !== 2 && radix !== 8 && radix !== 10 && radix !== 16) return;
    if (this.inputBuffer !== '') {
      this.currentValue = this.parseInput();
      this.inputBuffer = '';
    }
    this.radixValue = radix;
    this.waitingForOperand = true;
  }

  setBitWidth(width: number): void {
    if (width !== 64 && width !== 32 && width !== 16 && width !== 8) return;
    this.bitWidthValue = width;
    this.currentValue = this.applyMask(this.currentValue);
    this.storedValue = this.applyMask(this.storedValue);
    if (this.inputBuffer !== '') {
      const parsed: bigint = this.parseInput();
      this.currentValue = this.applyMask(parsed);
      this.inputBuffer = '';
    }
  }

  pressOperator(op: string): void {
    if (this.exprMode) {
      this.handleExprOperator(op);
      return;
    }
    if (this.inputBuffer !== '') {
      this.currentValue = this.parseInput();
      this.inputBuffer = '';
    }
    if (this.pendingOperatorValue !== '' && !this.waitingForOperand) {
      this.compute();
    }
    this.storedValue = this.currentValue;
    this.pendingOperatorValue = op;
    this.expressionValue = this.formatRadix(this.currentValue, this.radixValue) + ' ' + op;
    this.waitingForOperand = true;
  }

  pressEquals(): void {
    if (this.exprMode) {
      this.evaluateExprEquals();
      return;
    }
    if (this.pendingOperatorValue === '') return;
    const right: bigint = this.currentDisplayValue();
    this.expressionValue = this.formatRadix(this.storedValue, this.radixValue) + ' ' +
      this.pendingOperatorValue + ' ' + this.formatRadix(right, this.radixValue) + ' =';
    this.currentValue = this.computeBinary(this.storedValue, right, this.pendingOperatorValue);
    this.historyValues.unshift(this.expressionValue + ' ' + this.formatRadix(this.currentValue, this.radixValue));
    if (this.historyValues.length > 50) this.historyValues.pop();
    this.pendingOperatorValue = '';
    this.inputBuffer = '';
    this.waitingForOperand = true;
  }

  pressParenthesis(open: boolean): void {
    if (open) {
      this.openParenthesis();
    } else {
      this.closeParenthesis();
    }
  }

  private openParenthesis(): void {
    if (this.exprMode) {
      const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
      if (this.isNumberToken(last) || last === ')') this.exprTokens.push('×');
      this.exprTokens.push('(');
      this.openGroups++;
      this.waitingForExprOperand = true;
      this.expressionValue = this.exprTokens.join(' ');
      return;
    }
    this.exprTokens = ['('];
    this.expressionValue = '(';
    this.openGroups = 1;
    this.exprMode = true;
    this.currentValue = 0n;
    this.storedValue = 0n;
    this.pendingOperatorValue = '';
    this.inputBuffer = '';
    this.waitingForOperand = true;
  }

  private closeParenthesis(): void {
    if (!this.exprMode || this.openGroups <= 0) return;
    this.exprTokens.push(')');
    this.openGroups--;
    this.waitingForExprOperand = true;
    this.expressionValue = this.exprTokens.join(' ');
  }

  private appendExprChar(ch: string): void {
    if (this.exprTokens.length === 0 || this.waitingForExprOperand) {
      this.exprTokens.push(ch);
      this.waitingForExprOperand = false;
    } else {
      const last: string = this.exprTokens[this.exprTokens.length - 1];
      if (this.isNumberToken(last)) {
        this.exprTokens[this.exprTokens.length - 1] = last + ch;
      } else {
        this.exprTokens.push(ch);
      }
    }
    this.inputBuffer = this.currentExprNumberToken();
    this.waitingForOperand = false;
    this.expressionValue = this.exprTokens.join(' ');
  }

  private currentExprNumberToken(): string {
    if (this.exprTokens.length === 0) return '';
    const last: string = this.exprTokens[this.exprTokens.length - 1];
    if (this.isNumberToken(last)) return last;
    return '';
  }

  private commitExprOperand(): void {
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (this.isNumberToken(last) || last === ')') return;
    if (this.inputBuffer !== '') {
      this.exprTokens.push(this.inputBuffer);
      this.inputBuffer = '';
    }
  }

  private handleExprOperator(op: string): void {
    this.commitExprOperand();
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (this.isProgOperator(last)) {
      this.exprTokens[this.exprTokens.length - 1] = op;
    } else if (last === '(' && op === '−') {
      this.exprTokens.push('−');
    } else if (last !== '(' && last !== '') {
      this.exprTokens.push(op);
    }
    this.waitingForOperand = false;
    this.waitingForExprOperand = true;
    this.expressionValue = this.exprTokens.join(' ');
  }

  private evaluateExprEquals(): void {
    const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
    if (!this.isNumberToken(last) && last !== ')' && this.inputBuffer !== '') {
      this.exprTokens.push(this.inputBuffer);
      this.inputBuffer = '';
    }
    while (this.openGroups > 0) {
      this.exprTokens.push(')');
      this.openGroups--;
    }
    const rawTokens: string[] = this.exprTokens.slice();
    const expressionText: string = rawTokens.join(' ');
    const parsed: ProgToken[] = this.tokenizeExpr(rawTokens);
    this.exprPos = 0;
    let result: bigint = 0n;
    if (parsed.length > 0) {
      result = this.evalExprOr(parsed);
    }
    result = this.applyMask(result);
    const formatted: string = this.formatRadix(result, this.radixValue);
    this.historyValues.unshift(expressionText + ' = ' + formatted);
    if (this.historyValues.length > 50) this.historyValues.pop();
    this.currentValue = result;
    this.inputBuffer = '';
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    this.exprPos = 0;
    this.waitingForExprOperand = false;
    this.expressionValue = '';
    this.pendingOperatorValue = '';
    this.storedValue = 0n;
    this.waitingForOperand = true;
  }

  private tokenizeExpr(raw: string[]): ProgToken[] {
    const tokens: ProgToken[] = [];
    for (let i = 0; i < raw.length; i++) {
      const token: string = raw[i];
      if (token === '') continue;
      if (token === '(') {
        tokens.push(this.makeToken('lparen', 0n, ''));
      } else if (token === ')') {
        tokens.push(this.makeToken('rparen', 0n, ''));
      } else if (this.isProgOperator(token)) {
        tokens.push(this.makeToken('op', 0n, token));
      } else if (this.isNumberToken(token)) {
        let combined: string = token;
        while (i + 1 < raw.length && this.isNumberToken(raw[i + 1])) {
          combined += raw[i + 1];
          i++;
        }
        tokens.push(this.makeToken('num', this.parseRadixToken(combined), ''));
      }
    }
    return tokens;
  }

  private makeToken(kind: string, num: bigint, op: string): ProgToken {
    const token: ProgToken = { kind: kind, num: num, op: op };
    return token;
  }

  private peekExpr(tokens: ProgToken[]): string {
    if (this.exprPos >= tokens.length) return '';
    return tokens[this.exprPos].kind === 'op' ? tokens[this.exprPos].op : tokens[this.exprPos].kind;
  }

  private evalExprOr(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprXor(tokens);
    while (this.peekExpr(tokens) === 'Or' || this.peekExpr(tokens) === 'Nor') {
      const op: string = tokens[this.exprPos].op;
      this.exprPos++;
      const right: bigint = this.evalExprXor(tokens);
      left = this.computeBinary(left, right, op);
    }
    return left;
  }

  private evalExprXor(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprAnd(tokens);
    while (this.peekExpr(tokens) === 'Xor') {
      this.exprPos++;
      const right: bigint = this.evalExprAnd(tokens);
      left = this.computeBinary(left, right, 'Xor');
    }
    return left;
  }

  private evalExprAnd(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprAddSub(tokens);
    while (this.peekExpr(tokens) === 'And' || this.peekExpr(tokens) === 'Nand') {
      const op: string = tokens[this.exprPos].op;
      this.exprPos++;
      const right: bigint = this.evalExprAddSub(tokens);
      left = this.computeBinary(left, right, op);
    }
    return left;
  }

  private evalExprAddSub(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprShift(tokens);
    while (this.peekExpr(tokens) === '+' || this.peekExpr(tokens) === '−') {
      const op: string = tokens[this.exprPos].op;
      this.exprPos++;
      const right: bigint = this.evalExprShift(tokens);
      left = this.computeBinary(left, right, op);
    }
    return left;
  }

  private evalExprShift(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprMulDiv(tokens);
    while (this.peekExpr(tokens) === 'Lsh' || this.peekExpr(tokens) === 'Rsh' ||
      this.peekExpr(tokens) === 'LshL' || this.peekExpr(tokens) === 'RshL' ||
      this.peekExpr(tokens) === 'Rol' || this.peekExpr(tokens) === 'Ror' ||
      this.peekExpr(tokens) === 'RolC' || this.peekExpr(tokens) === 'RorC') {
      const op: string = tokens[this.exprPos].op;
      this.exprPos++;
      const right: bigint = this.evalExprMulDiv(tokens);
      left = this.computeBinary(left, right, op);
    }
    return left;
  }

  private evalExprMulDiv(tokens: ProgToken[]): bigint {
    let left: bigint = this.evalExprUnary(tokens);
    while (this.peekExpr(tokens) === '×' || this.peekExpr(tokens) === '÷' || this.peekExpr(tokens) === 'mod') {
      const op: string = tokens[this.exprPos].op;
      this.exprPos++;
      const right: bigint = this.evalExprUnary(tokens);
      left = this.computeBinary(left, right, op);
    }
    return left;
  }

  private evalExprUnary(tokens: ProgToken[]): bigint {
    if (this.exprPos >= tokens.length) return 0n;
    if (tokens[this.exprPos].kind === 'op' && tokens[this.exprPos].op === '−') {
      this.exprPos++;
      return this.applyMask(-this.evalExprUnary(tokens));
    }
    return this.evalExprAtom(tokens);
  }

  private evalExprAtom(tokens: ProgToken[]): bigint {
    if (this.exprPos >= tokens.length) return 0n;
    const token: ProgToken = tokens[this.exprPos];
    if (token.kind === 'lparen') {
      this.exprPos++;
      const value: bigint = this.evalExprOr(tokens);
      if (this.exprPos < tokens.length && tokens[this.exprPos].kind === 'rparen') this.exprPos++;
      return value;
    }
    if (token.kind === 'num') {
      this.exprPos++;
      return this.applyMask(token.num);
    }
    this.exprPos++;
    return 0n;
  }

  private compute(): void {
    const right: bigint = this.currentDisplayValue();
    this.currentValue = this.computeBinary(this.storedValue, right, this.pendingOperatorValue);
    this.inputBuffer = '';
  }

  private computeBinary(a: bigint, b: bigint, op: string): bigint {
    let result: bigint;
    if (op === '+') result = a + b;
    else if (op === '−') result = a - b;
    else if (op === '×') result = a * b;
    else if (op === '÷') {
      if (b === 0n) return 0n;
      const signedA: bigint = this.toSigned(a);
      const signedB: bigint = this.toSigned(b);
      if (signedB === 0n) return 0n;
      // BigInt 除法向零截断，与 Math.trunc 语义一致；经 Number 中转会把 >2^53 的操作数截断
      result = signedA / signedB;
    }
    else if (op === 'mod') {
      if (b === 0n) return 0n;
      const signedA: bigint = this.toSigned(a);
      const signedB: bigint = this.toSigned(b);
      result = signedA % signedB;
    }
    else if (op === 'And') result = a & b;
    else if (op === 'Or') result = a | b;
    else if (op === 'Xor') result = a ^ b;
    else if (op === 'Nand') result = ~(a & b);
    else if (op === 'Nor') result = ~(a | b);
    else if (op === 'Lsh' || op === 'LshL') {
      // 进位记录移位前最高位；移位量达到位宽时结果为 0（同时避免超大移位量的内存开销）
      this.carryValue = (a >> BigInt(this.bitWidthValue - 1)) & 1n;
      if (b >= BigInt(this.bitWidthValue)) {
        result = 0n;
      } else {
        result = a << b;
      }
    }
    else if (op === 'Rsh') {
      // 算术右移：符号位传播（Windows 算术移位语义）
      this.carryValue = a & 1n;
      result = this.toSigned(a) >> b;
    }
    else if (op === 'RshL') {
      // 逻辑右移：零填充
      this.carryValue = a & 1n;
      result = a >> b;
    }
    else if (op === 'Rol') {
      this.carryValue = (a >> BigInt(this.bitWidthValue - 1)) & 1n;
      result = this.rotateLeft(a, b);
    }
    else if (op === 'Ror') {
      this.carryValue = a & 1n;
      result = this.rotateRight(a, b);
    }
    else if (op === 'RolC') result = this.rotateLeftCarry(a, b);
    else if (op === 'RorC') result = this.rotateRightCarry(a, b);
    else result = a;
    return this.applyMask(result);
  }

  private rotateLeft(value: bigint, shift: bigint): bigint {
    const width: bigint = BigInt(this.bitWidthValue);
    const s: bigint = shift % width;
    const mask: bigint = this.mask();
    return ((value << s) | (value >> (width - s))) & mask;
  }

  private rotateRight(value: bigint, shift: bigint): bigint {
    const width: bigint = BigInt(this.bitWidthValue);
    const s: bigint = shift % width;
    const mask: bigint = this.mask();
    return ((value >> s) | (value << (width - s))) & mask;
  }

  /** 带进位循环左移：值与进位组成 width+1 位环，最高位转出到进位，原进位转入最低位 */
  private rotateLeftCarry(value: bigint, shift: bigint): bigint {
    const width: bigint = BigInt(this.bitWidthValue);
    const ring: bigint = width + 1n;
    const s: bigint = shift % ring;
    const ringMask: bigint = (1n << ring) - 1n;
    const combined: bigint = ((value & this.mask()) << 1n) | (this.carryValue & 1n);
    const rotated: bigint = ((combined << s) | (combined >> (ring - s))) & ringMask;
    this.carryValue = rotated & 1n;
    return (rotated >> 1n) & this.mask();
  }

  /** 带进位循环右移：最低位转出到进位，原进位转入最高位 */
  private rotateRightCarry(value: bigint, shift: bigint): bigint {
    const width: bigint = BigInt(this.bitWidthValue);
    const ring: bigint = width + 1n;
    const s: bigint = shift % ring;
    const ringMask: bigint = (1n << ring) - 1n;
    const combined: bigint = ((value & this.mask()) << 1n) | (this.carryValue & 1n);
    const rotated: bigint = ((combined >> s) | (combined << (ring - s))) & ringMask;
    this.carryValue = rotated & 1n;
    return (rotated >> 1n) & this.mask();
  }

  pressNot(): void {
    if (this.exprMode) {
      this.commitExprOperand();
      return;
    }
    if (this.inputBuffer !== '') {
      this.currentValue = this.parseInput();
      this.inputBuffer = '';
    }
    this.currentValue = this.applyMask(~this.currentValue);
    this.waitingForOperand = true;
  }

  negate(): void {
    if (this.exprMode) {
      this.commitExprOperand();
      const last: string = this.exprTokens.length > 0 ? this.exprTokens[this.exprTokens.length - 1] : '';
      if (this.isNumberToken(last)) {
        this.exprTokens[this.exprTokens.length - 1] = last.startsWith('-') ? last.slice(1) : '-' + last;
        this.inputBuffer = this.exprTokens[this.exprTokens.length - 1];
      }
      this.expressionValue = this.exprTokens.join(' ');
      return;
    }
    if (this.inputBuffer !== '') {
      if (this.inputBuffer.startsWith('-')) {
        this.inputBuffer = this.inputBuffer.slice(1);
      } else {
        this.inputBuffer = '-' + this.inputBuffer;
      }
    } else {
      this.currentValue = this.applyMask(-this.toSigned(this.currentValue));
      this.waitingForOperand = true;
    }
  }

  toggleBit(index: number): void {
    const bitValue: bigint = 1n << BigInt(index);
    if (this.inputBuffer !== '') {
      this.currentValue = this.parseInput();
      this.inputBuffer = '';
    }
    this.currentValue = this.currentValue ^ bitValue;
    this.waitingForOperand = true;
  }

  toBitArray(): number[] {
    const bits: number[] = [];
    const masked: bigint = this.currentDisplayValue();
    for (let i = this.bitWidthValue - 1; i >= 0; i--) {
      const bit: bigint = (masked >> BigInt(i)) & 1n;
      bits.push(bit === 1n ? 1 : 0);
    }
    return bits;
  }

  private memoryDisplayStack(): string[] {
    const stack: string[] = [];
    for (const v of this.memoryValues) {
      stack.push(this.formatRadix(v, this.radixValue));
    }
    return stack;
  }

  memoryStore(): void {
    this.memoryValues.push(this.currentDisplayValue() & this.mask());
  }

  memoryClear(): void {
    this.memoryValues = [];
  }

  removeMemoryAt(index: number): void {
    if (index >= 0 && index < this.memoryValues.length) {
      this.memoryValues.splice(index, 1);
    }
  }

  memoryAdd(): void {
    const value: bigint = this.currentDisplayValue();
    if (this.memoryValues.length === 0) {
      this.memoryValues.push(value & this.mask());
    } else {
      const last: number = this.memoryValues.length - 1;
      this.memoryValues[last] = this.applyMask(this.memoryValues[last] + value);
    }
  }

  memorySubtract(): void {
    const value: bigint = this.currentDisplayValue();
    if (this.memoryValues.length === 0) {
      this.memoryValues.push(this.applyMask(-value));
    } else {
      const last: number = this.memoryValues.length - 1;
      this.memoryValues[last] = this.applyMask(this.memoryValues[last] - value);
    }
  }

  memoryRecall(): void {
    if (this.memoryValues.length === 0) return;
    this.currentValue = this.memoryValues[this.memoryValues.length - 1] & this.mask();
    this.inputBuffer = '';
    this.waitingForOperand = true;
  }

  /** 历史条目格式为“表达式 = 结果”，结果按记录时的进制解析回当前值 */
  restoreHistoryItem(index: number): void {
    const entry: string = this.historyValues[index];
    if (entry === undefined) return;
    const separator: string = ' = ';
    const separatorIndex: number = entry.lastIndexOf(separator);
    if (separatorIndex < 0) return;
    this.currentValue = this.applyMask(this.parseRadixToken(entry.substring(separatorIndex + separator.length)));
    this.inputBuffer = '';
    this.waitingForOperand = true;
  }

  backspace(): void {
    if (this.inputBuffer !== '' && this.inputBuffer.length > 1) {
      this.inputBuffer = this.inputBuffer.slice(0, -1);
    } else if (this.inputBuffer.length === 1) {
      this.inputBuffer = '';
      this.waitingForOperand = true;
    }
  }

  clearEntry(): void {
    this.inputBuffer = '';
    this.waitingForOperand = true;
  }

  clear(): void {
    this.currentValue = 0n;
    this.storedValue = 0n;
    this.pendingOperatorValue = '';
    this.inputBuffer = '';
    this.expressionValue = '';
    this.waitingForOperand = true;
    this.lastOperator = '';
    this.lastOperand = 0n;
    this.exprTokens = [];
    this.exprMode = false;
    this.openGroups = 0;
    this.exprPos = 0;
    this.waitingForExprOperand = false;
    this.carryValue = 0n;
  }

  clearHistory(): void {
    this.historyValues = [];
  }
}
