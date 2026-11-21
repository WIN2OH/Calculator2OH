import { groupDecimalDigits } from '../model/NumberDisplay';
import { CURRENCIES, CurrencyInfo, findCurrencyByCode, currencyDisplay as localizedCurrencyName } from '../model/CurrencyData';
import { CurrencyConverterEngine } from '../model/CurrencyConverterEngine';
import { resolveEngineDisplay } from './EngineText';
import { resStr } from '../utils/ResourceText';
import { LanguageManager } from '../utils/LanguageManager';

@Component
export struct CurrencyConverterView {
  @Prop fromCurrencyCode: string = 'CNY';
  @Prop toCurrencyCode: string = 'USD';
  @Prop currencyInput: string = '0';
  @Prop currencyOutput: string = '0';
  @Prop currencyUpdatedAt: string = '';
  @Prop isCurrencyOffline: boolean = true;
  @Prop isRateOld: boolean = false;
  @Prop showFromPicker: boolean = false;
  @Prop showToPicker: boolean = false;
  @Prop isDocked: boolean = false;
  @Prop isRefreshing: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onRefreshRates: () => void = () => {};
  onCurrencyKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetFromCurrency: (code: string) => void = (_code: string) => {};
  onSetToCurrency: (code: string) => void = (_code: string) => {};
  onToggleFromPicker: () => void = () => {};
  onToggleToPicker: () => void = () => {};
  onCloseFromPicker: () => void = () => {};
  onCloseToPicker: () => void = () => {};

  private engine: CurrencyConverterEngine = new CurrencyConverterEngine();

  private currentLang(): string {
    return LanguageManager.getInstance().getCurrentLanguage();
  }

  private fromCurrencyInfo(): CurrencyInfo {
    return findCurrencyByCode(this.fromCurrencyCode) || CURRENCIES[1];
  }

  private toCurrencyInfo(): CurrencyInfo {
    return findCurrencyByCode(this.toCurrencyCode) || CURRENCIES[0];
  }

  /** 按语言解析币种显示名 */
  private currencyName(info: CurrencyInfo): string {
    return localizedCurrencyName(info, this.currentLang());
  }

  /** 引擎输出本地化：错误令牌先解析，数字走千分位分组 */
  private displayValue(value: string): ResourceStr {
    if (value === 'ERR_INVALID_INPUT') {
      return resolveEngineDisplay(value);
    }
    return groupDecimalDigits(value);
  }

  /** 选择源/目标货币的 a11y 文案：数字 id 路径按当前语言解析并格式化 */
  private selectCurrencyA11y(isFrom: boolean): string {
    const info = isFrom ? this.fromCurrencyInfo() : this.toCurrencyInfo();
    try {
      const name = this.currencyName(info);
      const res = isFrom
        ? $r('app.string.currency_a11y_select_source')
        : $r('app.string.currency_a11y_select_target');
      return resStr(getContext(this).resourceManager, res, name);
    } catch (err) {
      // 资源管理器不可用时回退为货币代码
      return info.code;
    }
  }

  /** CE/⌫/± 键的 a11y 文案：accessibilityText 重载不接受 ResourceStr 联合类型，
   *  统一解析为 string；资源不可用时回退为键面字符。 */
  private keyA11y(label: string): string {
    try {
      const mgr = getContext(this).resourceManager;
      if (label === 'CE') return resStr(mgr, $r('app.string.currency_a11y_clear_entry'));
      if (label === '⌫') return resStr(mgr, $r('app.string.currency_a11y_backspace'));
      if (label === '±') return resStr(mgr, $r('app.string.currency_a11y_toggle_sign'));
    } catch (err) {
      // 资源管理器不可用时回退
    }
    return label;
  }

