import { describe, it, expect } from '@ohos/hypium';
import { ShortcutTargets, routeShortcut } from '../main/ets/model/modes/ShortcutRouter';
import {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_DATE,
  MODE_SETTINGS
} from '../main/ets/model/ModeKeys';

/**
 * 快捷键路由测试（阶段 3C）。
 *
 * 锁定的行为：
 *   1. 按模式分派到正确的落点，并携带视图层 token（科学键 kind='scientific'）；
 *   2. 非法按键返回 false（按键继续冒泡，不吞键）；
 *   3. 设置页/侧边栏打开时全部不响应；
 *   4. 程序员模式先过进制门禁，转换器/货币共用数字面板语义。
 */

class RecordingTargets extends ShortcutTargets {
  calls: string[] = [];

  constructor() {
    super();
    this.memoryStore = () => { this.calls.push('memoryStore'); };
    this.recallMemory = () => { this.calls.push('recallMemory'); };
    this.memoryAdd = () => { this.calls.push('memoryAdd'); };
    this.memorySubtract = () => { this.calls.push('memorySubtract'); };
    this.clearMemory = () => { this.calls.push('clearMemory'); };
    this.toggleHistoryPanel = () => { this.calls.push('toggleHistoryPanel'); };
    this.calculatorKey = (label: string, kind: string) => { this.calls.push('calculatorKey:' + label + ':' + kind); };
    this.isCalculatorAction = (action: string) => action.length === 1 && action >= '0' && action <= '9';
    this.programmerKey = (label: string, kind: string) => { this.calls.push('programmerKey:' + label + ':' + kind); };
    this.isProgrammerInput = (action: string) => action === 'A';
    this.unitKey = (label: string, kind: string) => { this.calls.push('unitKey:' + label + ':' + kind); };
    this.currencyKey = (label: string, kind: string) => { this.calls.push('currencyKey:' + label + ':' + kind); };
    this.graphZoom = (direction: string) => { this.calls.push('graphZoom:' + direction); };
  }

  last(): string {
    return this.calls.length === 0 ? '' : this.calls[this.calls.length - 1];
  }
}

export default function shortcutRouterTest() {
  describe('ShortcutRouter', () => {
    it('standard: 数字走普通键位', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('5', MODE_STANDARD, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('calculatorKey:5:');
    });

    it('standard: 括号不处理（仅科学模式支持）', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('(', MODE_STANDARD, false, targets)).assertFalse();
      expect(targets.calls.length).assertEqual(0);
    });

    it('scientific: 括号与 1/x 走科学键位', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('(', MODE_SCIENTIFIC, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('calculatorKey:(:scientific');
      expect(routeShortcut('1/x', MODE_SCIENTIFIC, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('calculatorKey:1/x:scientific');
    });

    it('standard: 1/x 走普通键位', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('1/x', MODE_STANDARD, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('calculatorKey:1/x:');
    });

    it('计算器/程序员共用内存与历史动作', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('MS', MODE_STANDARD, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('memoryStore');
      expect(routeShortcut('history', MODE_PROGRAMMER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('toggleHistoryPanel');
    });

    it('programmer: = / 运算符 / 数字门禁', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('=', MODE_PROGRAMMER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('programmerKey:=:equals');
      expect(routeShortcut('%', MODE_PROGRAMMER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('programmerKey:mod:operator');
      expect(routeShortcut('+', MODE_PROGRAMMER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('programmerKey:+:operator');
      expect(routeShortcut('A', MODE_PROGRAMMER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('programmerKey:A:number');
      expect(routeShortcut('.', MODE_PROGRAMMER, false, targets)).assertFalse();
    });

    it('converter/currency: 共用数字面板，编辑键按模式落点', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('5', MODE_CONVERTER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('unitKey:5:number');
      expect(routeShortcut('⌫', MODE_CONVERTER, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('unitKey:⌫:operator');
      expect(routeShortcut('±', MODE_CURRENCY, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('currencyKey:±:operator');
      expect(routeShortcut('7', MODE_CURRENCY, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('currencyKey:7:number');
    });

    it('graphing: Ctrl+加/减号走缩放通道', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('graph-zoom-in', MODE_GRAPHING, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('graphZoom:in');
      expect(routeShortcut('graph-zoom-out', MODE_GRAPHING, false, targets)).assertTrue();
      expect(targets.last()).assertEqual('graphZoom:out');
    });

    it('设置页/侧边栏打开时全部不响应', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('5', MODE_STANDARD, true, targets)).assertFalse();
      expect(routeShortcut('history', MODE_PROGRAMMER, true, targets)).assertFalse();
      expect(targets.calls.length).assertEqual(0);
    });

    it('日期/设置模式（无快捷键）返回 false', 0, () => {
      const targets = new RecordingTargets();
      expect(routeShortcut('5', MODE_DATE, false, targets)).assertFalse();
      expect(routeShortcut('MS', MODE_SETTINGS, false, targets)).assertFalse();
    });
  });
}