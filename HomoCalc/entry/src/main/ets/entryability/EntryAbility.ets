import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { deviceInfo, SuppressWarnings, SuppressWarningsType } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  @SuppressWarnings({ rules: [SuppressWarningsType.SYSCAP] })
  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    windowStage.getMainWindow(async (err: BusinessError, data) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to get main window. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      try {
        let windowClass = windowStage.getMainWindowSync();
        if (deviceInfo.deviceType == '2in1') {
          windowClass.resizeAsync(900,1395).catch((error: number) => {
            hilog.error(error, 'testTag', 'Failed to resizeAsync. Cause: %{public}s'); // 窗口尺寸失败
          })
          windowClass.setWindowLimits({
            maxWidth: Infinity,
            minWidth: 400,
            maxHeight: Infinity,
            minHeight: 680
          }).catch((err: number) => {
            hilog.error(err, 'testTag', 'Failed to setWindowLimits. Cause: %{public}s'); // 窗口尺寸失败
          })
          try {
            windowClass.setWindowDecorVisible(false); //设置系统标题栏在窗口中隐藏。
            windowClass.setWindowTitleButtonVisible(true, true, true); //设置窗口标题栏按钮可见性
          } catch (error) {
            hilog.info(error, 'testTag', 'Failed to setWindowDecorVisible. Cause: %{public}s'); //  设置系统标题栏在窗口中隐藏失败
          }
        }
      } catch (error) {
        // Handle the error.
      }
      try { // 设置窗口背景色
        data.setWindowBackgroundColor('#00808080')
        data.setWindowContainerColor('#00000000', '#808080')
      } catch (error) {
        hilog.error(error, 'testTag', 'Failed to set window background color. Cause: %{public}s', JSON.stringify(err));
      }
    })
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}