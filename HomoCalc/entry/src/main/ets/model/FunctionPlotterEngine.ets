/**
 * FunctionPlotterEngine - 函数绘图引擎
 * 支持解析和求值含 x 变量的数学表达式，用于 y=f(x) 形式的函数绘图。
 *
 * 函数覆盖：+ - * / ^ ( )、sin/cos/tan/sec/csc/cot、反三角（sin⁻¹/asin/arcsin）、
 * 双曲与反双曲（sinh…/asinh…）、ln/log/sqrt/abs/exp/floor/ceil/round/sign。
 * 三角与反三角受 DEG/RAD/GRAD 影响，双曲函数不受影响（对齐 Windows 计算器）。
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

/**
 * 支持的函数规范名（token 化后）。
 * 三角/反三角/双曲/反双曲名称与绘图键盘的「三角学」菜单一致；
 * 反函数用 asin/acos/... 表示，输入里的 `sin⁻¹`、`arcsin` 都会归一到规范名。
 */
const SUPPORTED_FUNCTIONS: string[] = [
  'sin', 'cos', 'tan', 'sec', 'csc', 'cot',
  'asin', 'acos', 'atan', 'asec', 'acsc', 'acot',
  'sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth',
  'asinh', 'acosh', 'atanh', 'asech', 'acsch', 'acoth',
  'ln', 'log', 'sqrt', 'abs', 'exp', 'floor', 'ceil', 'round', 'sign',
];

/** 上标数字表：索引即数值，用于 x² / sin²(x) 这类写法（与 CAS 解析器一致） */
const SUPERSCRIPT_DIGITS: string = '⁰¹²³⁴⁵⁶⁷⁸⁹';

export class FunctionPlotterEngine {
  private expression: string = '';
  private tokens: Token[] = [];
  private isValid: boolean = false;
  private parseError: string = '';
  private syntaxError: boolean = false;
  /** 自定义参数取值表：方程中除 x/y 外的单字母（如 y=ax+b 的 a、b） */
  private parameterValues: Map<string, number> = new Map<string, number>();

  /** 更新自定义参数取值（页面在参数滑块变化 / 方程改动后调用） */
  setParameterValues(values: Map<string, number>): void {
    this.parameterValues = values;
  }

  /** 参数当前值；未登记时按默认值 1 处理（新参数首次绘制即有效） */
  private parameterValue(name: string): number {
    const value: number | undefined = this.parameterValues.get(name);
    return value === undefined ? 1 : value;
  }

