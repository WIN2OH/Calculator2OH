/**
 * FunctionPlotterEngine - 函数绘图引擎
 * 支持解析和求值含 x 变量的数学表达式，用于 y=f(x) 形式的函数绘图
 */

export class Token {
  type: string = '';
  value: string = '';

  constructor(type: string, value: string) {
    this.type = type;
    this.value = value;
  }
}

class EvalResult {
  value: number = 0;
  end: number = 0;

  constructor(value: number, end: number) {
    this.value = value;
    this.end = end;
  }
}

export class FunctionPlotterEngine {
  private expression: string = '';
  private tokens: Token[] = [];
  private isValid: boolean = false;
  private parseError: string = '';

  /**
   * 解析表达式字符串
   * 支持：+ - * / ^ ( ) x 数字 sin cos tan ln log sqrt abs exp π e
   * 自动剥离 "y=" 或 "f(x)=" 前缀
   */
  parseExpression(expr: string): boolean {
    this.parseError = '';

    // 剥离前缀
    let cleanExpr = expr.trim();
    if (cleanExpr.startsWith('y=') || cleanExpr.startsWith('Y=')) {
      cleanExpr = cleanExpr.substring(2);
    } else if (cleanExpr.startsWith('f(x)=') || cleanExpr.startsWith('F(x)=') || cleanExpr.startsWith('f(X)=') || cleanExpr.startsWith('F(X)=')) {
      cleanExpr = cleanExpr.substring(5);
    }

    this.expression = cleanExpr;

    // 词法分析
    try {
      this.tokens = this.tokenize(cleanExpr);
      this.isValid = this.tokens.length > 0;
    } catch (error) {
      this.isValid = false;
      this.parseError = error instanceof Error ? error.message : 'Parse failed';
      return false;
    }

    return this.isValid;
  }

  /**
   * 词法分析：将表达式字符串分割为 token 数组
   */
  private tokenize(expr: string): Token[] {
    const tokens: Token[] = [];
    let i = 0;

    while (i < expr.length) {
      const char = expr[i];

      // 跳过空格
      if (char === ' ') {
        i++;
        continue;
      }

      // 数字（含小数）
      if (/[0-9.]/.test(char)) {
        let num = '';
        while (i < expr.length && /[0-9.]/.test(expr[i])) {
          num += expr[i];
          i++;
        }
        tokens.push(new Token('number', num));
        continue;
      }

      // 变量 x
      if (char === 'x' || char === 'X') {
        tokens.push(new Token('variable', 'x'));
        i++;
        continue;
      }

      // 常量 π
      if (char === 'π') {
        tokens.push(new Token('constant', 'π'));
        i++;
        continue;
      }

      // 常量 e 和函数 exp
      if (char === 'e' || char === 'E') {
        if (i + 2 < expr.length && expr.substring(i, i + 3).toLowerCase() === 'exp') {
          tokens.push(new Token('function', 'exp'));
          i += 3;
        } else {
          tokens.push(new Token('constant', 'e'));
          i++;
        }
        continue;
      }

      // 函数名（字母序列）
      if (/[a-zA-Z]/.test(char)) {
        let func = '';
        while (i < expr.length && /[a-zA-Z]/.test(expr[i])) {
          func += expr[i];
          i++;
        }
        const lowerFunc = func.toLowerCase();
        const validFunctions = ['sin', 'cos', 'tan', 'ln', 'log', 'sqrt', 'abs', 'exp'];
        if (validFunctions.includes(lowerFunc)) {
          tokens.push(new Token('function', lowerFunc));
        } else {
          throw new Error(`Unknown function: ${func}`);
        }
        continue;
      }

      // 运算符
      if ('+-*/^'.includes(char)) {
        tokens.push(new Token('operator', char));
        i++;
        continue;
      }

      // 括号
      if (char === '(' || char === ')') {
        tokens.push(new Token('parenthesis', char));
        i++;
        continue;
      }

      // 未知字符
      throw new Error(`Invalid character: ${char}`);
    }

    return tokens;
  }

  /**
   * 在指定 x 值处求值
   * 返回 NaN 表示定义域外或计算错误
   */
  evaluateAt(x: number): number {
    if (!this.isValid) return NaN;
    try {
      const result = this.evalAddSub(this.tokens, 0, x);
      return result.value;
    } catch (error) {
      return NaN;
    }
  }

  /**
   * 递归下降求值器
   * 语法优先级：+− < ×÷ < ^ < 函数/括号/原子
   */
  private evalAddSub(tokens: Token[], pos: number, x: number): EvalResult {
    const left = this.evalMulDiv(tokens, pos, x);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && (tokens[currentPos].value === '+' || tokens[currentPos].value === '-')) {
      const op = tokens[currentPos].value;
      currentPos++;
      const right = this.evalMulDiv(tokens, currentPos, x);
      currentPos = right.end;

      if (op === '+') {
        value = value + right.value;
      } else {
        value = value - right.value;
      }
    }

