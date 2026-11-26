/**
 * 曲线断笔判定（纯函数，供 GraphRenderer 使用并在 Node 下直接单测）。
 *
 * 渲染器先给每个采样段分类，再决定是否断笔：
 * - 渐近线/大跳变：跳变超过半个视口高度，且中点相对线性插值的偏差超过整段跳变；
 * - 阶跃候选段：屏幕跳变足够高、中点偏差约为跳变的一半（纯阶跃恰为 50%）；
 * - 阶跃判定：候选段两侧必须是平台（相邻段跳变远小于本段），或相邻段本身也是阶跃候选
 *   （覆盖 sign(x) 这类在 0 处出现 -1 → 0 → 1 连续两个跳变的尖峰）。
 *
 * 连续陡峭曲线（幂函数、sqrt 等）的中点偏差比例低于阈值，或相邻段仍有明显斜率，
 * 因此保持连线，不会出现断裂。
 */

/** 触发阶跃断笔的最小屏幕跳变（像素）；更小的跳变即使画线也看不出竖直段 */
export const CURVE_STEP_MIN_JUMP_PX: number = 3;
/** 中点偏差相对跳变的阈值（纯阶跃为 0.5） */
export const CURVE_STEP_DEVIATION_RATIO: number = 0.42;
/** 相邻线段相对跳变的"平台"上限：超过说明跳变附近仍有明显斜率 */
export const CURVE_STEP_FLAT_RATIO: number = 0.25;

/** 该采样段是否呈阶跃特征（屏幕跳变足够高且中点明显偏离线性插值） */
export function isStepJumpCandidate(jumpScreenPx: number, midpointValid: boolean,
  midpointDeviationPx: number): boolean {
  if (!midpointValid || jumpScreenPx <= CURVE_STEP_MIN_JUMP_PX) {
    return false;
  }
  return midpointDeviationPx > Math.max(1.5, jumpScreenPx * CURVE_STEP_DEVIATION_RATIO);
}

/**
 * 是否需要在此段断笔（不画一条连接线）。
 * 相邻跳变传 NaN 表示该侧无有效邻居（视口边缘/断点），按平台处理。
 */
export function shouldBreakCurveSegment(jumpWorld: number, jumpScreenPx: number, yRange: number,
  midpointValid: boolean, midpointDeviationPx: number,
  leftNeighborJumpWorld: number, rightNeighborJumpWorld: number,
  leftNeighborCandidate: boolean, rightNeighborCandidate: boolean): boolean {
  if (!midpointValid) {
    return true;
  }
  if (jumpWorld > yRange * 0.5 && midpointDeviationPx > jumpScreenPx) {
    return true;
  }
  if (!isStepJumpCandidate(jumpScreenPx, midpointValid, midpointDeviationPx)) {
    return false;
  }
  const flatLimit: number = jumpWorld * CURVE_STEP_FLAT_RATIO;
  // 视口边缘/断点一侧没有相邻采样时按平台处理：跳变本身已经过中点采样验证，
  // 否则 floor/ceil 在绘制区间端点处的最后一跳会留下竖直连线。
  const leftFlat: boolean = !isFinite(leftNeighborJumpWorld) || leftNeighborJumpWorld < flatLimit;
  const rightFlat: boolean = !isFinite(rightNeighborJumpWorld) || rightNeighborJumpWorld < flatLimit;
  if (leftFlat && rightFlat) {
    return true;
  }
  // sign(x) 之类连续两个跳变：一侧是候选段、另一侧是平台时仍按间断处理
  return (leftFlat && rightNeighborCandidate) || (leftNeighborCandidate && rightFlat);
}
