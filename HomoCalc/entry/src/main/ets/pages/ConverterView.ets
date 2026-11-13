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
  @Prop isDocked: boolean = false;
  @Prop primaryText: string = '#1A1A1A';
  @Prop secondaryText: string = '#333333';
  @Prop mutedText: string = '#999999';
  @Prop functionBackground: string = '#E9E9E9';
  onUnitKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetUnitFrom: (key: string) => void = (_key: string) => {};
  onSetUnitTo: (key: string) => void = (_key: string) => {};
  onToggleFromPicker: () => void = () => {};
  onToggleToPicker: () => void = () => {};
  onCloseFromPicker: () => void = () => {};
  onCloseToPicker: () => void = () => {};

  private currentCategoryUnits(): UnitDefinition[] {
    const category = UNIT_CATEGORIES.find((c): boolean => c.key === this.unitCategory);
    return category ? category.units : [];
  }

  private converterSupportsNegative(): boolean {
    return this.unitCategory === '温度' || this.unitCategory === '功率' || this.unitCategory === '角度';
  }

  @Builder
  converterValue(isFrom: boolean) {
    Column({ space: 4 }) {
      Text(groupDecimalDigits(isFrom ? this.unitInput : this.unitOutput))
        .fontSize(40)
        .fontWeight(isFrom ? FontWeight.Bold : FontWeight.Regular)
        .fontColor(this.primaryText)
        .textAlign(TextAlign.Start)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%');
      Text((isFrom ? this.unitFrom : this.unitTo) + ' ▾')
        .fontSize(18)
        .fontColor(this.secondaryText)
        .onClick(() => {
          if (isFrom) {
            this.onToggleFromPicker();
          } else {
            this.onToggleToPicker();
          }
        })
        .accessibilityText('选择目标单位，当前' + (isFrom ? this.unitFrom : this.unitTo))
        .bindPopup(isFrom ? this.showUnitFromPicker : this.showUnitToPicker, {
          builder: () => { this.converterUnitPicker(isFrom); },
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
  converterUnitPicker(isFrom: boolean) {
    Scroll() {
      Column() {
        ForEach(this.currentCategoryUnits(), (unit: UnitDefinition) => {
          Text(unit.label)
            .fontSize(16)
            .fontColor(this.primaryText)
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
  converterDisplay() {
    Column() {
      this.converterValue(true);
      this.converterValue(false);
    }
    .layoutWeight(1)
    .height(this.isDocked ? '100%' : undefined)
    .width(this.isDocked ? undefined : '100%')
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  unitKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(20)
      .fontColor(this.primaryText)
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'number' ? '#FFFFFF' : this.functionBackground)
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
          this.unitKey('±', 'operator');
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