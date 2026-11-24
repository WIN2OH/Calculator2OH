/**
 * 画布坐标 ↔ 世界坐标变换，以及网格步长选择。
 *
 * 纯函数：不依赖 ArkUI，可在 Node 下测试。
 */

import { Viewport } from './Viewport';

export function worldToScreenX(viewport: Viewport, worldX: number, canvasWidth: number): number {
  return ((worldX - viewport.xMin) / (viewport.xMax - viewport.xMin)) * canvasWidth;
}

export function worldToScreenY(viewport: Viewport, worldY: number, canvasHeight: number): number {
  return canvasHeight - ((worldY - viewport.yMin) / (viewport.yMax - viewport.yMin)) * canvasHeight;
}

export function screenToWorldX(viewport: Viewport, screenX: number, canvasWidth: number): number {
  if (canvasWidth === 0) {
    return viewport.xMin;
  }
  return viewport.xMin + (screenX / canvasWidth) * (viewport.xMax - viewport.xMin);
}

export function screenToWorldY(viewport: Viewport, screenY: number, canvasHeight: number): number {
  if (canvasHeight === 0) {
    return viewport.yMax;
  }
  return viewport.yMax - (screenY / canvasHeight) * (viewport.yMax - viewport.yMin);
}

/** 1-2-5 序列的网格步长：约 10 条网格线 */
export function calculateStep(range: number): number {
  const rawStep: number = range / 10;
  const magnitude: number = Math.pow(10, Math.floor(Math.log10(rawStep)));
  const normalized: number = rawStep / magnitude;
  let step: number;
  if (normalized < 1.5) {
    step = 1;
  } else if (normalized < 3) {
    step = 2;
  } else if (normalized < 7) {
    step = 5;
  } else {
    step = 10;
  }
  return step * magnitude;
}

/** 网格刻度文本：整数直出，小数最多 4 位；0 不标注 */
export function formatTick(value: number): string {
  if (Math.abs(value) < 1e-9) {
    return '';
  }
  if (Number.isInteger(value)) {
    return value.toString();
  }
  return parseFloat(value.toFixed(4)).toString();
}
