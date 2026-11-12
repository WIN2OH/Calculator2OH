export interface ProgrammerSnapshot {
  display: string;
  expression: string;
  history: string[];
  radix: number;
  bitWidth: number;
  hexEnabled: boolean;
  bits: number[];
}

export class ProgrammerEngine {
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

  getSnapshot(): ProgrammerSnapshot {
    return {
      display: this.formatDisplay(),
      expression: this.expressionValue,
      history: this.historyValues.slice(),
      radix: this.radixValue,
      bitWidth: this.bitWidthValue,
      hexEnabled: this.radixValue === 16,
      bits: this.toBitArray()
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

  inputDigit(digit: string): void {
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
      result = BigInt(Math.trunc(Number(signedA) / Number(signedB)));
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
    else if (op === 'Lsh') result = a << b;
    else if (op === 'Rsh') result = a >> b;
    else if (op === 'Rol') result = this.rotateLeft(a, b);
    else if (op === 'Ror') result = this.rotateRight(a, b);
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

  pressNot(): void {
    if (this.inputBuffer !== '') {
      this.currentValue = this.parseInput();
      this.inputBuffer = '';
    }
    this.currentValue = this.applyMask(~this.currentValue);
    this.waitingForOperand = true;
  }

  negate(): void {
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
  }

  clearHistory(): void {
    this.historyValues = [];
  }
}
