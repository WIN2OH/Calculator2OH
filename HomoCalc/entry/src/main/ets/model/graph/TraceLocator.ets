/**
 * 曲线追踪定位：从绘制缓存中找距指针最近的曲线点，并格式化坐标文本。
 *
 * 从 GraphingView 迁出（阶段 2 第二批）。纯函数，不依赖 ArkUI，可在 Node 下测试。
 */

import { EquationKind, PlottableEquation } from './PlottableEquation';
import { Viewport } from './Viewport';
import { screenToWorldX, screenToWorldY, worldToScreenX, worldToScreenY } from './ViewportTransform';

/** 一次最近点查询的全部输入（绘制缓存 + 视口 + 直线方程） */
export class TraceQuery {
  viewport: Viewport;
  canvasWidth: number;
  canvasHeight: number;
  curveSamples: number[][];
  traceSegments: number[][];
  equations: PlottableEquation[];

  constructor(viewport: Viewport, canvasWidth: number, canvasHeight: number,
    curveSamples: number[][], traceSegments: number[][], equations: PlottableEquation[]) {
    this.viewport = viewport;
    this.canvasWidth = canvasWidth;
    this.canvasHeight = canvasHeight;
    this.curveSamples = curveSamples;
    this.traceSegments = traceSegments;
    this.equations = equations;
  }
}

/**
 * 查找所有可见曲线上距指针最近的点（屏幕像素距离）。
 * 数据源为绘制时缓存的采样点/线段，直接扫描无需重新求值。
 * 返回 [x, y] 数学坐标，无可见曲线时返回 null。
 */
export function findNearestCurvePoint(mx: number, my: number, query: TraceQuery): number[] | null {
  const w = query.canvasWidth;
  const h = query.canvasHeight;
  const vp = query.viewport;
  const px = worldToScreenX(vp, mx, w);
  const py = worldToScreenY(vp, my, h);
  let bestDist = Number.MAX_VALUE;
  let bestX = NaN;
  let bestY = NaN;

  // y=f(x) 曲线采样点
  for (const s of query.curveSamples) {
    const dx = worldToScreenX(vp, s[0], w) - px;
    const dy = worldToScreenY(vp, s[1], h) - py;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist < bestDist) {
      bestDist = dist;
      bestX = s[0];
      bestY = s[1];
    }
  }

  // 隐式曲线线段：点到线段投影
  for (const seg of query.traceSegments) {
    const vx = seg[2] - seg[0];
    const vy = seg[3] - seg[1];
    const len2 = vx * vx + vy * vy;
    let t = len2 > 0 ? ((px - seg[0]) * vx + (py - seg[1]) * vy) / len2 : 0;
    t = Math.max(0, Math.min(1, t));
    const qx = seg[0] + t * vx;
    const qy = seg[1] + t * vy;
    const dx = qx - px;
    const dy = qy - py;
    const dist = Math.sqrt(dx * dx + dy * dy);
    if (dist < bestDist) {
      bestDist = dist;
      bestX = screenToWorldX(vp, qx, w);
      bestY = screenToWorldY(vp, qy, h);
    }
  }

  // x = 常数 / y = 常数 直线
  for (const item of query.equations) {
    if (!item.visible || !item.valid) {
      continue;
    }
    if (item.kind === EquationKind.VerticalLine) {
      if (item.verticalX < vp.xMin || item.verticalX > vp.xMax) {
        continue;
      }
      const dist = Math.abs(worldToScreenX(vp, item.verticalX, w) - px);
      if (dist < bestDist) {
        bestDist = dist;
        bestX = item.verticalX;
        bestY = my;
      }
    } else if (item.kind === EquationKind.HorizontalLine) {
      if (item.horizontalY < vp.yMin || item.horizontalY > vp.yMax) {
        continue;
      }
      const dist = Math.abs(worldToScreenY(vp, item.horizontalY, h) - py);
      if (dist < bestDist) {
        bestDist = dist;
        bestX = mx;
        bestY = item.horizontalY;
      }
    }
  }

  if (bestDist === Number.MAX_VALUE) {
    return null;
  }
  return [bestX, bestY];
}

/** 坐标提示文本：x 保留 6 位有效数字，y 保留 15 位小数（对齐 Windows 版样式） */
export function formatTraceLabel(x: number, y: number): string {
  const fx = parseFloat(x.toPrecision(6)).toString();
  return '(' + fx + ', ' + y.toFixed(15) + ')';
}
