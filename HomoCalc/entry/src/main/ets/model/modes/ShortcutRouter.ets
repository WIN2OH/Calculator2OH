import {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_CONVERTER,
  MODE_CURRENCY
} from '../ModeKeys';

/**
 * 快捷键落点表：页面只声明「按了做什么」，键位语义由路由决定。
 *
 * 用函数字段而不是接口，是因为 ArkTS 是名义类型、@Component struct 不能
 * implements 接口；页面在 aboutToAppear 里把闭包绑进来即可。
 */
export class ShortcutTargets {
  memoryStore: () => void = () => {};
  recallMemory: () => void = () => {};
  memoryAdd: () => void = () => {};
  memorySubtract: () => void = () => {};
  clearMemory: () => void = () => {};
  toggleHistoryPanel: () => void = () => {};
  /** 标准/科学按键；kind 为 '' 或 'scientific'（后者走科学键位/表达式入口） */
  calculatorKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  /** 由页面注入：该动作是否属于计算器按键（数字/四则/等号…），避免路由依赖 ArkUI 键码表 */
  isCalculatorAction: (action: string) => boolean = (_action: string) => false;
  programmerKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  /** 程序员模式键盘门禁（当前进制、A-F 仅 HEX） */
  isProgrammerInput: (action: string) => boolean = (_action: string) => false;
  unitKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  currencyKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  graphZoom: (direction: string) => void = (_direction: string) => {};
}

/** 单个字符的数字判断：路由不 import 页面键码表，保持 model 层纯 TS */
function isDigitLabel(action: string): boolean {
  return action.length === 1 && action >= '0' && action <= '9';
}

/** 内存/历史面板动作在计算器与程序员模式下同义 */
function routeMemoryAction(action: string, targets: ShortcutTargets): boolean {
  switch (action) {
    case 'MS':
      targets.memoryStore();
      return true;
    case 'MR':
      targets.recallMemory();
      return true;
    case 'M+':
      targets.memoryAdd();
      return true;
    case 'M-':
      targets.memorySubtract();
      return true;
    case 'MC':
      targets.clearMemory();
      return true;
    case 'history':
      targets.toggleHistoryPanel();
      return true;
    default:
      return false;
  }
}

function routeCalculator(action: string, mode: string, targets: ShortcutTargets): boolean {
  if (routeMemoryAction(action, targets)) {
    return true;
  }
  if (action === '(' || action === ')') {
    // 括号仅科学模式（表达式模式）支持
    if (mode !== MODE_SCIENTIFIC) {
      return false;
    }
    targets.calculatorKey(action, 'scientific');
    return true;
  }
  if (action === '1/x' || action === '√x') {
    targets.calculatorKey(action, mode === MODE_SCIENTIFIC ? 'scientific' : '');
    return true;
  }
  if (targets.isCalculatorAction(action)) {
    targets.calculatorKey(action, '');
    return true;
  }
  // A-F 等十六进制字母在标准/科学模式无对应按键
  return false;
}

function routeProgrammer(action: string, targets: ShortcutTargets): boolean {
  if (routeMemoryAction(action, targets)) {
    return true;
  }
  if (action === '.') {
    return false;
  }
  if (action === '=') {
    targets.programmerKey(action, 'equals');
    return true;
  }
  if (action === '%') {
    targets.programmerKey('mod', 'operator');
    return true;
  }
  const operatorActions: string[] = ['⌫', 'C', 'CE', '±', '+', '−', '×', '÷'];
  if (operatorActions.includes(action)) {
    targets.programmerKey(action, 'operator');
    return true;
  }
  if (targets.isProgrammerInput(action)) {
    targets.programmerKey(action, 'number');
    return true;
  }
  return false;
}

function routeNumericInput(action: string, mode: string, targets: ShortcutTargets): boolean {
  const isConverter: boolean = mode === MODE_CONVERTER;
  const editActions: string[] = ['⌫', 'C', 'CE', '±'];
  if (editActions.includes(action)) {
    if (isConverter) {
      targets.unitKey(action, 'operator');
    } else {
      targets.currencyKey(action, 'operator');
    }
    return true;
  }
  if (isDigitLabel(action) || action === '.') {
    if (isConverter) {
      targets.unitKey(action, 'number');
    } else {
      targets.currencyKey(action, 'number');
    }
    return true;
  }
  return false;
}

function routeGraph(action: string, targets: ShortcutTargets): boolean {
  if (action === 'graph-zoom-in') {
    targets.graphZoom('in');
    return true;
  }
  if (action === 'graph-zoom-out') {
    targets.graphZoom('out');
    return true;
  }
  return false;
}

/**
 * 按当前模式路由一个快捷键动作；返回是否已处理（调用方据此阻断按键冒泡）。
 * blocked 为 true 表示设置页/侧边栏打开中，此时不响应计算器快捷键。
 */
export function routeShortcut(action: string, mode: string, blocked: boolean, targets: ShortcutTargets): boolean {
  if (blocked) {
    return false;
  }
  switch (mode) {
    case MODE_STANDARD:
    case MODE_SCIENTIFIC:
      return routeCalculator(action, mode, targets);
    case MODE_GRAPHING:
      return routeGraph(action, targets);
    case MODE_PROGRAMMER:
      return routeProgrammer(action, targets);
    case MODE_CONVERTER:
    case MODE_CURRENCY:
      return routeNumericInput(action, mode, targets);
    default:
      return false;
  }
}