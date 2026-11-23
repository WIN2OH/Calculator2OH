import inputDevice from '@ohos.multimodalInput.inputDevice';

/**
 * 输入方式状态（会话级，应用重启后重新判断）：
 * - 有鼠标/触控板时，绘图页方程行沿用桌面端的 hover 操作按钮。
 * - 无指针设备，或用户已经用触摸操作过一次，则改为常驻操作按钮，
 *   避免 2in1 上必须悬停才能展开分析入口。
 */
let mouseKnown: boolean = false;
let mouseConnected: boolean = false;
let touchDetected: boolean = false;
let detection: Promise<void> | null = null;

async function detectPointerDevice(): Promise<boolean> {
  try {
    const deviceIds: number[] = await inputDevice.getDeviceList();
    for (let i = 0; i < deviceIds.length; i++) {
      const info = await inputDevice.getDeviceInfo(deviceIds[i]);
      if (info.sources.indexOf('mouse') >= 0 || info.sources.indexOf('touchpad') >= 0) {
        return true;
      }
    }
  } catch (error) {
    return false;
  }
  return false;
}

/** 只查询一次输入设备；之后复用结果，直到应用重启。 */
export function initializeInputMode(): Promise<void> {
  if (detection === null) {
    detection = detectPointerDevice().then((connected: boolean) => {
      mouseConnected = connected;
      mouseKnown = true;
    }).catch(() => {
      mouseConnected = false;
      mouseKnown = true;
    });
  }
  return detection;
}

/** 无鼠标时直接常驻；一旦检测到触摸，本次应用会话内都保持常驻。 */
export function shouldPersistRowActions(): boolean {
  return touchDetected || !mouseKnown || !mouseConnected;
}

export function markTouchInput(): void {
  touchDetected = true;
}
