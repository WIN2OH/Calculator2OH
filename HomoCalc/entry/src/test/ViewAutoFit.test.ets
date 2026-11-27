import { describe, it, expect } from '@ohos/hypium';
import { FunctionPlotterEngine, Token } from '../main/ets/model/FunctionPlotterEngine';
import { EquationKind, PlottableEquation } from '../main/ets/model/graph/PlottableEquation';
import { ViewAutoFit } from '../main/ets/model/graph/ViewAutoFit';
import { Viewport } from '../main/ets/model/graph/Viewport';

/**
 * 视图自动适配（原版「重置视图」自动刷新行为）测试：
 * 锁定按方程自动调整 x/y 最大值最小值的采样拟合契约。
 */

/** 最小可实现方程 */
class FitEquation implements PlottableEquation {
  kind: number = EquationKind.Curve;
  visible: boolean = true;
  valid: boolean = true;
  lineStyle: string = 'solid';
  tokens: Token[] = [];
  isInequality: boolean = false;
  inequalityOp: string = '';
  leftTokens: Token[] = [];
  rightTokens: Token[] = [];
  isEquality: boolean = false;
  eqLeftTokens: Token[] = [];
  eqRightTokens: Token[] = [];
  verticalX: number = NaN;
  horizontalY: number = NaN;

  color(): string {
    return '#000000';
  }
}

function curveOf(engine: FunctionPlotterEngine, text: string): FitEquation {
  const eq = new FitEquation();
  eq.kind = EquationKind.Curve;
  eq.tokens = engine.parseToTokens(text);
  eq.valid = engine.validateTokens(eq.tokens);
  return eq;
}

function inequalityOf(engine: FunctionPlotterEngine, left: string, right: string, op: string): FitEquation {
  const eq = new FitEquation();
  eq.kind = EquationKind.Inequality;
  eq.isInequality = true;
  eq.inequalityOp = op;
  eq.leftTokens = engine.parseToTokens(left);
  eq.rightTokens = engine.parseToTokens(right);
  return eq;
}

function verticalLineOf(x: number): FitEquation {
  const eq = new FitEquation();
  eq.kind = EquationKind.VerticalLine;
  eq.verticalX = x;
  return eq;
}

function horizontalLineOf(y: number): FitEquation {
  const eq = new FitEquation();
  eq.kind = EquationKind.HorizontalLine;
  eq.horizontalY = y;
  return eq;
}

function between(v: number, lo: number, hi: number): boolean {
  return v >= lo && v <= hi;
}

