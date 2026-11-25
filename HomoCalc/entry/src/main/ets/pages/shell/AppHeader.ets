import { deviceInfo } from '@kit.BasicServicesKit';
import { TIPS_NO_ARROW } from '../../utils/Tips';
import { MODE_GRAPHING, MODE_STANDARD } from './ModeCatalog';

/**
 * 应用标题栏（品牌行 + 操作行）。
 *
 * 只消费 Index 计算好的标题与状态，所有动作通过回调上行：
 * 返回设置、开关侧边栏、置顶切换、绘图视图切换、打开历史面板。
 * 设备形态分支（2in1 标题栏/手机左上角返回）集中在这里。
 */
@Component
export struct AppHeader {
  @Prop title: ResourceStr = '';
  @Prop showSettings: boolean = false;
  @Prop showSideBar: boolean = false;
  @Prop keepOnTop: boolean = false;
  @Prop currentMode: string = '';
  @Prop graphViewMode: string = 'graph';
  @Prop isDocked: boolean = false;
  @Prop supportsHistory: boolean = false;
  @Prop hasHistory: boolean = false;
  @State isBackOnHover: boolean = false;
  onBack: () => void = () => {};
  onToggleSideBar: () => void = () => {};
  onToggleKeepOnTop: () => void = () => {};
  onSetGraphViewMode: (mode: string) => void = (_mode: string) => {};
  onToggleHistory: () => void = () => {};

  build() {
    Column() {
      Row({ space: 8 }) {
        if (this.showSettings) {
          // 设置页是独立页面：2in1 下返回按钮置于标题栏图标左侧、贴窗口左上角
          Row() {
            SymbolGlyph($r('sys.symbol.arrow_left'))
              .fontSize(18)
              .fontColor([$r('app.color.secondary_text')]);
          }
          .backgroundColor(this.isBackOnHover ? $r('app.color.function_background') : Color.Transparent)
          .justifyContent(FlexAlign.Center)
          .width(48)
          .height(36)
          .borderRadius(6)
          .onClick(() => {
            this.isBackOnHover = false;
            this.onBack();
          })
          .onHover((event) => {
            this.isBackOnHover = event;
          })
          .accessibilityText($r('app.string.a11y_back'));
        }
        Row({ space: 8 }) {
          Image($r('app.media.foreground'))
            .height(24)
            .width(24);
          Text($r('app.string.EntryAbility_label'))
            .layoutWeight(1)
            .textAlign(TextAlign.Start)
        }
        .align(Alignment.Center)
        .justifyContent(FlexAlign.Center)
        .padding({ left: this.showSettings ? 0 : 20, top: 6 })
      }
      .alignItems(VerticalAlign.Top)
      .align(Alignment.Center)
      .justifyContent(FlexAlign.Center)
      .visibility(deviceInfo.deviceType == '2in1' && !this.keepOnTop ? Visibility.Visible : Visibility.None);
      Row() {
        if (this.showSettings && !this.keepOnTop && deviceInfo.deviceType != '2in1') {
          // 设置页（手机/平板）：左上角模式切换改为返回按钮，返回进入前的模式
          Row() {
            SymbolGlyph($r('sys.symbol.chevron_left'))
              .fontSize(22)
              .fontColor([$r('app.color.secondary_text')]);
          }
          .justifyContent(FlexAlign.Center)
          .width(36)
          .height(30)
          .borderRadius(6)
          .onClick(() => { this.onBack(); })
          .accessibilityText($r('app.string.a11y_back'));
        } else if (!this.showSettings && !this.keepOnTop) {
          Text('󰄿')
            .fontSize(24)
            .fontColor($r('app.color.secondary_text'))
            .width(36)
            .textAlign(TextAlign.Center)
            .onClick(() => { this.onToggleSideBar(); })
            .accessibilityText(this.showSideBar ? $r('app.string.a11y_close_sidebar') : $r('app.string.a11y_open_sidebar'));
        }
        Text(this.title)
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary_text'))
          .margin({ left: 8 })
          .visibility(this.keepOnTop ? Visibility.None : Visibility.Visible);
        // 2in1 标准模式：置顶简洁模式切换（对齐 Windows 计算器「置顶」按钮）
        if (deviceInfo.deviceType === '2in1' && this.currentMode === MODE_STANDARD && !this.showSettings) {
          Row() {
            SymbolGlyph(this.keepOnTop ? $r('sys.symbol.enlarge_window') : $r('sys.symbol.arrow_right_up_and_square'))
              .fontSize(18)
              .fontColor([$r('app.color.secondary_text')]);
          }
          .justifyContent(FlexAlign.Center)
          .width(36)
          .height(30)
          .borderRadius(6)
          .backgroundColor(Color.Transparent)
          .onClick(() => this.onToggleKeepOnTop())
          .bindTips(this.keepOnTop ? $r('app.string.tooltip_exit_keep_on_top') : $r('app.string.tooltip_keep_on_top'), TIPS_NO_ARROW)
          .accessibilityText(this.keepOnTop ? $r('app.string.index_exit_keep_on_top') : $r('app.string.index_keep_on_top'));
        }
        Blank();
        // 绘图模式：窄屏下显示视图切换按钮（进入设置等非绘图页面时隐藏）
        if (this.currentMode === MODE_GRAPHING && !this.isDocked && !this.showSettings) {
          Row({ space: 0 }) {
            Row() {
              SymbolGlyph($r('sys.symbol.twist_transformation'))
                .fontSize(18)
                .fontColor([this.graphViewMode === 'graph' ? Color.White : $r('app.color.secondary_text')]);
            }
            .width(36)
            .height(30)
            .borderRadius(6)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.graphViewMode === 'graph' ? $r('app.color.accent_color') : $r('app.color.function_background'))
            .onClick(() => { this.onSetGraphViewMode('graph'); })
            .bindTips($r('app.string.tooltip_switch_to_graph'), TIPS_NO_ARROW)
            .accessibilityText($r('app.string.index_graph_view'));

            Text('fx')
              .fontSize(16)
              .fontStyle(FontStyle.Italic)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.graphViewMode === 'expression' ? Color.White : $r('app.color.secondary_text'))
              .width(36)
              .height(30)
              .textAlign(TextAlign.Center)
              .borderRadius(6)
              .backgroundColor(this.graphViewMode === 'expression' ? $r('app.color.accent_color') : $r('app.color.function_background'))
              .onClick(() => { this.onSetGraphViewMode('expression'); })
              .bindTips($r('app.string.tooltip_switch_to_equation'), TIPS_NO_ARROW)
              .accessibilityText($r('app.string.index_expression_view'));
          }
          .borderRadius(6)
          .borderWidth(1)
          .borderColor($r('app.color.accent_color'))
        }
        if (this.supportsHistory && !this.isDocked && !this.keepOnTop) {
          Text('󰏕')
            .fontSize(23)
            .fontColor(this.hasHistory ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .width(40)
            .textAlign(TextAlign.Center)
            .onClick(() => this.onToggleHistory())
            .bindTips($r('app.string.tooltip_history'), TIPS_NO_ARROW);
        }
      }
      .height(54)
      .width('100%')
      .padding({ left: 12, right: 8, top: 10 });
    }
    .width('100%');
  }
}
