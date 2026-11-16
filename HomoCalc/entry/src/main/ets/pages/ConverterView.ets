import { groupDecimalDigits } from '../model/NumberDisplay';
import { UNIT_CATEGORIES, UnitDefinition } from '../model/UnitConverterEngine';

@Component
export struct ConverterView {
  @Prop unitCategory: string = 'length';
  @Prop unitFrom: string = 'm';
  @Prop unitTo: string = 'ft';
  @Prop unitInput: string = '0';
  @Prop unitOutput: string = '0';
  @Prop showUnitFromPicker: boolean = false;
  @Prop showUnitToPicker: boolean = false;
  @Prop activeSide: string = 'from';
  @Prop isDocked: boolean = false;
  onUnitKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetUnitFrom: (key: string) => void = (_key: string) => {};
  onSetUnitTo: (key: string) => void = (_key: string) => {};
  onToggleFromPicker: () => void = () => {};
  onToggleToPicker: () => void = () => {};
  onCloseFromPicker: () => void = () => {};
  onCloseToPicker: () => void = () => {};
  onToggleActiveSide: (side: string) => void = (_side: string) => {};

  private currentCategoryUnits(): UnitDefinition[] {
    const category = UNIT_CATEGORIES.find((c): boolean => c.label === this.unitCategory);
    return category ? category.units : [];
  }

  private converterSupportsNegative(): boolean {
    return this.unitCategory === '温度' || this.unitCategory === '功率' || this.unitCategory === '角度';
  }

  @Builder
  converterDisplay() {
    Column() {
      Column({ space: 4 }) {
        Text(groupDecimalDigits(this.unitInput))
          .fontSize(40)
          .fontWeight(this.activeSide === 'from' ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%');
        Row({ space: 8 }) {
          Text(this.unitFrom + ' ▾')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleFromPicker(); })
            .accessibilityText('选择源单位，当前' + this.unitFrom)
            .bindPopup(this.showUnitFromPicker, {
              builder: () => { this.converterUnitPicker(true); },
              placement: Placement.Bottom,
              autoCancel: true,
              popupColor: '#FFFFFF',
              onStateChange: (event) => {
                if (!event.isVisible) { this.onCloseFromPicker(); }
              }
            });
        }
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)
      .padding({ left: 8, right: 8 })
      .onClick(() => { this.onToggleActiveSide('from'); });

      Column({ space: 4 }) {
        Text(groupDecimalDigits(this.unitOutput))
          .fontSize(40)
          .fontWeight(this.activeSide === 'to' ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%');
        Row({ space: 8 }) {
          Text(this.unitTo + ' ▾')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleToPicker(); })
            .accessibilityText('选择目标单位，当前' + this.unitTo)
            .bindPopup(this.showUnitToPicker, {
              builder: () => { this.converterUnitPicker(false); },
              placement: Placement.Bottom,
              autoCancel: true,
              popupColor: '#FFFFFF',
              onStateChange: (event) => {
                if (!event.isVisible) { this.onCloseToPicker(); }
              }
            });
        }
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)
      .padding({ left: 8, right: 8 })
      .onClick(() => { this.onToggleActiveSide('to'); });
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%')
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  converterUnitPicker(isFrom: boolean) {
    Scroll() {
      Column() {
        ForEach(this.currentCategoryUnits(), (unit: UnitDefinition) => {
          Text(unit.label)
            .fontSize(16)
            .fontColor($r('app.color.primary_text'))
            .width('100%')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .onClick(() => {
              if (isFrom) {
                this.onSetUnitFrom(unit.key);
              } else {
                this.onSetUnitTo(unit.key);
              }
            });
        }, (unit: UnitDefinition) => unit.key)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start);
    }
    .width(200)
    .constraintSize({ maxHeight: 320 })
    .scrollable(ScrollDirection.Vertical)
    .scrollBar(BarState.Auto);
  }

  @Builder
  unitKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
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
      .onClick(() => this.onUnitKey(label, kind))
      .accessibilityText(label === 'CE' ? '清除当前输入' : (label === '⌫' ? '退格' : (label === '±' ? '正负号切换' : label)));
  }

  @Builder
  converterKeypad() {
    Column({ space: 4 }) {
      Row({ space: 4 }) {
        Blank().layoutWeight(1);
        this.unitKey('CE', 'operator');
        this.unitKey('⌫', 'operator');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.unitKey('7', 'number');
        this.unitKey('8', 'number');
        this.unitKey('9', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.unitKey('4', 'number');
        this.unitKey('5', 'number');
        this.unitKey('6', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        this.unitKey('1', 'number');
        this.unitKey('2', 'number');
        this.unitKey('3', 'number');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 4 }) {
        if (this.converterSupportsNegative()) {
          this.unitKey('±', 'number');
        } else {
          Blank().layoutWeight(1);
        }
        this.unitKey('0', 'number');
        this.unitKey('.', 'number');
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
        this.converterDisplay();
        this.converterKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, bottom: 8 });
    } else {
      Column({ space: 8 }) {
        this.converterDisplay();
        this.converterKeypad();
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 8 });
    }
  }
}