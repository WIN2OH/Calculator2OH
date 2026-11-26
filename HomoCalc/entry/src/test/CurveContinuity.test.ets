import { describe, it, expect } from '@ohos/hypium';
import {
  isStepJumpCandidate,
  shouldBreakCurveSegment
} from '../main/ets/model/graph/CurveContinuity';

/**
 * 曲线断笔判据：阶跃函数不画竖直连线，连续陡峭曲线保持连线。
 * shouldBreakCurveSegment 参数顺序：
 * jumpWorld, jumpScreenPx, yRange, midpointValid, midpointDeviationPx,
 * leftNeighborJumpWorld, rightNeighborJumpWorld, leftNeighborCandidate, rightNeighborCandidate。
 */
export default function curveContinuityTest() {
  describe('CurveContinuity', () => {
    it('classifies a pure step jump as a candidate', 0, () => {
      // 跳变 1 单位 ≈ 84px，中点偏差恰为一半
      expect(isStepJumpCandidate(84, true, 42)).assertTrue();
    });

    it('rejects smooth high-curvature segments as candidates', 0, () => {
      // x^3 / sqrt 之类：中点偏差约为跳变的 37.5%，低于 42% 阈值
      expect(isStepJumpCandidate(100, true, 37.5)).assertFalse();
    });

    it('rejects sub-pixel jumps as candidates', 0, () => {
      expect(isStepJumpCandidate(2, true, 1.9)).assertFalse();
    });

    it('breaks a pure step jump (floor / ceil)', 0, () => {
      // 两侧都是水平平台
      expect(shouldBreakCurveSegment(1, 84, 20, true, 42, 0, 0, false, false)).assertTrue();
    });

    it('breaks a step whose neighbouring plateau is not exactly flat', 0, () => {
      // floor(x) + 0.5x 这类带缓坡的阶跃：相邻段跳变仍远小于阶跃本身
      expect(shouldBreakCurveSegment(1.01, 85, 20, true, 42.5, 0.01, 0.01, false, false)).assertTrue();
    });

    it('keeps a steep but continuous linear segment', 0, () => {
      // 中点正好落在线性插值上（偏差 0），即使斜率很大也不是间断
      expect(shouldBreakCurveSegment(50, 800, 20, true, 0, 50, 50, false, false)).assertFalse();
    });

    it('keeps a smooth high-curvature segment', 0, () => {
      expect(shouldBreakCurveSegment(1, 100, 20, true, 37.5, 0.9, 1.1, false, false)).assertFalse();
    });

    it('breaks a sign(x) spike with a candidate neighbour on one side', 0, () => {
      // -1 → 0 → 1：左段右侧邻段也是跳变候选，左侧是平台
      expect(shouldBreakCurveSegment(1, 50, 20, true, 25, 0, 1, false, true)).assertTrue();
      // 右段镜像
      expect(shouldBreakCurveSegment(1, 50, 20, true, 25, 1, 0, true, false)).assertTrue();
    });

    it('keeps a densely oscillating staircase (candidates on both sides)', 0, () => {
      expect(shouldBreakCurveSegment(1, 50, 20, true, 25, 1, 1, true, true)).assertFalse();
    });

    it('breaks a step jump at the plot edge', 0, () => {
      // 绘制区间端点处最后一跳：缺失的一侧按平台处理，避免边缘留下竖线
      expect(shouldBreakCurveSegment(1, 84, 20, true, 42, NaN, 0, false, false)).assertTrue();
      expect(shouldBreakCurveSegment(1, 84, 20, true, 42, 0, NaN, false, false)).assertTrue();
    });

    it('breaks at an asymptote when the midpoint is undefined', 0, () => {
      expect(shouldBreakCurveSegment(100, 2000, 20, false, 0, 100, 100, false, false)).assertTrue();
    });

    it('breaks at an asymptote when the midpoint deviates more than the jump', 0, () => {
      expect(shouldBreakCurveSegment(100, 2000, 20, true, 2500, 100, 100, false, false)).assertTrue();
    });
  });
}
