import { describe, it, expect } from '@ohos/hypium';
import { Viewport } from '../main/ets/model/graph/Viewport';
import { EquationKind, PlottableEquation } from '../main/ets/model/graph/PlottableEquation';
import { TraceQuery, findNearestCurvePoint, formatTraceLabel } from '../main/ets/model/graph/TraceLocator';
import { Token } from '../main/ets/model/FunctionPlotterEngine';

/** 最小可实现方程（追踪只读取 kind/可见性/直线坐标） */
class TraceEquation implements PlottableEquation {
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

  constructor(kind: number, x: number, y: number) {
    this.kind = kind;
    this.verticalX = x;
    this.horizontalY = y;
  }

  color(): string {
    return '#000000';
  }
}

function query(viewport: Viewport, curves: number[][], segments: number[][],
  equations: PlottableEquation[]): TraceQuery {
  return new TraceQuery(viewport, 800, 600, curves, segments, equations);
}

export default function graphTraceTest() {
  describe('GraphTrace', () => {
    it('finds the nearest sampled curve point in screen space', 0, () => {
      const vp = new Viewport(-10, 10, -5, 5);
      const result = findNearestCurvePoint(0, 0, query(vp, [[0, 0], [5, 5]], [], []));
      expect(result === null ? -1 : result[0]).assertEqual(0);
      expect(result === null ? -1 : result[1]).assertEqual(0);

      // 指针在 (4.5, 0) 世界坐标：更接近采样点 (5,5) 的屏幕位置？
      // 屏幕距离：候选 (0,0) → 180px；候选 (5,5) → 20px 级别，选 (5,5)
      const near = findNearestCurvePoint(4.5, 4.5, query(vp, [[0, 0], [5, 5]], [], []));
      expect(near === null ? -1 : near[0]).assertEqual(5);
      expect(near === null ? -1 : near[1]).assertEqual(5);
    });

    it('locates points on horizontal and vertical lines', 0, () => {
      const vp = new Viewport(-10, 10, -5, 5);
      const horizontal = new TraceEquation(EquationKind.HorizontalLine, NaN, 2);
      const result = findNearestCurvePoint(0, 2, query(vp, [], [], [horizontal]));
      expect(result === null ? -1 : result[0]).assertEqual(0);
      expect(result === null ? -1 : result[1]).assertEqual(2);

      const vertical = new TraceEquation(EquationKind.VerticalLine, -3, NaN);
      const result2 = findNearestCurvePoint(-3, 1, query(vp, [], [], [vertical]));
      expect(result2 === null ? -1 : result2[0]).assertEqual(-3);
      expect(result2 === null ? -1 : result2[1]).assertEqual(1);

      // 隐藏的直线不参与追踪
      const hidden = new TraceEquation(EquationKind.VerticalLine, -3, NaN);
      hidden.visible = false;
      expect(findNearestCurvePoint(-3, 1, query(vp, [], [], [hidden])) === null).assertTrue();
    });

    it('projects onto cached implicit-curve segments', 0, () => {
      const vp = new Viewport(-10, 10, -5, 5);
      // 屏幕中心水平线段 (400,300) → (500,300)；指针 (0,0) 的屏幕位置是 (400,300)
      const result = findNearestCurvePoint(0, 0, query(vp, [], [[400, 300, 500, 300]], []));
      expect(result === null ? -1 : Math.abs(result[0]) < 1e-9).assertTrue();
      expect(result === null ? -1 : Math.abs(result[1]) < 1e-9).assertTrue();

      // 指针在世界 (5,0)（屏幕 600,300），投影到线段右端点 (500,300) → 世界 (2.5, 0)
      const projected = findNearestCurvePoint(5, 0, query(vp, [], [[400, 300, 500, 300]], []));
      expect(projected === null ? -1 : projected[0]).assertEqual(2.5);
      expect(projected === null ? -1 : projected[1]).assertEqual(0);
    });

    it('returns null when nothing is close enough to locate', 0, () => {
      const vp = new Viewport(-10, 10, -5, 5);
      expect(findNearestCurvePoint(0, 0, query(vp, [], [], [])) === null).assertTrue();
    });

    it('formats trace labels like the Windows panel', 0, () => {
      expect(formatTraceLabel(1.23456789, 2.5)).assertEqual('(1.23457, 2.500000000000000)');
      expect(formatTraceLabel(0, 0)).assertEqual('(0, 0.000000000000000)');
      expect(formatTraceLabel(-1 / 3, -2)).assertEqual('(-0.333333, -2.000000000000000)');
    });
  });
}
