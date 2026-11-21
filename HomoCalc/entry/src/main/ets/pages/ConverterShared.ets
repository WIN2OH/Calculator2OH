import { groupDecimalDigits } from '../model/NumberDisplay';
import { resolveEngineDisplay } from './EngineText';
import { resStr } from '../utils/ResourceText';

/**
 * 转换器/货币共用部件：数字键盘组件与引擎输出本地化。
 * 两个模式原先各写一份（keypad ~70 行 + displayValue/keyA11y），规则相同但已出现
 * 暗色主题等单侧修复漂移，收敛到此处维护。注意 $r 的 name 必须是编译期字面量，
 * a11y 资源按前缀走字面量分支而非模板串。
 */

/** 引擎输出本地化：错误令牌先解析，数字走千分位分组 */
export function converterDisplayValue(value: string): ResourceStr {
  if (value === 'ERR_INVALID_INPUT') {
    return resolveEngineDisplay(value);
  }
  return groupDecimalDigits(value);
}

@Component
export struct ConverterKeypad {
  /** ± 键是否显示（货币恒 false；单位按类别 allowNegative） */
  @Prop allowNegative: boolean = false;
  /** a11y 资源组前缀：'conv'（conv_a11y_*）或 'currency'（currency_a11y_*） */
  @Prop a11yPrefix: string = 'conv';
  @Prop isDocked: boolean = false;
  onKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};

  /** CE/⌫/± 键的 a11y 文案：accessibilityText 重载不接受 ResourceStr 联合类型，
   *  统一解析为 string；资源不可用时回退为键面字符。 */
  private keyA11y(label: string): string {
    try {
      const mgr = getContext(this).resourceManager;
      const isCurrency = this.a11yPrefix === 'currency';
      if (label === 'CE') {
        return isCurrency
          ? resStr(mgr, $r('app.string.currency_a11y_clear_entry'))
          : resStr(mgr, $r('app.string.conv_a11y_clear_entry'));
      }
      if (label === '⌫') {
        return isCurrency
          ? resStr(mgr, $r('app.string.currency_a11y_backspace'))
          : resStr(mgr, $r('app.string.conv_a11y_backspace'));
      }
      if (label === '±') {
        return isCurrency
          ? resStr(mgr, $r('app.string.currency_a11y_toggle_sign'))
          : resStr(mgr, $r('app.string.conv_a11y_toggle_sign'));
      }
    } catch (err) {
      // 资源管理器不可用时回退
    }
    return label;
  }

  @Builder
  padKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(20)
      .labelStyle({
        maxLines: 1,
        minFontSize: 16,
        maxFontSize: kind === 'number' ? 36 : 24,
        overflow: TextOverflow.Clip
      })
      .fontColor($r('app.color.primary_text'))
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .borderWidth(1)
      .borderColor($r('app.color.button_outline'))
      .backgroundColor(kind === 'number' ? $r('app.color.key_background') : $r('app.color.function_background'))
      .borderRadius(5)
      .height('100%')
      .onClick(() => this.onKey(label, kind))
      .accessibilityText(this.keyA11y(label))
      // 键盘快捷键：点击不抢占焦点，避免 Enter 重复触发焦点键与快捷键
      .focusOnTouch(false);
  }

  build() {
    Column({ space: 4 }) {
      Row({ space: 4 }) {
        Blank().layoutWeight(1);
        this.padKey('CE', 'operator');
        this.padKey('⌫', 'operator');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.padKey('7', 'number');
        this.padKey('8', 'number');
        this.padKey('9', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.padKey('4', 'number');
        this.padKey('5', 'number');
        this.padKey('6', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.padKey('1', 'number');
        this.padKey('2', 'number');
        this.padKey('3', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        if (this.allowNegative) {
          this.padKey('±', 'number');
        } else {
          Blank().layoutWeight(1);
        }
        this.padKey('0', 'number');
        this.padKey('.', 'number');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%');
  }
}
