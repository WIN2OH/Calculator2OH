import { common } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';

/**
 * 置顶简洁模式的窗口控制：进入时把窗口缩为屏幕最长边 1/5 的正方形并移至右上角、
 * 窗口置顶且标题栏系统按钮只保留关闭；退出时恢复原尺寸、位置和层级。
 *
 * 纯逻辑类，不持有任何 UI 状态（ArkTS @State 必须留在组件内）；
 * 类内仅自持 savedWindowRect，用于退出时恢复进入前的窗口矩形。
 */
export class WindowTopMostController {
  private savedWindowRect: number[] | null = null;

  /**
   * 按 keepOnTop 应用或还原窗口形态。窗口操作不可用（如全屏设备）时静默忽略，
   * 仅保留应用内简洁布局。
   */
  apply(ctx: common.UIAbilityContext, keepOnTop: boolean): void {
    window.getLastWindow(ctx).then(async (win: window.Window) => {
      if (keepOnTop) {
        const props = win.getWindowProperties();
        this.savedWindowRect = [props.windowRect.left, props.windowRect.top, props.windowRect.width, props.windowRect.height];
        const disp = display.getDefaultDisplaySync();
        const size = Math.floor(Math.max(disp.width, disp.height) / 5);
        await win.resize(size, size);
        // resize 可能被系统最小窗口限制钳制，按实际尺寸计算右上角位置，避免溢出屏幕
        const rect = win.getWindowProperties().windowRect;
        const margin = Math.floor(rect.width * 0.06);
        await win.moveWindowTo(disp.width - rect.width - margin, margin);
        await win.setWindowTopmost(true).catch((_err: Error) => {
          // 无 WINDOW_TOPMOST 权限或不支持置顶的设备上忽略，保持窗口操作其余效果
        });
        // 简洁模式标题栏系统按钮只保留关闭（对齐 Windows 简洁窗口）
        win.setWindowTitleButtonVisible(false, false, true);
      } else if (this.savedWindowRect !== null) {
        const rect = this.savedWindowRect;
        this.savedWindowRect = null;
        await win.setWindowTopmost(false).catch((_err: Error) => {});
        win.setWindowTitleButtonVisible(true, true, true);
        await win.resize(rect[2], rect[3]);
        await win.moveWindowTo(rect[0], rect[1]);
      }
    }).catch((_err: Error) => {
      // 窗口操作不可用（如全屏设备）时仅保留应用内简洁布局
    });
  }
}
