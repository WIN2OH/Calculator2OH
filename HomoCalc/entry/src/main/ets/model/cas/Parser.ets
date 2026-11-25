/**
 * CAS 表达式解析器：线性语法 → AST。
 *
 * 语法与绘图引擎保持一致（含隐式乘法、函数调用、π/e、Unicode 反函数上标），
 * 但数字统一为精确有理数，供后续求导/化简/分析使用。
 * 对应计划 docs/cas-port-plan.md M0-2。
 */

import { Rational } from './Rational';
import {
  ExprNode,
  NumberNode,
  VariableNode,
  ConstantNode,
  UnaryNode,
  BinaryNode,
  FunctionNode,
} from './Ast';

/**
 * 支持的函数规范名。与 FunctionPlotterEngine 的 SUPPORTED_FUNCTIONS 保持一致，
 * 后续两者合并到同一张表（见计划 M0 收尾）。
 */
const FUNCTION_NAMES: string[] = [
  'sin', 'cos', 'tan', 'sec', 'csc', 'cot',
  'asin', 'acos', 'atan', 'asec', 'acsc', 'acot',
  'sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth',
  'asinh', 'acosh', 'atanh', 'asech', 'acsch', 'acoth',
  'ln', 'log', 'sqrt', 'abs', 'exp', 'floor', 'ceil', 'round', 'sign',
];

/** 上标数字表：索引即数值，用于 x² / sin²(x) 这类写法 */
const SUPERSCRIPT_DIGITS: string = '⁰¹²³⁴⁵⁶⁷⁸⁹';

class CasToken {
  type: string;
  value: string;

  constructor(type: string, value: string) {
    this.type = type;
    this.value = value;
  }
}

/** 解析失败原因（稳定文本，页面层可映射成本地化提示） */
export class CasParseError {
  static readonly EMPTY: string = 'empty';
  static readonly SYNTAX: string = 'syntax';
  static readonly UNKNOWN_FUNCTION: string = 'unknown_function';
  static readonly INVALID_NUMBER: string = 'invalid_number';
  static readonly INVALID_CHARACTER: string = 'invalid_character';
}

export class CasParser {
  private tokens: CasToken[] = [];
  private position: number = 0;
  private error: string = '';

  /** 解析表达式；失败返回 null，原因见 getError() */
  parse(expression: string): ExprNode | null {
    this.error = '';
    this.position = 0;
    this.tokens = [];

    let text: string = expression.trim();
    if (text.length === 0) {
      this.error = CasParseError.EMPTY;
      return null;
    }
    text = this.stripEquationPrefix(text);
    if (text.length === 0) {
      this.error = CasParseError.EMPTY;
      return null;
    }
    try {
      this.tokens = this.tokenize(text);
    } catch (error) {
      this.error = error instanceof Error ? error.message : CasParseError.SYNTAX;
      return null;
    }
    if (this.tokens.length === 0) {
      this.error = CasParseError.EMPTY;
      return null;
    }
    try {
      const node: ExprNode = this.parseAddSub();
      if (this.position !== this.tokens.length) {
        throw new Error(CasParseError.SYNTAX);
      }
      return node;
    } catch (error) {
      this.error = error instanceof Error ? error.message : CasParseError.SYNTAX;
      return null;
    }
  }

  getError(): string {
    return this.error;
  }

  /** 去掉 y= / f(x)= 前缀，便于分析面板直接接收用户输入 */
  private stripEquationPrefix(text: string): string {
    const yPrefix: RegExpMatchArray | null = text.match(/^[yY]\s*=\s*/);
    if (yPrefix !== null) {
      return text.substring(yPrefix[0].length);
    }
    const fPrefix: RegExpMatchArray | null = text.match(/^[fF]\s*\(\s*[xX]\s*\)\s*=\s*/);
    if (fPrefix !== null) {
      return text.substring(fPrefix[0].length);
    }
    return text;
  }

