import { CURRENCIES, CurrencyInfo, findCurrencyByCode, currencyDisplay as localizedCurrencyName } from '../model/CurrencyData';
import { ConverterKeypad, converterDisplayValue } from './ConverterShared';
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
  /** 预格式化的「1 FROM = X TO」汇率行（由 Index 按引擎状态生成） */
  @Prop exchangeRateText: string = '';
  @Prop showFromPicker: boolean = false;
  @Prop showToPicker: boolean = false;
  /** 当前活跃输入侧：'from'（顶部）或 'to'（底部），点击数值切换 */
  @Prop activeSide: string = 'from';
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
  onToggleActiveSide: (side: string) => void = (_side: string) => {};

  private currentLang(): string {
    // 货币名数据表覆盖全部七语，取具体语言而非 zh/en 双表 key
    return LanguageManager.getInstance().getSpecificLanguage();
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

  /** 当前侧是否为活跃输入侧（活跃侧数值加粗，与单位转换一致） */
  private isActiveSide(isFrom: boolean): boolean {
    return this.activeSide === (isFrom ? 'from' : 'to');
  }

  /** 点击数值切换换算方向：把该侧设为输入源，另一侧变成结果 */
  private activateSide(isFrom: boolean): void {
    this.onToggleActiveSide(isFrom ? 'from' : 'to');
  }

  @Builder
  currencyValue(isFrom: boolean) {
    Column({ space: 4 }) {
      Row({ space: 16 }) {
        Text(isFrom ? this.fromCurrencyInfo().symbol : this.toCurrencyInfo().symbol)
          .fontSize(24)
          .fontWeight(FontWeight.Lighter)
          .fontColor($r('app.color.primary_text'));
        Text(converterDisplayValue(isFrom ? this.currencyInput : this.currencyOutput))
          .fontSize(40)
          .fontWeight(this.isActiveSide(isFrom) ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .draggable(true)
          .copyOption(CopyOptions.LocalDevice)
          .hitTestBehavior(HitTestMode.Transparent)
          .layoutWeight(1)
          .onClick(() => { this.activateSide(isFrom); });
      }
      .alignItems(VerticalAlign.Bottom)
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
        backgroundBlurStyle: BlurStyle.BACKGROUND_THICK,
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
    .padding({ left: 8, right: 8 })
    .onClick(() => { this.activateSide(isFrom); });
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

      Text(this.exchangeRateText)
        .fontSize(14)
        .fontColor($r('app.color.secondary_text'))
        .width('100%');

      Text($r('app.string.currency_updated_at', this.currencyUpdatedAt))
        .fontSize(12)
        .fontColor(this.isRateOld ? '#FF3B30' : $r('app.color.muted_text'))
        .fontWeight(this.isRateOld ? FontWeight.Bold : FontWeight.Regular)
        .width('100%');

      // 更新汇率（蓝色链接） + 可能会收取数据费用，对齐原版布局
      Row({ space: 4 }) {
        Text($r('app.string.currency_refresh'))
          .fontSize(12)
          .fontColor(this.isRefreshing ? $r('app.color.muted_text') : $r('app.color.accent_color'))
          .onClick(() => { if (!this.isRefreshing) { this.onRefreshRates(); } })
          .accessibilityText($r('app.string.currency_refresh'));
        Text($r('app.string.currency_data_charges'))
          .fontSize(12)
          .fontColor($r('app.color.muted_text'));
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

  build() {
    if (this.isDocked) {
      Row({ space: 8 }) {
        this.currencyDisplay();
        ConverterKeypad({
          allowNegative: false,
          a11yPrefix: 'currency',
          isDocked: this.isDocked,
          onKey: (label: string, kind: string) => this.onCurrencyKey(label, kind)
        });
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, bottom: 8 });
    } else {
      Column({ space: 8 }) {
        this.currencyDisplay();
        ConverterKeypad({
          allowNegative: false,
          a11yPrefix: 'currency',
          isDocked: this.isDocked,
          onKey: (label: string, kind: string) => this.onCurrencyKey(label, kind)
        });
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 8 });
    }
  }
}
