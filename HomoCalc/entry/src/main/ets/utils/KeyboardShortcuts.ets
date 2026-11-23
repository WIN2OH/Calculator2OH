import { KeyCode } from '@kit.InputKit';

/**
 * 键盘快捷键解析：把物理键盘事件映射为计算器按键标签。
 *
 * 返回的标签与各模式视图/引擎使用的按键标签保持一致：
 * '0'-'9'、'A'-'F'、'.'、'+'、'−'、'×'、'÷'、'='、'⌫'、'C'、'CE'、'%'、
 * '±'、'1/x'、'√x'、'('、')'；
 * 另含内存/历史面板动作：'MS'、'MR'、'M+'、'M-'、'MC'、'history'。
 *
 * 键位对齐 Windows 计算器：
 * - 数字与小键盘数字直接输入；Enter/= 等号；Backspace 退格；
 *   Esc 清空（C）；Delete 清除当前项（CE）；F9 正负号（±）；
 * - r → 1/x，@ → √x，% → %，( ) 括号；
 * - Ctrl+M/MR/M+/M−/MC：Ctrl+M 存储、Ctrl+R 召回、Ctrl+P 加、Ctrl+Q 减、Ctrl+L 清除；
 * - Ctrl+H 切换历史面板；
 * - Ctrl+加号/减号：绘图模式画布视口缩放（对齐原版 GraphingCalculator 缩放按钮快捷键）。
 *
 * 返回 null 表示该键不属于计算器快捷键（含 Alt 组合键、编辑组合键等）。
 */
export function resolveShortcut(event: KeyEvent): string | null {
  if (event.type !== KeyType.Down) {
    return null;
  }
  const hasAlt: boolean = event.getModifierKeyState ? event.getModifierKeyState(['alt']) : false;
  if (hasAlt) {
    return null;
  }
  const ctrl: boolean = event.getModifierKeyState ? event.getModifierKeyState(['ctrl']) : false;
  const code: number = event.keyCode;

  // Ctrl 组合键：内存与历史面板 + 绘图画布缩放
  if (ctrl) {
    switch (code) {
      case KeyCode.KEYCODE_M:
        return 'MS';
      case KeyCode.KEYCODE_P:
        return 'M+';
      case KeyCode.KEYCODE_Q:
        return 'M-';
      case KeyCode.KEYCODE_R:
        return 'MR';
      case KeyCode.KEYCODE_L:
        return 'MC';
      case KeyCode.KEYCODE_H:
        return 'history';
      case KeyCode.KEYCODE_NUMPAD_ADD:
      case KeyCode.KEYCODE_PLUS:
        return 'graph-zoom-in';
      case KeyCode.KEYCODE_NUMPAD_SUBTRACT:
      case KeyCode.KEYCODE_MINUS:
        return 'graph-zoom-out';
      default:
        return null;
    }
  }

  // 主键盘数字、字母（A-F 供程序员模式十六进制输入）与小键盘数字
  if (code >= KeyCode.KEYCODE_0 && code <= KeyCode.KEYCODE_9) {
    return String(code - KeyCode.KEYCODE_0);
  }
  if (code >= KeyCode.KEYCODE_NUMPAD_0 && code <= KeyCode.KEYCODE_NUMPAD_9) {
    return String(code - KeyCode.KEYCODE_NUMPAD_0);
  }
  if (code >= KeyCode.KEYCODE_A && code <= KeyCode.KEYCODE_F) {
    return String.fromCharCode(code - KeyCode.KEYCODE_A + 65);
  }

  // 功能键与小键盘运算键（与布局无关）
  switch (code) {
    case KeyCode.KEYCODE_ENTER:
    case KeyCode.KEYCODE_NUMPAD_ENTER:
    case KeyCode.KEYCODE_NUMPAD_EQUALS:
      return '=';
    case KeyCode.KEYCODE_ESCAPE:
      return 'C';
    case KeyCode.KEYCODE_DEL:
      return '⌫';
    case KeyCode.KEYCODE_FORWARD_DEL:
      return 'CE';
    case KeyCode.KEYCODE_F9:
      return '±';
    case KeyCode.KEYCODE_NUMPAD_ADD:
    case KeyCode.KEYCODE_PLUS:
      return '+';
    case KeyCode.KEYCODE_NUMPAD_SUBTRACT:
    case KeyCode.KEYCODE_MINUS:
      return '−';
    case KeyCode.KEYCODE_NUMPAD_MULTIPLY:
      return '×';
    case KeyCode.KEYCODE_NUMPAD_DIVIDE:
    case KeyCode.KEYCODE_SLASH:
      return '÷';
    case KeyCode.KEYCODE_NUMPAD_DOT:
    case KeyCode.KEYCODE_PERIOD:
      return '.';
    case KeyCode.KEYCODE_NUMPAD_LEFT_PAREN:
      return '(';
    case KeyCode.KEYCODE_NUMPAD_RIGHT_PAREN:
      return ')';
    default:
      break;
  }

  // 依赖键盘布局产生字符的主行符号（乘号、@、r、括号等）按字符匹配
  switch (event.keyText) {
    case '*':
      return '×';
    case '=':
      return '=';
    case '.':
    case ',':
      return '.';
    case '%':
      return '%';
    case '@':
      return '√x';
    case 'r':
    case 'R':
      return '1/x';
    case '(':
      return '(';
    case ')':
      return ')';
    default:
      return null;
  }
}

/** 判断动作是否为单个数字字符（'0'-'9'） */
export function isDigitAction(action: string): boolean {
  return action.length === 1 && action >= '0' && action <= '9';
}

/**
 * 标准/科学模式可直接下发的按键动作表（数字以外的运算与编辑键）。
 * 快捷键分发器按表判断后调用 handleKey，新增可分发动作只需在此加一项。
 */
export const CALC_KEY_ACTIONS: Set<string> = new Set<string>([
  '.', '+', '−', '×', '÷', '=', '⌫', 'C', 'CE', '%', '±', 'x²'
]);