  private tokenize(expression: string): CasToken[] {
    const tokens: CasToken[] = [];
    let i: number = 0;
    while (i < expression.length) {
      const char: string = expression[i];

      if (char === ' ') {
        i++;
        continue;
      }

      if (/[0-9.]/.test(char)) {
        let numberText: string = '';
        while (i < expression.length && /[0-9.]/.test(expression[i])) {
          numberText += expression[i];
          i++;
        }
        if (numberText.startsWith('.')) {
          numberText = '0' + numberText;
        }
        const value: Rational | null = Rational.fromString(numberText);
        if (value === null) {
          throw new Error(CasParseError.INVALID_NUMBER);
        }
        tokens.push(new CasToken('number', value.toString()));
        continue;
      }

      if (char === 'π') {
        tokens.push(new CasToken('constant', 'pi'));
        i++;
        continue;
      }

      // 上标数字：x² / sin²(x) → ^ 加数字，便于写作 sin^2(x) 的等价形式
      const superscriptIndex: number = SUPERSCRIPT_DIGITS.indexOf(char);
      if (superscriptIndex >= 0) {
        let digits: string = '';
        while (i < expression.length) {
          const index: number = SUPERSCRIPT_DIGITS.indexOf(expression[i]);
          if (index < 0) {
            break;
          }
          digits += index.toString();
          i++;
        }
        tokens.push(new CasToken('operator', '^'));
        tokens.push(new CasToken('number', digits));
        continue;
      }

      if (/[a-zA-Z]/.test(char)) {
        let word: string = '';
        while (i < expression.length && /[a-zA-Z]/.test(expression[i])) {
          word += expression[i];
          i++;
        }
        let name: string = word.toLowerCase();
        if (name === 'arsinh') {
          name = 'asinh';
        } else if (name === 'arcosh') {
          name = 'acosh';
        } else if (name === 'artanh') {
          name = 'atanh';
        } else if (name.startsWith('arc') && name.length > 3) {
          name = 'a' + name.substring(3);
        }
        if (expression.substring(i, i + 2) === '⁻¹') {
          i += 2;
          name = 'a' + name;
        }
        if (name === 'e') {
          tokens.push(new CasToken('constant', 'e'));
          continue;
        }
        // 兼容 ASCII 写法 pi（绘图键盘插入 π，用户手打通常是 pi）
        if (name === 'pi') {
          tokens.push(new CasToken('constant', 'pi'));
          continue;
        }
        if (FUNCTION_NAMES.includes(name)) {
          tokens.push(new CasToken('function', name));
          continue;
        }
        if (name.length === 1 && /[a-z]/.test(name)) {
          tokens.push(new CasToken('variable', name));
          continue;
        }
        throw new Error(CasParseError.UNKNOWN_FUNCTION);
      }

      if ('+-*/^'.includes(char)) {
        tokens.push(new CasToken('operator', char));
        i++;
        continue;
      }
      if (char === '×') {
        tokens.push(new CasToken('operator', '*'));
        i++;
        continue;
      }
      if (char === '÷') {
        tokens.push(new CasToken('operator', '/'));
        i++;
        continue;
      }
      if (char === '−') {
        tokens.push(new CasToken('operator', '-'));
        i++;
        continue;
      }
      if (char === '√') {
        tokens.push(new CasToken('function', 'sqrt'));
        i++;
        continue;
      }
      if (char === '(' || char === ')') {
        tokens.push(new CasToken('parenthesis', char));
        i++;
        continue;
      }
      throw new Error(CasParseError.INVALID_CHARACTER);
    }
    return this.insertImplicitMultiplication(tokens);
  }

  /** 在需要乘法的相邻 token 间插入 *（与绘图引擎同一套规则） */
  private insertImplicitMultiplication(tokens: CasToken[]): CasToken[] {
    const result: CasToken[] = [];
    for (let i = 0; i < tokens.length; i++) {
      if (i > 0) {
        const previous: CasToken = tokens[i - 1];
        const current: CasToken = tokens[i];
        const leftAllows: boolean = previous.type === 'number' || previous.type === 'variable'
          || previous.type === 'constant' || (previous.type === 'parenthesis' && previous.value === ')');
        const rightAllows: boolean = current.type === 'variable'
          || current.type === 'constant' || current.type === 'function'
          || (current.type === 'parenthesis' && current.value === '(');
        // sin^2(x)：幂次后的括号是参数列表，不是隐式乘法
        const powerArgument: boolean = current.type === 'parenthesis' && current.value === '('
          && previous.type === 'number' && i >= 3
          && tokens[i - 2].type === 'operator' && tokens[i - 2].value === '^'
          && tokens[i - 3].type === 'function';
        if (leftAllows && rightAllows && !powerArgument) {
          result.push(new CasToken('operator', '*'));
        }
      }
      result.push(tokens[i]);
    }
    return result;
  }

