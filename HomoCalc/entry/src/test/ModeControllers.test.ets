import { describe, it, expect } from '@ohos/hypium';
import { CalculatorModeController } from '../main/ets/model/modes/CalculatorModeController';
import { ProgrammerModeController } from '../main/ets/model/modes/ProgrammerModeController';
import { UnitModeController } from '../main/ets/model/modes/UnitModeController';
import { CurrencyModeController } from '../main/ets/model/modes/CurrencyModeController';
import { DateModeController } from '../main/ets/model/modes/DateModeController';

/**
 * 模式控制器测试（阶段 3A）。
 *
 * 这些用例锁定从 Index.ets 迁出的模式业务语义，页面只做快照投影：
 * 按键 token 分派、角度制循环、程序员进制门禁、单位 ± 门禁、
 * 货币汇率行格式、日期结果读取。新增模式控制器时应补一条「必响应按键」用例。
 */
export default function modeControllersTest() {
  describe('ModeControllers', () => {
    it('calculator: 数字与等号走计算器引擎', 0, () => {
      const controller = new CalculatorModeController();
      controller.handleKey('1', '');
      controller.handleKey('+', '');
      controller.handleKey('2', '');
      controller.handleKey('=', '');
      expect(controller.getSnapshot().display).assertEqual('3');
    });

    it('calculator: 科学键位按 kind 分派', 0, () => {
      const controller = new CalculatorModeController();
      controller.handleKey('3', 'number');
      controller.handleKey('0', 'number');
      controller.handleKey('sin', 'scientific');
      expect(controller.getSnapshot().display).assertEqual('0.5');
    });

    it('calculator: 括号走表达式入口而不是普通运算符', 0, () => {
      const controller = new CalculatorModeController();
      controller.handleKey('(', 'operator');
      controller.handleKey('1', 'number');
      controller.handleKey('+', 'operator');
      controller.handleKey('2', 'number');
      controller.handleKey(')', 'operator');
      controller.handleKey('=', 'operator');
      expect(controller.getSnapshot().display).assertEqual('3');
    });

    it('calculator: 角度制按 DEG → RAD → GRAD 循环', 0, () => {
      const controller = new CalculatorModeController();
      expect(controller.cycleAngleMode()).assertEqual('RAD');
      expect(controller.cycleAngleMode()).assertEqual('GRAD');
      expect(controller.cycleAngleMode()).assertEqual('DEG');
    });

    it('calculator: 记忆存取经控制器委托到引擎', 0, () => {
      const controller = new CalculatorModeController();
      controller.handleKey('7', '');
      controller.memoryStore();
      controller.handleKey('C', 'operator');
      controller.memoryRecall();
      expect(controller.getSnapshot().display).assertEqual('7');
      expect(controller.getSnapshot().hasMemory).assertTrue();
      controller.memoryClear();
      expect(controller.getSnapshot().hasMemory).assertFalse();
    });

    it('programmer: 键盘输入按当前进制门禁', 0, () => {
      const controller = new ProgrammerModeController();
      expect(controller.isInputEnabled('A')).assertFalse();
      expect(controller.isInputEnabled('9')).assertTrue();
      controller.setRadix(16);
      expect(controller.isInputEnabled('A')).assertTrue();
      expect(controller.isInputEnabled('F')).assertTrue();
      controller.setRadix(2);
      expect(controller.isInputEnabled('1')).assertTrue();
      expect(controller.isInputEnabled('2')).assertFalse();
      expect(controller.isInputEnabled('A')).assertFalse();
    });

    it('programmer: 数字与十六进制字母输入', 0, () => {
      const controller = new ProgrammerModeController();
      controller.setRadix(16);
      controller.handleKey('A', 'number');
      expect(controller.getSnapshot().display).assertEqual('A');
      controller.handleKey('F', 'number');
      expect(controller.getSnapshot().display).assertEqual('AF');
      controller.handleKey('C', 'operator');
      expect(controller.getSnapshot().display).assertEqual('0');
    });

    it('programmer: 位宽与位翻转走控制器', 0, () => {
      const controller = new ProgrammerModeController();
      controller.setBitWidth(8);
      expect(controller.getSnapshot().bitWidth).assertEqual(8);
      controller.handleKey('1', 'number');
      controller.toggleBit(1);
      expect(controller.getSnapshot().display).assertEqual('3');
    });

    it('unit: ± 受分类 allowNegative 门禁', 0, () => {
      const controller = new UnitModeController();
      controller.handleKey('1', 'number');
      controller.handleKey('±', 'operator');
      expect(controller.getSnapshot().input).assertEqual('1');
      controller.selectCategory('temperature');
      controller.handleKey('1', 'number');
      controller.handleKey('±', 'operator');
      expect(controller.getSnapshot().input).assertEqual('-1');
    });

    it('currency: 汇率行格式与输入编辑', 0, () => {
      const controller = new CurrencyModeController();
      expect(controller.exchangeRateText().startsWith('1 CNY = ')).assertTrue();
      controller.handleKey('5', 'number');
      expect(controller.getSnapshot().input).assertEqual('5');
      controller.handleKey('⌫', 'operator');
      expect(controller.getSnapshot().input).assertEqual('0');
      controller.selectFromCurrency('EUR');
      expect(controller.getSnapshot().fromCurrency.code).assertEqual('EUR');
    });

    it('currency: 点击切换活跃侧后按底部值换算', 0, () => {
      const controller = new CurrencyModeController();
      controller.handleKey('5', 'number');
      expect(controller.getSnapshot().output).assertEqual('0.69');
      controller.setActiveSide('to');
      controller.handleKey('1', 'number');
      const snapshot = controller.getSnapshot();
      expect(snapshot.activeSide).assertEqual('to');
      expect(snapshot.output).assertEqual('1');
      expect(snapshot.input).assertEqual('7.24');
      controller.handleKey('⌫', 'operator');
      expect(controller.getSnapshot().output).assertEqual('0');
    });

    it('date: 结果读取经控制器', 0, () => {
      const controller = new DateModeController();
      controller.setFromDate(new Date(2024, 0, 1));
      controller.setToDate(new Date(2024, 0, 31));
      expect(controller.getDiffResult().totalDays).assertEqual(30);
      controller.setOffsetFromDate(new Date(2024, 0, 1));
      controller.setDayOffset(30);
      controller.setAddDirection(true);
      expect(controller.getOffsetResult().outOfBound).assertFalse();
    });
  });
}