  @Builder
  currencyValue(isFrom: boolean) {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text(isFrom ? this.fromCurrencyInfo().symbol : this.toCurrencyInfo().symbol)
          .fontSize(32)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.muted_text'));
        Text(this.displayValue(isFrom ? this.currencyInput : this.currencyOutput))
          .fontSize(40)
          .fontWeight(isFrom ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .draggable(true)
          .copyOption(CopyOptions.LocalDevice)
          .hitTestBehavior(HitTestMode.Transparent)
          .layoutWeight(1);
      }
      .width('100%');

      Row({ space: 8 }) {
        Text(isFrom ? this.currencyName(this.fromCurrencyInfo()) : this.currencyName(this.toCurrencyInfo()))
          .fontSize(18)
          .fontColor($r('app.color.secondary_text'));
        Text('󰃛')// exchange icon
          .fontSize(14)
          .fontColor($r('app.color.muted_text'));
      }
      .onClick(() => {
        if (isFrom) {
          this.onToggleFromPicker();
        } else {
          this.onToggleToPicker();
        }
      })
      .accessibilityText(this.selectCurrencyA11y(isFrom))
      .bindPopup(isFrom ? this.showFromPicker : this.showToPicker, {
        builder: () => { this.currencyPicker(isFrom); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.card_background'),
        backgroundBlurStyle:BlurStyle.BACKGROUND_THICK,
        onStateChange: (event) => {
          if (!event.isVisible) {
            if (isFrom) {
              this.onCloseFromPicker();
            } else {
              this.onCloseToPicker();
            }
          }
        }
      });
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 8, right: 8 });
  }

  @Builder
  currencyPicker(isFrom: boolean) {
    Scroll() {
      Column() {
        ForEach(CURRENCIES, (currency: CurrencyInfo) => {
          Text(`${this.currencyName(currency)} (${currency.code})`)
            .fontSize(16)
            .fontColor($r('app.color.primary_text'))
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .onClick(() => {
              if (isFrom) {
                this.onSetFromCurrency(currency.code);
              } else {
                this.onSetToCurrency(currency.code);
              }
            });
        }, (currency: CurrencyInfo) => currency.code)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start);
    }
    .width(250)
    .constraintSize({ maxHeight: 400 })
    .scrollable(ScrollDirection.Vertical)
    .scrollBar(BarState.Auto);
  }

  @Builder
  exchangeRateInfo() {
    Column({ space: 4 }) {
      Divider().color($r('app.color.divider_color')).strokeWidth(1).width('100%');

      Row({ space: 8 }) {
        Text(`1 ${this.fromCurrencyInfo().code} = ${this.engine.formatExchangeRate(this.engine.getExchangeRate())} ${this.toCurrencyInfo().code}`)
          .fontSize(14)
          .fontColor($r('app.color.secondary_text'));
        Blank();
        Text($r('app.string.currency_updated_at', this.currencyUpdatedAt))
          .fontSize(12)
          .fontColor(this.isRateOld ? '#FF3B30' : $r('app.color.muted_text'))
          .fontWeight(this.isRateOld ? FontWeight.Bold : FontWeight.Regular);
        // 在线更新汇率：按设置页的更新源拉取
        Row() {
          SymbolGlyph($r('sys.symbol.arrow_counterclockwise'))
            .fontSize(14)
            .fontColor([this.isRefreshing ? $r('app.color.muted_text') : $r('app.color.secondary_text')]);
        }
        .width(28)
        .height(28)
        .borderRadius(6)
        .justifyContent(FlexAlign.Center)
        .enabled(!this.isRefreshing)
        .onClick(() => { this.onRefreshRates(); })
        .accessibilityText($r('app.string.currency_refresh'));
      }
      .width('100%');

      if (this.isCurrencyOffline) {
        Text($r('app.string.currency_offline_hint'))
          .fontSize(12)
          .fontColor($r('app.color.muted_text'))
          .width('100%');
      }
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8, bottom: 8 });
  }

  @Builder
  currencyDisplay() {
    Column() {
      this.currencyValue(true);
      this.currencyValue(false);
      this.exchangeRateInfo();
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%')
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  currencyKey(label: string, kind: string) {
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
      .onClick(() => this.onCurrencyKey(label, kind))
      .accessibilityText(this.keyA11y(label))
      // 键盘快捷键：点击不抢占焦点，避免 Enter 重复触发焦点键与快捷键
      .focusOnTouch(false);
  }

  @Builder
  currencyKeypad() {
    Column({ space: 4 }) {
      Row({ space: 4 }) {
        Blank().layoutWeight(1);
        this.currencyKey('CE', 'operator');
        this.currencyKey('⌫', 'operator');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.currencyKey('7', 'number');
        this.currencyKey('8', 'number');
        this.currencyKey('9', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.currencyKey('4', 'number');
        this.currencyKey('5', 'number');
        this.currencyKey('6', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.currencyKey('1', 'number');
        this.currencyKey('2', 'number');
        this.currencyKey('3', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        Blank().layoutWeight(1);
        this.currencyKey('0', 'number');
        this.currencyKey('.', 'number');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%');
  }

  build() {
    if (this.isDocked) {
      Row({ space: 8 }) {
        this.currencyDisplay();
        this.currencyKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, bottom: 8 });
    } else {
      Column({ space: 8 }) {
        this.currencyDisplay();
        this.currencyKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 8 });
    }
  }
}