  private peek(): CasToken | null {
    if (this.position >= this.tokens.length) {
      return null;
    }
    return this.tokens[this.position];
  }

  private advance(): CasToken {
    const token: CasToken = this.tokens[this.position];
    this.position++;
    return token;
  }

  private matchOperator(operator: string): boolean {
    const token: CasToken | null = this.peek();
    if (token !== null && token.type === 'operator' && token.value === operator) {
      this.position++;
      return true;
    }
    return false;
  }

  private expectParenthesis(value: string): void {
    const token: CasToken | null = this.peek();
    if (token === null || token.type !== 'parenthesis' || token.value !== value) {
      throw new Error(CasParseError.SYNTAX);
    }
    this.position++;
  }

  private parseAddSub(): ExprNode {
    let node: ExprNode = this.parseMulDiv();
    while (true) {
      if (this.matchOperator('+')) {
        node = new BinaryNode('+', node, this.parseMulDiv());
      } else if (this.matchOperator('-')) {
        node = new BinaryNode('-', node, this.parseMulDiv());
      } else {
        return node;
      }
    }
  }

  private parseMulDiv(): ExprNode {
    let node: ExprNode = this.parseUnary();
    while (true) {
      if (this.matchOperator('*')) {
        node = new BinaryNode('*', node, this.parseUnary());
      } else if (this.matchOperator('/')) {
        node = new BinaryNode('/', node, this.parseUnary());
      } else {
        return node;
      }
    }
  }

  /** 一元 +/- 低于乘方，因此 -x^2 解析为 -(x^2) */
  private parseUnary(): ExprNode {
    if (this.matchOperator('-')) {
      return new UnaryNode('-', this.parseUnary());
    }
    if (this.matchOperator('+')) {
      return this.parseUnary();
    }
    return this.parsePower();
  }

  /** 乘方右结合：2^3^2 = 2^(3^2) */
  private parsePower(): ExprNode {
    const base: ExprNode = this.parseAtom();
    if (this.matchOperator('^')) {
      const exponent: ExprNode = this.parseUnary();
      return new BinaryNode('^', base, exponent);
    }
    return base;
  }

  private parseAtom(): ExprNode {
    const token: CasToken | null = this.peek();
    if (token === null) {
      throw new Error(CasParseError.SYNTAX);
    }
    if (token.type === 'number') {
      this.advance();
      const value: Rational | null = Rational.fromString(token.value);
      if (value === null) {
        throw new Error(CasParseError.INVALID_NUMBER);
      }
      return new NumberNode(value);
    }
    if (token.type === 'variable') {
      this.advance();
      return new VariableNode(token.value);
    }
    if (token.type === 'constant') {
      this.advance();
      return new ConstantNode(token.value);
    }
    if (token.type === 'function') {
      this.advance();
      const next: CasToken | null = this.peek();
      if (next !== null && next.type === 'operator' && next.value === '^') {
        // sin^2(x) / sin²(x)：幂作用于函数整体，等价于 (sin(x))^2
        this.advance();
        const exponent: ExprNode = this.parseUnary();
        this.expectParenthesis('(');
        const poweredArgument: ExprNode = this.parseAddSub();
        this.expectParenthesis(')');
        return new BinaryNode('^', new FunctionNode(token.value, poweredArgument), exponent);
      }
      if (next !== null && next.type === 'parenthesis' && next.value === '(') {
        this.expectParenthesis('(');
        const argument: ExprNode = this.parseAddSub();
        this.expectParenthesis(')');
        return new FunctionNode(token.value, argument);
      }
      if (token.value === 'sqrt') {
        // √ 前缀形式：绑定到后续一元主部（√5、√x、√2x → √2·x 经隐式乘法拆开）
        return new FunctionNode('sqrt', this.parseUnary());
      }
      throw new Error(CasParseError.SYNTAX);
    }
    if (token.type === 'parenthesis' && token.value === '(') {
      this.advance();
      const inner: ExprNode = this.parseAddSub();
      this.expectParenthesis(')');
      return inner;
    }
    throw new Error(CasParseError.SYNTAX);
  }
}