    return new EvalResult(value, currentPos);
  }

  private evalMulDiv(tokens: Token[], pos: number, x: number): EvalResult {
    const left = this.evalPower(tokens, pos, x);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && (tokens[currentPos].value === '*' || tokens[currentPos].value === '/')) {
      const op = tokens[currentPos].value;
      currentPos++;
      const right = this.evalPower(tokens, currentPos, x);
      currentPos = right.end;

      if (op === '*') {
        value = value * right.value;
      } else {
        if (right.value === 0) {
          value = NaN;
        } else {
          value = value / right.value;
        }
      }
    }

    return new EvalResult(value, currentPos);
  }

  private evalPower(tokens: Token[], pos: number, x: number): EvalResult {
    const left = this.evalAtom(tokens, pos, x);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && tokens[currentPos].value === '^') {
      currentPos++;
      const right = this.evalAtom(tokens, currentPos, x);
      currentPos = right.end;
      value = Math.pow(value, right.value);
    }

    return new EvalResult(value, currentPos);
  }

  private evalAtom(tokens: Token[], pos: number, x: number): EvalResult {
    if (pos >= tokens.length) {
      return new EvalResult(NaN, pos);
    }

    const token = tokens[pos];

    // 数字
    if (token.type === 'number') {
      return new EvalResult(parseFloat(token.value), pos + 1);
    }

    // 变量 x
    if (token.type === 'variable') {
      return new EvalResult(x, pos + 1);
    }

    // 常量
    if (token.type === 'constant') {
      if (token.value === 'π') {
        return new EvalResult(Math.PI, pos + 1);
      }
      if (token.value === 'e') {
        return new EvalResult(Math.E, pos + 1);
      }
    }

    // 一元负号
    if (token.type === 'operator' && token.value === '-') {
      const operand = this.evalAtom(tokens, pos + 1, x);
      return new EvalResult(-operand.value, operand.end);
    }

    // 括号
    if (token.type === 'parenthesis' && token.value === '(') {
      const inner = this.evalAddSub(tokens, pos + 1, x);
      let endPos = inner.end;
      if (endPos < tokens.length && tokens[endPos].value === ')') {
        endPos++;
      }
      return new EvalResult(inner.value, endPos);
    }

    // 函数
    if (token.type === 'function') {
      const funcName = token.value;
      let endPos = pos + 1;

      // 期望左括号
      if (endPos < tokens.length && tokens[endPos].value === '(') {
        endPos++;
        const arg = this.evalAddSub(tokens, endPos, x);
        endPos = arg.end;

        // 期望右括号
        if (endPos < tokens.length && tokens[endPos].value === ')') {
          endPos++;
        }

        // 计算函数值
        const value = this.applyFunction(funcName, arg.value);
        return new EvalResult(value, endPos);
      }

      // 如果没有括号，直接作用于下一个原子（如 sin x）
      const arg = this.evalAtom(tokens, endPos, x);
      const value = this.applyFunction(funcName, arg.value);
      return new EvalResult(value, arg.end);
    }

    return new EvalResult(NaN, pos + 1);
  }

  /**
   * 应用数学函数
   */
  private applyFunction(func: string, x: number): number {
    switch (func) {
      case 'sin': return Math.sin(x);
      case 'cos': return Math.cos(x);
      case 'tan': return Math.tan(x);
      case 'ln': return x > 0 ? Math.log(x) : NaN;
      case 'log': return x > 0 ? Math.log10(x) : NaN;
      case 'sqrt': return x >= 0 ? Math.sqrt(x) : NaN;
      case 'abs': return Math.abs(x);
      case 'exp': return Math.exp(x);
      default: return NaN;
    }
  }

  /**
   * 批量采样：在 [xMin, xMax] 范围内采样 samples 个点
   * 返回 y 值数组（NaN 表示定义域外）
   */
  sampleRange(xMin: number, xMax: number, samples: number): number[] {
    const results: number[] = [];
    const step = (xMax - xMin) / samples;

    for (let i = 0; i <= samples; i++) {
      const x = xMin + i * step;
      const y = this.evaluateAt(x);
      results.push(y);
    }

    return results;
  }

  /**
   * 获取解析错误信息
   */
  getParseError(): string {
    return this.parseError;
  }

  /**
   * 检查表达式是否有效
   */
  isExpressionValid(): boolean {
    return this.isValid;
  }
}