export default function viewAutoFitTest() {
  describe('ViewAutoFit', () => {
    it('falls back to the original default view without plottable equations', 0, () => {
      const engine = new FunctionPlotterEngine();
      const empty = ViewAutoFit.fit(engine, []);
      expect(empty.xMin).assertEqual(-10);
      expect(empty.xMax).assertEqual(10);
      expect(empty.yMin).assertEqual(-10);
      expect(empty.yMax).assertEqual(10);

      // 无效 / 隐藏方程不参与拟合
      const blank = curveOf(engine, '');
      expect(blank.valid).assertFalse();
      const hidden = curveOf(engine, 'x^2');
      hidden.visible = false;
      const fitted = ViewAutoFit.fit(engine, [blank, hidden]);
      expect(fitted.xMin).assertEqual(-10);
      expect(fitted.xMax).assertEqual(10);
      expect(fitted.yMin).assertEqual(-10);
      expect(fitted.yMax).assertEqual(10);
    });

    it('keeps the default x window and fits y for x^2', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, 'x^2')]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      // y ∈ [0, 100] 加 10% 边距 → 约 [-10, 110]
      expect(between(vp.yMin, -11, 0)).assertTrue();
      expect(between(vp.yMax, 100, 115)).assertTrue();
    });

    it('expands y to cover steep linear functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, '1000x')]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      expect(vp.yMax >= 10000).assertTrue();
      expect(vp.yMin <= -10000).assertTrue();
    });

    it('fits y tightly for sin(x)', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, 'sin(x)')]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      // [-1, 1] 外扩约 1 → 约 [-2, 2]
      expect(between(vp.yMin, -2.2, -1.5)).assertTrue();
      expect(between(vp.yMax, 1.5, 2.2)).assertTrue();
    });

    it('falls back to the default window for asymptotic functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      // tan(x)：网格采样全有限但跳变巨大 → 间断回退
      const tan = ViewAutoFit.fit(engine, [curveOf(engine, 'tan(x)')]);
      expect(tan.xMin).assertEqual(-10);
      expect(tan.xMax).assertEqual(10);
      expect(tan.yMin).assertEqual(-10);
      expect(tan.yMax).assertEqual(10);

      // 1/(x-3)：极点采样为 ±∞ → 间断回退
      const pole = ViewAutoFit.fit(engine, [curveOf(engine, '1/(x-3)')]);
      expect(pole.xMin).assertEqual(-10);
      expect(pole.xMax).assertEqual(10);
      expect(pole.yMin).assertEqual(-10);
      expect(pole.yMax).assertEqual(10);
    });

    it('keeps the default window for half-domain functions like sqrt(x)', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, 'sqrt(x)')]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      expect(vp.yMin).assertEqual(-10);
      expect(vp.yMax).assertEqual(10);
    });

    it('frames the domain edge for shifted-domain functions', 0, () => {
      const engine = new FunctionPlotterEngine();
      // sqrt(x-25)：默认窗口内无采样 → 宽窗口找到 [25, 1000] → 框住 [23, 43]
      const shifted = ViewAutoFit.fit(engine, [curveOf(engine, 'sqrt(x-25)')]);
      expect(between(shifted.xMin, 22, 25)).assertTrue();
      expect(between(shifted.xMax, 42, 45)).assertTrue();
      expect(shifted.yMin).assertEqual(-10);
      expect(shifted.yMax).assertEqual(10);

      // ln(x-25) 同样框住域边界
      const ln = ViewAutoFit.fit(engine, [curveOf(engine, 'ln(x-25)')]);
      expect(between(ln.xMin, 22, 26)).assertTrue();
      expect(between(ln.xMax, 42, 46)).assertTrue();

      // ln(x-3)：默认窗口内只有右半段 → 域边界框选 [1.5, 21.5]
      const near = ViewAutoFit.fit(engine, [curveOf(engine, 'ln(x-3)')]);
      expect(between(near.xMin, 0, 3)).assertTrue();
      expect(between(near.xMax, 20, 23)).assertTrue();
    });

    it('centers the window on a standalone vertical line', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [verticalLineOf(100)]);
      // 独立垂直线：以常数为中心取原版默认宽度 20
      expect(vp.xMin).assertEqual(90);
      expect(vp.xMax).assertEqual(110);
      expect(vp.yMin).assertEqual(-10);
      expect(vp.yMax).assertEqual(10);
    });

    it('centers small y ranges around horizontal lines', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [horizontalLineOf(5)]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      // [5, 5] → 最小跨度 [4, 6] → 边距 [3, 7]
      expect(between(vp.yMin, 3, 4.2)).assertTrue();
      expect(between(vp.yMax, 5.8, 7)).assertTrue();
    });

    it('fits the boundary of y > f(x) inequalities', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [inequalityOf(engine, 'y', 'x^2', '>')]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      expect(vp.yMax >= 100).assertTrue();
      expect(vp.yMin <= 0).assertTrue();
    });

    it('fits implicit equalities to the contour bounding box', 0, () => {
      const engine = new FunctionPlotterEngine();
      const eq = new FitEquation();
      eq.kind = EquationKind.Equality;
      eq.isEquality = true;
      eq.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      eq.eqRightTokens = engine.parseToTokens('25');
      const vp = ViewAutoFit.fit(engine, [eq]);
      // 半径 5 的圆：包围盒 ±5 再加 10% 边距 → 约 ±6
      expect(between(vp.xMin, -7, -5)).assertTrue();
      expect(between(vp.xMax, 5, 7)).assertTrue();
      expect(between(vp.yMin, -7, -5)).assertTrue();
      expect(between(vp.yMax, 5, 7)).assertTrue();
    });

    it('fits large implicit contours by probing wider windows', 0, () => {
      const engine = new FunctionPlotterEngine();
      const eq = new FitEquation();
      eq.kind = EquationKind.Equality;
      eq.isEquality = true;
      eq.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      eq.eqRightTokens = engine.parseToTokens('10000');
      const vp = ViewAutoFit.fit(engine, [eq]);
      // 半径 100 的圆：±10/±100 探测窗口 → ±100 加 10% 边距
      expect(between(vp.xMin, -120, -105)).assertTrue();
      expect(between(vp.xMax, 105, 120)).assertTrue();
      expect(between(vp.yMin, -120, -105)).assertTrue();
      expect(between(vp.yMax, 105, 120)).assertTrue();
    });

    it('fits implicit contours that use custom parameters', 0, () => {
      const engine = new FunctionPlotterEngine();
      const values: Map<string, number> = new Map<string, number>();
      values.set('a', 25);
      engine.setParameterValues(values);
      const eq = new FitEquation();
      eq.kind = EquationKind.Equality;
      eq.isEquality = true;
      eq.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      eq.eqRightTokens = engine.parseToTokens('a');
      const vp = ViewAutoFit.fit(engine, [eq]);
      // 参数 a=25 → 半径 5 的圆，包围盒 ±5 加 10% 边距 → 约 ±6
      expect(between(vp.xMin, -7, -5)).assertTrue();
      expect(between(vp.xMax, 5, 7)).assertTrue();
      expect(between(vp.yMin, -7, -5)).assertTrue();
      expect(between(vp.yMax, 5, 7)).assertTrue();
    });

    it('fits the implicit boundary of inequalities', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [inequalityOf(engine, 'x^2+y^2', '1', '<=')]);
      expect(between(vp.xMin, -3, -1.5)).assertTrue();
      expect(between(vp.xMax, 1.5, 3)).assertTrue();
      expect(between(vp.yMin, -3, -1.5)).assertTrue();
      expect(between(vp.yMax, 1.5, 3)).assertTrue();
    });

    it('keeps the default window when an implicit equation has no contour', 0, () => {
      const engine = new FunctionPlotterEngine();
      const emptySet = new FitEquation();
      emptySet.kind = EquationKind.Equality;
      emptySet.isEquality = true;
      emptySet.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      emptySet.eqRightTokens = engine.parseToTokens('0');
      const vp = ViewAutoFit.fit(engine, [emptySet]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      expect(vp.yMin).assertEqual(-10);
      expect(vp.yMax).assertEqual(10);

      const negative = new FitEquation();
      negative.kind = EquationKind.Equality;
      negative.isEquality = true;
      negative.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      negative.eqRightTokens = engine.parseToTokens('-1');
      const fallback = ViewAutoFit.fit(engine, [negative]);
      expect(fallback.xMin).assertEqual(-10);
      expect(fallback.xMax).assertEqual(10);
    });

    it('unions implicit contour bounds with other curves', 0, () => {
      const engine = new FunctionPlotterEngine();
      const circle = new FitEquation();
      circle.kind = EquationKind.Equality;
      circle.isEquality = true;
      circle.eqLeftTokens = engine.parseToTokens('x^2+y^2');
      circle.eqRightTokens = engine.parseToTokens('25');
      const vp = ViewAutoFit.fit(engine, [circle, curveOf(engine, 'x^2')]);
      // 圆给出 x ≈ ±6、y ≈ ±6；抛物线保留默认 x 并把 y 扩到 100 以上
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      expect(vp.yMax >= 100).assertTrue();
      expect(vp.yMin <= -5).assertTrue();
    });

    it('shrinks polynomial tail windows to the extrema core', 0, () => {
      const engine = new FunctionPlotterEngine();
      // x⁴+x³−2x²−3x+2：默认 ±10 内尾部到 1e4，收缩后应框住内部极值附近
      const quartic = ViewAutoFit.fit(engine,
        [curveOf(engine, 'x^4+x^3-2*x^2-3*x+2')]);
      expect(quartic.xMin >= -2.5 && quartic.xMin <= -1.5).assertTrue();
      expect(quartic.xMax >= 1.5 && quartic.xMax <= 2.5).assertTrue();
      expect(quartic.yMax < 20).assertTrue();
      expect(quartic.yMin > -5).assertTrue();

      // 三次式同样收缩到两个极值附近
      const cubic = ViewAutoFit.fit(engine, [curveOf(engine, 'x^3-2*x^2-3*x+2')]);
      expect(cubic.xMin > -3 && cubic.xMax < 4).assertTrue();
      expect(cubic.yMax < 10).assertTrue();

      // 单极值抛物线保持默认 x 窗口（原版重置视图行为不变）
      const parabola = ViewAutoFit.fit(engine, [curveOf(engine, 'x^2')]);
      expect(parabola.xMin).assertEqual(-10);
      expect(parabola.xMax).assertEqual(10);
    });

    it('unions multiple equations and extends for vertical lines', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, 'x^2'), verticalLineOf(100)]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax >= 100).assertTrue();
      expect(vp.yMax >= 100).assertTrue();
      expect(vp.yMin <= 0).assertTrue();
    });

    it('combines curves with horizontal lines', 0, () => {
      const engine = new FunctionPlotterEngine();
      const vp = ViewAutoFit.fit(engine, [curveOf(engine, 'sin(x)'), horizontalLineOf(5)]);
      expect(vp.xMin).assertEqual(-10);
      expect(vp.xMax).assertEqual(10);
      // sin [-2,2] ∪ 常数 5 → 约 [-2, 5] 加边距
      expect(vp.yMin >= -3.5 && vp.yMin <= -1.5).assertTrue();
      expect(vp.yMax >= 5).assertTrue();
      expect(vp.yMax <= 7).assertTrue();
    });
  });
}
