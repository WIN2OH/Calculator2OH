import { describe, it, expect } from '@ohos/hypium';
import { Viewport } from '../main/ets/model/graph/Viewport';
import {
  calculateStep,
  formatTick,
  screenToWorldX,
  screenToWorldY,
  worldToScreenX,
  worldToScreenY,
} from '../main/ets/model/graph/ViewportTransform';

/**
 * 视口坐标变换与网格步长测试（阶段 2）。
 * 纯函数，锁定「渲染器/追踪/缩放共用同一套坐标约定」。
 */
export default function graphViewportTest() {
  describe('GraphViewport', () => {
    it('maps world coordinates to canvas and back', 0, () => {
      const vp = new Viewport(-10, 10, -5, 5);
      const w = 800;
      const h = 600;

      expect(worldToScreenX(vp, 0, w)).assertEqual(400);
      expect(worldToScreenY(vp, 0, h)).assertEqual(300);
      expect(worldToScreenX(vp, -10, w)).assertEqual(0);
      expect(worldToScreenY(vp, 5, h)).assertEqual(0);
      expect(worldToScreenX(vp, 10, w)).assertEqual(800);

      expect(screenToWorldX(vp, 400, w)).assertEqual(0);
      expect(screenToWorldY(vp, 300, h)).assertEqual(0);
      expect(screenToWorldX(vp, 0, w)).assertEqual(-10);
      expect(screenToWorldY(vp, 0, h)).assertEqual(5);

      // 往返一致
      const worldX = 3.25;
      const worldY = -1.75;
      expect(screenToWorldX(vp, worldToScreenX(vp, worldX, w), w)).assertEqual(worldX);
      expect(screenToWorldY(vp, worldToScreenY(vp, worldY, h), h)).assertEqual(worldY);
    });

    it('chooses 1-2-5 grid steps', 0, () => {
      expect(calculateStep(10)).assertEqual(1);
      expect(calculateStep(20)).assertEqual(2);
      expect(calculateStep(50)).assertEqual(5);
      expect(calculateStep(100)).assertEqual(10);
      expect(calculateStep(2)).assertEqual(0.2);
      expect(calculateStep(0.5)).assertEqual(0.05);
    });

    it('formats tick labels without trailing zeros', 0, () => {
      expect(formatTick(0)).assertEqual('');
      expect(formatTick(3)).assertEqual('3');
      expect(formatTick(-2)).assertEqual('-2');
      expect(formatTick(0.25)).assertEqual('0.25');
      expect(formatTick(1 / 3)).assertEqual('0.3333');
    });
  });
}
