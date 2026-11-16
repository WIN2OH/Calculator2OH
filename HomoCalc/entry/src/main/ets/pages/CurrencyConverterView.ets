import { groupDecimalDigits } from '../model/NumberDisplay';
import { CURRENCIES, CurrencyInfo, findCurrencyByCode } from '../model/CurrencyData';
import { CurrencyConverterEngine } from '../model/CurrencyConverterEngine';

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
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onCurrencyKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetFromCurrency: (code: string) => void = (_code: string) => {};
  onSetToCurrency: (code: string) => void = (_code: string) => {};
  onToggleFromPicker: () => void = () => {};
  onToggleToPicker: () => void = () => {};
  onCloseFromPicker: () => void = () => {};
  onCloseToPicker: () => void = () => {};

  private engine: CurrencyConverterEngine = new CurrencyConverterEngine();

  private fromCurrencyInfo(): CurrencyInfo {
    return findCurrencyByCode(this.fromCurrencyCode) || CURRENCIES[1];
  }

  private toCurrencyInfo(): CurrencyInfo {
    return findCurrencyByCode(this.toCurrencyCode) || CURRENCIES[0];
  }

  @Builder
  currencyValue(isFrom: boolean) {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Text(isFrom ? this.fromCurrencyInfo().symbol : this.toCurrencyInfo().symbol)
          .fontSize(32)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.muted_text'));
        Text(groupDecimalDigits(isFrom ? this.currencyInput : this.currencyOutput))
          .fontSize(40)
          .fontWeight(isFrom ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1);
      }
      .width('100%');

      Row({ space: 8 }) {
        Text(isFrom ? this.fromCurrencyInfo().nameZh : this.toCurrencyInfo().nameZh)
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
      .accessibilityText('选择' + (isFrom ? '源' : '目标') + '货币，当前' + (isFrom ? this.fromCurrencyInfo().nameZh : this.toCurrencyInfo().nameZh))
      .bindPopup(isFrom ? this.showFromPicker : this.showToPicker, {
        builder: () => { this.currencyPicker(isFrom); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#FFFFFF',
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
          Text(`${currency.nameZh} (${currency.code})`)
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
      .accessibilityText(label === 'CE' ? '清除当前输入' : (label === '⌫' ? '退格' : (label === '±' ? '正负号切换' : label)));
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
