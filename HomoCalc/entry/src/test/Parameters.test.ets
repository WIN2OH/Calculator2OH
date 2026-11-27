import { describe, it, expect } from '@ohos/hypium';
import { FunctionPlotterEngine, Token } from '../main/ets/model/FunctionPlotterEngine';
import {
  clampParameterValue,
  collectParameterNames,
  DEFAULT_PARAMETER_STEP,
  DEFAULT_PARAMETER_VALUE,
  formatParameterNumber,
  ParameterState,
  parameterDecimalPlaces,
  parameterValueMap,
  snapParameterValue,
  syncParameterStates
} from '../main/ets/model/graph/Parameters';

/**
 * 自定义参数模型测试：
 * 锁定「按首次出现顺序收集 / 默认值 / 保留用户调整 / 删除方程后清理」的契约，
 * 以及引擎侧参数求值（ax+b、隐式方程）的配合。
 */
export default function parametersTest() {
  describe('Parameters', () => {
    it('collects parameter names in first-appearance order', 0, () => {
      const engine = new FunctionPlotterEngine();
      const first: Token[] = engine.parseToTokens('a*x+b');
      const second: Token[] = engine.parseToTokens('b*x+c');
      const names: string[] = collectParameterNames([first, second]);
      expect(names.length).assertEqual(3);
      expect(names[0]).assertEqual('a');
      expect(names[1]).assertEqual('b');
      expect(names[2]).assertEqual('c');
    });

    it('ignores x, y, constants and functions when collecting', 0, () => {
      const engine = new FunctionPlotterEngine();
      const tokens: Token[] = engine.parseToTokens('sin(x)+y*pi+e');
      expect(collectParameterNames([tokens]).length).assertEqual(0);
    });

    it('creates default state for new parameters', 0, () => {
      const states = syncParameterStates([], ['a', 'b']);
      expect(states.length).assertEqual(2);
      expect(states[0].name).assertEqual('a');
      expect(states[0].value).assertEqual(DEFAULT_PARAMETER_VALUE);
      expect(states[0].step).assertEqual(DEFAULT_PARAMETER_STEP);
    });

    it('keeps user-adjusted values and ranges while parameters stay in use', 0, () => {
      const previous: ParameterState[] = [new ParameterState('a', 2.5, -10, 10, 0.5)];
      const next = syncParameterStates(previous, ['a', 'b']);
      expect(next[0]).assertEqual(previous[0]);
      expect(next[0].value).assertEqual(2.5);
      expect(next[0].max).assertEqual(10);
      expect(next[1].value).assertEqual(DEFAULT_PARAMETER_VALUE);
    });

    it('returns the same array when the parameter set is unchanged', 0, () => {
      const previous: ParameterState[] = [new ParameterState('a')];
      expect(syncParameterStates(previous, ['a'])).assertEqual(previous);
    });

    it('drops parameters no longer used by any equation', 0, () => {
      const previous: ParameterState[] = [new ParameterState('a'), new ParameterState('b')];
      const next = syncParameterStates(previous, ['b']);
      expect(next.length).assertEqual(1);
      expect(next[0].name).assertEqual('b');
    });

    it('clamps parameter values into the slider range', 0, () => {
      expect(clampParameterValue(12, -5, 5)).assertEqual(5);
      expect(clampParameterValue(-12, -5, 5)).assertEqual(-5);
      expect(clampParameterValue(1.5, -5, 5)).assertEqual(1.5);
      expect(clampParameterValue(NaN, -5, 5)).assertEqual(-5);
    });

    it('snaps slider values to the step grid and removes float noise', 0, () => {
      // 5.400000000000001 与更明显的 5.400001 都应回到 5.4
      expect(snapParameterValue(5.400000000000001, -5, 0.1)).assertEqual(5.4);
      expect(snapParameterValue(5.400001, -5, 0.1)).assertEqual(5.4);
      expect(snapParameterValue(0.30000000000000004, 0, 0.01)).assertEqual(0.3);
      expect(snapParameterValue(-4.999999999, -5, 0.1)).assertEqual(-5);
      // min 自身带小数时应保留其精度（网格以 min 为原点）
      expect(snapParameterValue(-4.930000001, -5.03, 0.1)).assertEqual(-4.93);
      // 非法 step 不吸附
      expect(snapParameterValue(1.5, -5, 0)).assertEqual(1.5);
    });

    it('formats parameter numbers without binary tails', 0, () => {
      expect(formatParameterNumber(5.400000000000001)).assertEqual('5.4');
      expect(formatParameterNumber(0.1 + 0.2)).assertEqual('0.3');
      expect(formatParameterNumber(15)).assertEqual('15');
      expect(formatParameterNumber(-5.03)).assertEqual('-5.03');
      expect(parameterDecimalPlaces(0.1)).assertEqual(1);
      expect(parameterDecimalPlaces(0.01)).assertEqual(2);
      expect(parameterDecimalPlaces(1e-7)).assertEqual(7);
    });

    it('builds an engine value map from parameter states', 0, () => {
      const map = parameterValueMap([new ParameterState('a', 2), new ParameterState('b', -3)]);
      expect(map.get('a')).assertEqual(2);
      expect(map.get('b')).assertEqual(-3);
    });

    it('evaluates equations with custom parameters', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('y=ax+b')).assertTrue();
      const values: Map<string, number> = new Map<string, number>();
      values.set('a', 2);
      values.set('b', 1);
      engine.setParameterValues(values);
      expect(engine.evaluateAt(3)).assertEqual(7);
      expect(engine.evaluateAt(-1)).assertEqual(-1);

      // 参数默认值 1：未登记时 ax+b 在 x=2 处为 3
      const fallback = new FunctionPlotterEngine();
      expect(fallback.parseExpression('ax+b')).assertTrue();
      expect(fallback.evaluateAt(2)).assertEqual(3);
    });

    it('rejects the imaginary unit i', 0, () => {
      const engine = new FunctionPlotterEngine();
      expect(engine.parseExpression('i*x')).assertFalse();
      expect(engine.parseExpression('sin(i)')).assertFalse();
      // pi / e 等常量不受影响
      expect(engine.parseExpression('pi+e*x')).assertTrue();
    });

    it('treats x=a as an implicit vertical line', 0, () => {
      const engine = new FunctionPlotterEngine();
      // 右端含字母（参数）走隐式等式，画出随参数移动的竖线
      expect(engine.detectEquality('x=a')).assertTrue();
      // 纯常数右端仍保持固定竖线分类
      expect(engine.detectEquality('x=5')).assertFalse();
      expect(engine.detectVerticalLine('x=5')).assertEqual(5);
      const values: Map<string, number> = new Map<string, number>();
      values.set('a', 3);
      engine.setParameterValues(values);
      const left: Token[] = engine.parseToTokens('x');
      const right: Token[] = engine.parseToTokens('a');
      expect(engine.evaluateEqualityAt(left, right, 3, 7)).assertEqual(0);
      expect(engine.evaluateEqualityAt(left, right, 1, 7)).assertEqual(-2);
    });

    it('supports parameters in implicit equations', 0, () => {
      const engine = new FunctionPlotterEngine();
      const left: Token[] = engine.parseToTokens('x^2+y^2');
      const right: Token[] = engine.parseToTokens('a');
      const values: Map<string, number> = new Map<string, number>();
      values.set('a', 25);
      engine.setParameterValues(values);
      // x²+y²=25 上 (5,0) 在曲线上、(0,0) 不在
      expect(Math.abs(engine.evaluateEqualityAt(left, right, 5, 0)) < 1e-9).assertTrue();
      expect(engine.evaluateEqualityAt(left, right, 0, 0)).assertEqual(-25);
    });
  });
}