  /**
   * 解析表达式字符串
   * 支持：+ - * / ^ ( ) x 数字 sin cos tan ln log sqrt abs exp π e
   * 以及自定义参数（除 x/y 外的单字母，如 ax+b 的 a、b）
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

    // 空表达式：不视为错误（输入框显示占位提示）
    if (cleanExpr.length === 0) {
      this.tokens = [];
      this.isValid = false;
      this.parseError = '';
      return false;
    }

    // 词法分析
    try {
      this.tokens = this.tokenize(cleanExpr);
    } catch (error) {
      this.isValid = false;
      this.parseError = error instanceof Error ? error.message : 'Parse failed';
      return false;
    }

    if (this.tokens.length === 0) {
      this.isValid = false;
      return false;
    }

    // 语法校验：实际走一遍解析器，检查是否消耗全部 token 且无结构性错误
    this.isValid = this.validateSyntax();
    if (!this.isValid) {
      this.parseError = 'ERR_SYNTAX';
    }
    return this.isValid;
  }

  /**
   * 语法校验：运行解析器并检查结构合法性
   * 返回 true 表示表达式语法正确（不判断定义域/数值有效性）
   */
  private validateSyntax(): boolean {
    this.syntaxError = false;
    const result = this.evalAddSub(this.tokens, 0, 1);
    // 必须消耗全部 token
    if (result.end !== this.tokens.length) {
      this.syntaxError = true;
    }
    return !this.syntaxError;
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

      // 变量 y
      if (char === 'y' || char === 'Y') {
        tokens.push(new Token('variable', 'y'));
        i++;
        continue;
      }

      // 常量 π
      if (char === 'π') {
        tokens.push(new Token('constant', 'π'));
        i++;
        continue;
      }

      // 上标数字：x² / sin²(x) → ^ 加数字
      const superscriptIndex: number = SUPERSCRIPT_DIGITS.indexOf(char);
      if (superscriptIndex >= 0) {
        let digits = '';
        while (i < expr.length) {
          const index: number = SUPERSCRIPT_DIGITS.indexOf(expr[i]);
          if (index < 0) {
            break;
          }
          digits += index.toString();
          i++;
        }
        tokens.push(new Token('operator', '^'));
        tokens.push(new Token('number', digits));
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

      // 函数名或自定义参数（字母序列，可带 ⁻¹ 后缀）
      if (/[a-zA-Z]/.test(char)) {
        let func = '';
        while (i < expr.length && /[a-zA-Z]/.test(expr[i])) {
          func += expr[i];
          i++;
        }
        let name = func.toLowerCase();
        // 兼容 arcsin/arsinh 等别名（先处理 arsinh 系列，避免被 arc* 规则误截断）
        if (name === 'arsinh') {
          name = 'asinh';
        } else if (name === 'arcosh') {
          name = 'acosh';
        } else if (name === 'artanh') {
          name = 'atanh';
        } else if (name.startsWith('arc') && name.length > 3) {
          name = 'a' + name.substring(3);
        }
        // 兼容 sin⁻¹ / sinh⁻¹ 这类带 Unicode 上标的反函数写法
        const inverse: boolean = expr.substring(i, i + 2) === '⁻¹';
        if (inverse) {
          i += 2;
          name = 'a' + name;
        }
        if (SUPPORTED_FUNCTIONS.includes(name)) {
          tokens.push(new Token('function', name));
          continue;
        }
        if (name === 'pi') {
          tokens.push(new Token('constant', 'π'));
          continue;
        }
        if (inverse) {
          throw new Error(`Unknown function: ${func}⁻¹`);
        }
        // 未识别的字母序列按单字母拆分：ax → a × x，ab → a × b。
        // x/y 仍是坐标变量，e 仍是自然常数，其余字母都是自定义参数。
        for (let k = 0; k < func.length; k++) {
          const letter: string = func[k].toLowerCase();
          if (letter === 'x') {
            tokens.push(new Token('variable', 'x'));
          } else if (letter === 'y') {
            tokens.push(new Token('variable', 'y'));
          } else if (letter === 'e') {
            tokens.push(new Token('constant', 'e'));
          } else if (letter === 'i') {
            // 原版实数绘图不允许虚数单位 i
            throw new Error('CannotUseIInReal');
          } else {
            tokens.push(new Token('parameter', letter));
          }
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

    return this.insertImplicitMultiplication(tokens);
  }

  /**
   * 插入隐式乘法：当两个 token 之间需要乘法但没有显式运算符时自动插入
   * 规则：
   *   数字/常量/变量/右括号 后跟 变量/常量/函数/左括号 → 插入 *
   *   右括号 后跟 左括号 → 插入 *
   *   左括号 不触发（避免在 ( 前插入）
   */
  private insertImplicitMultiplication(tokens: Token[]): Token[] {
    const result: Token[] = [];
    for (let i = 0; i < tokens.length; i++) {
      result.push(tokens[i]);
      if (i + 1 >= tokens.length) break;
      const curr = tokens[i];
      const next = tokens[i + 1];
      const currNeedsMul = curr.type === 'number' || curr.type === 'constant' || curr.type === 'variable' || curr.type === 'parameter' || (curr.type === 'parenthesis' && curr.value === ')');
      const nextNeedsMul = next.type === 'variable' || next.type === 'parameter' || next.type === 'constant' || next.type === 'function' || (next.type === 'parenthesis' && next.value === '(');
      // sin^2(x)：幂次后的括号是参数列表，不是隐式乘法
      const powerArgument = next.type === 'parenthesis' && next.value === '('
        && curr.type === 'number' && i >= 2
        && tokens[i - 1].value === '^' && tokens[i - 2].type === 'function';
      if (currNeedsMul && nextNeedsMul && !powerArgument) {
        result.push(new Token('operator', '*'));
      }
    }
    return result;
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
      this.syntaxError = true;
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

    // 自定义参数（如 y=ax+b 的 a、b）
    if (token.type === 'parameter') {
      return new EvalResult(this.parameterValue(token.value), pos + 1);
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

    // 一元负号：优先级低于幂运算，-x^2 解析为 -(x^2)
    if (token.type === 'operator' && token.value === '-') {
      const operand = this.evalPower(tokens, pos + 1, x);
      return new EvalResult(-operand.value, operand.end);
    }

    // 括号
    if (token.type === 'parenthesis' && token.value === '(') {
      const inner = this.evalAddSub(tokens, pos + 1, x);
      let endPos = inner.end;
      if (endPos < tokens.length && tokens[endPos].value === ')') {
        endPos++;
      } else {
        // 缺少右括号
        this.syntaxError = true;
      }
      return new EvalResult(inner.value, endPos);
    }

    // 函数
    if (token.type === 'function') {
      const funcName = token.value;
      let endPos = pos + 1;

      // sin^2(x) / sin²(x)：幂作用于函数整体，等价于 (sin(x))^2
      if (endPos < tokens.length && tokens[endPos].value === '^') {
        let expPos = endPos + 1;
        let negative = false;
        if (expPos < tokens.length && tokens[expPos].value === '-') {
          negative = true;
          expPos++;
        }
        if (expPos < tokens.length && tokens[expPos].type === 'number') {
          let exponent = parseFloat(tokens[expPos].value);
          if (negative) {
            exponent = -exponent;
          }
          const argStart = expPos + 1;
          if (argStart < tokens.length && tokens[argStart].value === '(') {
            const arg = this.evalAddSub(tokens, argStart + 1, x);
            let closePos = arg.end;
            if (closePos < tokens.length && tokens[closePos].value === ')') {
              closePos++;
            } else {
              this.syntaxError = true;
            }
            const base = this.applyFunction(funcName, arg.value);
            return new EvalResult(Math.pow(base, exponent), closePos);
          }
          this.syntaxError = true;
          return new EvalResult(NaN, argStart);
        }
      }

      // 期望左括号
      if (endPos < tokens.length && tokens[endPos].value === '(') {
        endPos++;
        const arg = this.evalAddSub(tokens, endPos, x);
        endPos = arg.end;

        // 期望右括号
        if (endPos < tokens.length && tokens[endPos].value === ')') {
          endPos++;
        } else {
          // 函数缺少右括号
          this.syntaxError = true;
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

    // 非法的原子位置（运算符、右括号等）
    this.syntaxError = true;
    return new EvalResult(NaN, pos + 1);
  }

  /**
   * 三角函数角度单位：1=弧度，2=角度，3=百分度（与 Windows TrigUnitMode 一致）
   */
  private trigUnitMode: number = 1;

  setTrigUnitMode(unit: number): void {
    this.trigUnitMode = unit;
  }

  getTrigUnitMode(): number {
    return this.trigUnitMode;
  }

  /** 把用户输入角度换算为弧度 */
  private toRadians(x: number): number {
    if (this.trigUnitMode === 2) return x * Math.PI / 180;
    if (this.trigUnitMode === 3) return x * Math.PI / 200;
    return x;
  }

  /** 反三角函数的结果按当前角度单位输出（与计算器 DEG/RAD/GRAD 行为一致） */
  private fromRadians(radians: number): number {
    if (!isFinite(radians)) return NaN;
    if (this.trigUnitMode === 2) return radians * 180 / Math.PI;
    if (this.trigUnitMode === 3) return radians * 200 / Math.PI;
    return radians;
  }

  /**
   * 应用数学函数。
   * 三角/反三角受 trigUnitMode 影响；双曲与反双曲与单位无关（对齐 Windows 计算器）。
   */
  private applyFunction(func: string, x: number): number {
    switch (func) {
      case 'sin': return Math.sin(this.toRadians(x));
      case 'cos': return Math.cos(this.toRadians(x));
      case 'tan': return Math.tan(this.toRadians(x));
      case 'sec': return 1 / Math.cos(this.toRadians(x));
      case 'csc': return 1 / Math.sin(this.toRadians(x));
      case 'cot': return 1 / Math.tan(this.toRadians(x));
      case 'asin': return this.fromRadians(Math.asin(x));
      case 'acos': return this.fromRadians(Math.acos(x));
      case 'atan': return this.fromRadians(Math.atan(x));
      case 'asec': return this.fromRadians(Math.acos(1 / x));
      case 'acsc': return this.fromRadians(Math.asin(1 / x));
      case 'acot': return this.fromRadians(Math.atan2(1, x));
      case 'sinh': return Math.sinh(x);
      case 'cosh': return Math.cosh(x);
      case 'tanh': return Math.tanh(x);
      case 'sech': return 1 / Math.cosh(x);
      case 'csch': return 1 / Math.sinh(x);
      case 'coth': return 1 / Math.tanh(x);
      case 'asinh': return Math.asinh(x);
      case 'acosh': return Math.acosh(x);
      case 'atanh': return Math.atanh(x);
      case 'asech': return x > 0 ? Math.acosh(1 / x) : NaN;
      case 'acsch': return x !== 0 ? Math.asinh(1 / x) : NaN;
      case 'acoth': return Math.abs(x) > 1 ? Math.atanh(1 / x) : NaN;
      case 'ln': return x > 0 ? Math.log(x) : NaN;
      case 'log': return x > 0 ? Math.log10(x) : NaN;
      case 'sqrt': return x >= 0 ? Math.sqrt(x) : NaN;
      case 'abs': return Math.abs(x);
      case 'exp': return Math.exp(x);
      case 'floor': return Math.floor(x);
      case 'ceil': return Math.ceil(x);
      case 'round': return Math.round(x);
      case 'sign': return Math.sign(x);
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

  /**
   * 不等式信息
   */
  private isInequalityMode: boolean = false;
  private inequalityOperator: string = '';
  private leftTokens: Token[] = [];
  private rightTokens: Token[] = [];

  /**
   * 检测并解析不等式表达式
   * 支持: <, >, ≤, ≥ (<=, >=) 及其 unicode 形式
   * 返回 true 如果是不等式
   */
  detectInequality(expr: string): boolean {
    // 查找不等式符号（包含 unicode ≤ ≥）
    const operators = ['<=', '>=', '≤', '≥', '<', '>'];
    let opIndex = -1;
    let opLength = 0;

    for (const op of operators) {
      const idx = expr.indexOf(op);
      if (idx !== -1 && (opIndex === -1 || idx < opIndex)) {
        opIndex = idx;
        opLength = op.length;
      }
    }

    if (opIndex === -1) {
      this.isInequalityMode = false;
      return false;
    }

    // 分割左右表达式
    const leftExpr = expr.substring(0, opIndex).trim();
    const rightExpr = expr.substring(opIndex + opLength).trim();

    const rawOp = expr.substring(opIndex, opIndex + opLength);
    // 统一映射到 ASCII 形式，供 evaluateInequalityAt 的 switch 匹配
    this.inequalityOperator = (rawOp === '≤') ? '<=' : (rawOp === '≥') ? '>=' : rawOp;
    this.isInequalityMode = true;

    // 解析左右表达式
    try {
      this.leftTokens = this.tokenize(leftExpr);
      this.rightTokens = this.tokenize(rightExpr);
      return true;
    } catch (error) {
      this.isInequalityMode = false;
      return false;
    }
  }

  /**
   * 判断 (x, y) 点是否满足不等式
   * 如果不是不等式，返回 false
   */
  evaluateInequalityAt(x: number, y: number): boolean {
    if (!this.isInequalityMode) return false;

    try {
      const left = this.evalAddSubWithY(this.leftTokens, 0, x, y).value;
      const right = this.evalAddSubWithY(this.rightTokens, 0, x, y).value;

      switch (this.inequalityOperator) {
        case '<': return left < right;
        case '>': return left > right;
        case '<=': return left <= right;
        case '>=': return left >= right;
        default: return false;
      }
    } catch (error) {
      return false;
    }
  }

  /**
   * 带有 y 变量的求值方法（用于不等式）
   */
  private evalAddSubWithY(tokens: Token[], pos: number, x: number, y: number): EvalResult {
    const left = this.evalMulDivWithY(tokens, pos, x, y);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && (tokens[currentPos].value === '+' || tokens[currentPos].value === '-')) {
      const op = tokens[currentPos].value;
      currentPos++;
      const right = this.evalMulDivWithY(tokens, currentPos, x, y);
      currentPos = right.end;

      if (op === '+') {
        value = value + right.value;
      } else {
        value = value - right.value;
      }
    }

    return new EvalResult(value, currentPos);
  }

  private evalMulDivWithY(tokens: Token[], pos: number, x: number, y: number): EvalResult {
    const left = this.evalPowerWithY(tokens, pos, x, y);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && (tokens[currentPos].value === '*' || tokens[currentPos].value === '/')) {
      const op = tokens[currentPos].value;
      currentPos++;
      const right = this.evalPowerWithY(tokens, currentPos, x, y);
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

  private evalPowerWithY(tokens: Token[], pos: number, x: number, y: number): EvalResult {
    const left = this.evalAtomWithY(tokens, pos, x, y);
    let currentPos = left.end;
    let value = left.value;

    while (currentPos < tokens.length && tokens[currentPos].value === '^') {
      currentPos++;
      const right = this.evalAtomWithY(tokens, currentPos, x, y);
      currentPos = right.end;
      value = Math.pow(value, right.value);
    }

    return new EvalResult(value, currentPos);
  }

  private evalAtomWithY(tokens: Token[], pos: number, x: number, y: number): EvalResult {
    if (pos >= tokens.length) {
      return new EvalResult(NaN, pos);
    }

    const token = tokens[pos];

    if (token.type === 'number') {
      return new EvalResult(parseFloat(token.value), pos + 1);
    }

    if (token.type === 'variable') {
      if (token.value === 'x') {
        return new EvalResult(x, pos + 1);
      }
      if (token.value === 'y') {
        return new EvalResult(y, pos + 1);
      }
    }

    if (token.type === 'parameter') {
      return new EvalResult(this.parameterValue(token.value), pos + 1);
    }

    if (token.type === 'constant') {
      if (token.value === 'π') {
        return new EvalResult(Math.PI, pos + 1);
      }
      if (token.value === 'e') {
        return new EvalResult(Math.E, pos + 1);
      }
    }

    if (token.type === 'operator' && token.value === '-') {
      const operand = this.evalPowerWithY(tokens, pos + 1, x, y);
      return new EvalResult(-operand.value, operand.end);
    }

    if (token.type === 'parenthesis' && token.value === '(') {
      const inner = this.evalAddSubWithY(tokens, pos + 1, x, y);
      let endPos = inner.end;
      if (endPos < tokens.length && tokens[endPos].value === ')') {
        endPos++;
      }
      return new EvalResult(inner.value, endPos);
    }

    if (token.type === 'function') {
      const funcName = token.value;
      let endPos = pos + 1;

      // sin^2(x) / sin²(x)：幂作用于函数整体
      if (endPos < tokens.length && tokens[endPos].value === '^') {
        let expPos = endPos + 1;
        let negative = false;
        if (expPos < tokens.length && tokens[expPos].value === '-') {
          negative = true;
          expPos++;
        }
        if (expPos < tokens.length && tokens[expPos].type === 'number') {
          let exponent = parseFloat(tokens[expPos].value);
          if (negative) {
            exponent = -exponent;
          }
          const argStart = expPos + 1;
          if (argStart < tokens.length && tokens[argStart].value === '(') {
            const arg = this.evalAddSubWithY(tokens, argStart + 1, x, y);
            let closePos = arg.end;
            if (closePos < tokens.length && tokens[closePos].value === ')') {
              closePos++;
            }
            const base = this.applyFunction(funcName, arg.value);
            return new EvalResult(Math.pow(base, exponent), closePos);
          }
          return new EvalResult(NaN, argStart);
        }
      }

      if (endPos < tokens.length && tokens[endPos].value === '(') {
        endPos++;
        const arg = this.evalAddSubWithY(tokens, endPos, x, y);
        endPos = arg.end;

        if (endPos < tokens.length && tokens[endPos].value === ')') {
          endPos++;
        }

        const value = this.applyFunction(funcName, arg.value);
        return new EvalResult(value, endPos);
      }

      const arg = this.evalAtomWithY(tokens, endPos, x, y);
      const value = this.applyFunction(funcName, arg.value);
      return new EvalResult(value, arg.end);
    }

    return new EvalResult(NaN, pos + 1);
  }

  /**
   * 获取不等式运算符
   */
  getInequalityOperator(): string {
    return this.inequalityOperator;
  }

  /**
   * 检查是否为不等式模式
   */
  isInequalityExpression(): boolean {
    return this.isInequalityMode;
  }

  /**
   * 获取最近一次 detectInequality 解析的左/右 Token 快照。
   * 用于多函数场景：调用方持有 Token 列表，避免引擎全局状态被其它方程覆盖。
   */
  getLeftTokens(): Token[] {
    return this.leftTokens;
  }

  getRightTokens(): Token[] {
    return this.rightTokens;
  }

  /**
   * 使用显式 Token 列表在 (x, y) 处求不等式结果。
   * 与 evaluateInequalityAt 等价，但不依赖引擎的最近解析状态。
   */
  evaluateInequalityTokensAt(
    leftTokens: Token[], rightTokens: Token[], op: string, x: number, y: number
  ): boolean {
    const left = this.evalAddSubWithY(leftTokens, 0, x, y).value;
    const right = this.evalAddSubWithY(rightTokens, 0, x, y).value;
    switch (op) {
      case '<': return left < right;
      case '>': return left > right;
      case '<=': return left <= right;
      case '>=': return left >= right;
      default: return false;
    }
  }

  // ============ 等式（隐式函数）支持 ============

  /**
   * 检测表达式是否为含 y 的等式（x = f(y) 或隐式方程如 x^2+y^2=1）。
   * 不含 y 变量、或 y= 前缀的普通函数式，返回 false（走普通 drawCurve 路径）。
   */
  detectEquality(expr: string): boolean {
    const eqIdx = expr.indexOf('=');
    if (eqIdx < 0) return false;
    // 排除不等式（已由 detectInequality 处理）
    if (expr[eqIdx - 1] === '<' || expr[eqIdx - 1] === '>' ||
        expr[eqIdx + 1] === '=') return false;
    const clean = expr.replace(/^y\s*=/i, '').replace(/^f\(x\)\s*=/i, '');
    if (clean.indexOf('=') < 0) return false;
    // 两侧都包含 y 变量 → 隐式等式（如 x=y, x^2+y^2=1）；
    // x = 含字母的右端（如 x=a）也是隐式等式，画出受参数控制的竖线；
    // 纯常数右端仍走 detectVerticalLine，保持固定竖线的分类。
    const left = clean.substring(0, clean.indexOf('='));
    const right = clean.substring(clean.indexOf('=') + 1);
    const hasY = (s: string): boolean => /[yY]/.test(s.replace(/[^a-zA-Z]/g, ''));
    if (hasY(left) || hasY(right)) {
      return true;
    }
    return left.trim().toLowerCase() === 'x' && /[a-zA-Z]/.test(right);
  }

  /**
   * 检测是否为 x = 常数 形式（垂直线），返回该常数；否则返回 NaN。
   */
  detectVerticalLine(expr: string): number {
    const eqIdx = expr.indexOf('=');
    if (eqIdx < 0) return NaN;
    const left = expr.substring(0, eqIdx).trim().toLowerCase();
    const right = expr.substring(eqIdx + 1).trim();
    if (left !== 'x') return NaN;
    if (/[a-zA-Z]/.test(right)) return NaN; // 右侧含变量不是常数
    const v = this.parseConstant(right);
    return v;
  }

  /**
   * 检测是否为 y = 常数 形式（水平线），返回该常数；否则返回 NaN。
   */
  detectHorizontalLine(expr: string): number {
    const eqIdx = expr.indexOf('=');
    if (eqIdx < 0) return NaN;
    const left = expr.substring(0, eqIdx).trim().toLowerCase();
    const right = expr.substring(eqIdx + 1).trim();
    if (left !== 'y') return NaN;
    if (/[a-zA-Z]/.test(right)) return NaN;
    return this.parseConstant(right);
  }

  /** 解析常数表达式（不含变量），返回数值；含变量/参数或解析失败返回 NaN */
  private parseConstant(expr: string): number {
    if (expr.length === 0) return NaN;
    const tokens = this.tokenize(expr);
    // 含变量或自定义参数则不是常数（参数应在绘图参数面板调节）
    if (tokens.some(t => t.type === 'variable' || t.type === 'parameter')) return NaN;
    try {
      const result = this.evalAddSub(tokens, 0, 1);
      return isFinite(result.value) && !isNaN(result.value) ? result.value : NaN;
    } catch (_e) {
      return NaN;
    }
  }

  /**
   * 解析等式两侧为 Token 列表，存入引擎的 eqLeft/eqRight。
   * 返回 true 表示解析成功。
   */
  private eqLeftTokens: Token[] = [];
  private eqRightTokens: Token[] = [];

  parseEquality(expr: string): boolean {
    let clean = expr.trim();
    if (clean.startsWith('y=') || clean.startsWith('Y=')) {
      clean = clean.substring(2);
    }
    const eqIdx = clean.indexOf('=');
    if (eqIdx < 0) return false;
    const leftStr = clean.substring(0, eqIdx);
    const rightStr = clean.substring(eqIdx + 1);
    try {
      this.eqLeftTokens = this.tokenize(leftStr.trim());
      this.eqRightTokens = this.tokenize(rightStr.trim());
      return true;
    } catch (_e) {
      return false;
    }
  }

  getEqLeftTokens(): Token[] {
    return this.eqLeftTokens;
  }

  getEqRightTokens(): Token[] {
    return this.eqRightTokens;
  }

  /**
   * 计算 f(x,y) = left - right 的值（隐式方程 f=0 的根轨迹即为曲线）。
   */
  evaluateEqualityAt(leftTokens: Token[], rightTokens: Token[], x: number, y: number): number {
    const left = this.evalAddSubWithY(leftTokens, 0, x, y).value;
    const right = this.evalAddSubWithY(rightTokens, 0, x, y).value;
    return left - right;
  }

  // ============ 多函数支持 ============

  /**
   * 将表达式解析为 Token 列表，不修改引擎状态。
   * 返回空数组表示解析失败（空表达式或语法错误）。
   */
  parseToTokens(expr: string): Token[] {
    let cleanExpr = expr.trim();
    if (cleanExpr.startsWith('y=') || cleanExpr.startsWith('Y=')) {
      cleanExpr = cleanExpr.substring(2);
    } else if (cleanExpr.startsWith('f(x)=') || cleanExpr.startsWith('F(x)=') ||
               cleanExpr.startsWith('f(X)=') || cleanExpr.startsWith('F(X)=')) {
      cleanExpr = cleanExpr.substring(5);
    }
    if (cleanExpr.length === 0) return [];
    try {
      return this.tokenize(cleanExpr);
    } catch (_error) {
      return [];
    }
  }

  /**
   * 校验 Token 列表的语法正确性。
   */
  validateTokens(tokens: Token[]): boolean {
    if (tokens.length === 0) return false;
    this.syntaxError = false;
    const result = this.evalAddSub(tokens, 0, 1);
    if (result.end !== tokens.length) {
      this.syntaxError = true;
    }
    return !this.syntaxError;
  }

  /**
   * 在指定 x 值处求值一组 Token。
   * 返回 NaN 表示定义域外或计算错误。
   */
  evaluateTokensAt(tokens: Token[], x: number): number {
    if (tokens.length === 0) return NaN;
    try {
      return this.evalAddSub(tokens, 0, x).value;
    } catch (_error) {
      return NaN;
    }
  }

  /**
   * 重置不等式状态（用于解析新的普通表达式）
   */
  private resetInequalityState(): void {
    this.isInequalityMode = false;
    this.inequalityOperator = '';
    this.leftTokens = [];
    this.rightTokens = [];
  }
}
