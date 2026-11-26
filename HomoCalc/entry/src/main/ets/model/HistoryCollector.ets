/**
 * 运行中算式收集器，复刻 Windows Calculator CEngine 的 CHistoryCollector 语义。
 *
 * 引擎在“结算边界”（按下二元运算符、一元运算、等号、百分号、关闭括号、CE 等）
 * 把当前操作数加入 tokens；正在输入的数字只更新主显示，不进入表达式行。
 * 因此 expressionText() 与 Windows 原版一样只显示已经参与运算的部分，
 * 历史条目也直接由该 token 行生成（表达式 + 结果两部分）。
 *
 * token 拼接规则对齐原版两行显示：二元运算符两侧留空格，括号内侧不留空格，
 * 一元函数写作 name(操作数)，等号紧贴表达式末尾（如 "2 + 3="）。
 */

const TOKEN_NUMBER: string = 'number';
const TOKEN_OPERATOR: string = 'operator';
const TOKEN_LPAREN: string = 'lparen';
const TOKEN_RPAREN: string = 'rparen';
const TOKEN_PREFIX: string = 'prefix';
const TOKEN_EQUALS: string = 'equals';

export class HistoryToken {
  text: string;
  kind: string;

  constructor(text: string, kind: string) {
    this.text = text;
    this.kind = kind;
  }
}

export class HistoryCollector {
  private tokens: HistoryToken[] = [];
  private operandStart: number = -1;
  private operandIsGroup: boolean = false;
  private binOpStart: number = -1;

  clear(): void {
    this.tokens = [];
    this.operandStart = -1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  isEmpty(): boolean {
    return this.tokens.length === 0;
  }

  hasOperand(): boolean {
    return this.operandStart >= 0;
  }

  /** 把操作数加入表达式行（结算边界调用；正在输入的数字不进入） */
  addOperand(text: string): void {
    this.tokens.push(new HistoryToken(text, TOKEN_NUMBER));
    this.operandStart = this.tokens.length - 1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  /** 用新文本替换当前操作数（百分号把操作数换成百分比值） */
  setOperandText(text: string): void {
    if (this.operandStart < 0) {
      this.addOperand(text);
      return;
    }
    this.tokens.length = this.operandStart;
    this.tokens.push(new HistoryToken(text, TOKEN_NUMBER));
    this.operandStart = this.tokens.length - 1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  /** 移除当前操作数（CE 清除输入、一元结果被新数字替换） */
  removeOperand(): void {
    if (this.operandStart < 0) return;
    this.tokens.length = this.operandStart;
    this.operandStart = -1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  addBinOp(label: string): void {
    this.tokens.push(new HistoryToken(label, TOKEN_OPERATOR));
    this.binOpStart = this.tokens.length - 1;
    this.operandStart = -1;
    this.operandIsGroup = false;
  }

  /** 连按运算符：只替换最近一个运算符 */
  replaceBinOp(label: string): void {
    if (this.binOpStart < 0) {
      this.addBinOp(label);
      return;
    }
    this.tokens[this.binOpStart].text = label;
  }

  /** 一元运算包裹当前操作数；括号分组不再额外加括号（√(2 + 3) 而不是 √((2 + 3))） */
  wrapOperand(name: string): void {
    if (this.operandStart < 0) return;
    if (this.operandIsGroup) {
      this.tokens.splice(this.operandStart, 0, new HistoryToken(name, TOKEN_PREFIX));
    } else {
      this.tokens.splice(this.operandStart, 0, new HistoryToken(name + '(', TOKEN_PREFIX));
      this.tokens.push(new HistoryToken(')', TOKEN_RPAREN));
    }
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  /** 前缀一元运算（正负号）不额外加括号：−√(9) */
  prefixOperand(name: string): void {
    if (this.operandStart < 0) return;
    this.tokens.splice(this.operandStart, 0, new HistoryToken(name, TOKEN_PREFIX));
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  /** 左括号入行，返回该括号在 token 数组中的下标（关闭括号时用） */
  openBrace(): number {
    this.tokens.push(new HistoryToken('(', TOKEN_LPAREN));
    this.operandStart = -1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
    return this.tokens.length - 1;
  }

  /** 右括号入行，整个括号分组成为当前操作数 */
  closeBrace(openIndex: number): void {
    this.tokens.push(new HistoryToken(')', TOKEN_RPAREN));
    this.operandStart = openIndex >= 0 ? openIndex : 0;
    this.operandIsGroup = true;
    this.binOpStart = -1;
  }

  /** 等号：紧贴表达式末尾，不与前一个 token 之间留空格 */
  appendEquals(): void {
    this.tokens.push(new HistoryToken('=', TOKEN_EQUALS));
    this.operandStart = -1;
    this.operandIsGroup = false;
    this.binOpStart = -1;
  }

  /** 退格：弹出最近一个 token */
  popToken(): HistoryToken | null {
    if (this.tokens.length === 0) return null;
    const token: HistoryToken | undefined = this.tokens.pop();
    if (token === undefined) return null;
    if (this.operandStart >= this.tokens.length) {
      this.operandStart = -1;
      this.operandIsGroup = false;
    }
    if (this.binOpStart >= this.tokens.length) this.binOpStart = -1;
    return token;
  }

  /** 表达式行文本；末尾没有等号时不带 "=" */
  expressionText(): string {
    return this.format(0, this.tokens.length);
  }

  /** 当前操作数的显示文本（一元表达式如 sin(30)，不含前面已结算部分） */
  lastOperandText(): string {
    if (this.operandStart < 0) return '';
    return this.format(this.operandStart, this.tokens.length);
  }

  private format(start: number, end: number): string {
    let text: string = '';
    for (let i = start; i < end; i++) {
      const token: HistoryToken = this.tokens[i];
      if (i > start) {
        const prev: HistoryToken = this.tokens[i - 1];
        const glue: boolean = prev.kind === TOKEN_LPAREN || prev.kind === TOKEN_PREFIX ||
          token.kind === TOKEN_RPAREN || token.kind === TOKEN_EQUALS;
        if (!glue) text += ' ';
      }
      text += token.text;
    }
    return text;
  }
}
