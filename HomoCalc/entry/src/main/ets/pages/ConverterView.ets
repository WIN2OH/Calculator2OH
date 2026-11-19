import { groupDecimalDigits } from '../model/NumberDisplay';
import { UNIT_CATEGORIES, UnitDefinition, unitLabel } from '../model/UnitConverterEngine';
import { resolveEngineDisplay } from './EngineText';
import { LanguageManager } from '../utils/LanguageManager';

@Component
export struct ConverterView {
  @Prop unitCategory: string = 'length';
  @Prop allowNegative: boolean = false;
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

  private currentLang(): string {
    return LanguageManager.getInstance().getCurrentLanguage();
  }

  private currentCategoryUnits(): UnitDefinition[] {
    const category = UNIT_CATEGORIES.find((c): boolean => c.key === this.unitCategory);
    return category ? category.units : [];
  }

  /** 按语言解析单位显示名（unitFrom/unitTo 状态存 key；未命中回退原值） */
  private unitDisplayName(unitKey: string): string {
    const unit = this.currentCategoryUnits().find((u): boolean => u.key === unitKey);
    return unit ? unitLabel(unit, this.currentLang()) : unitKey;
  }

  /** 引擎输出本地化：错误令牌先解析，数字走千分位分组 */
  private displayValue(value: string): ResourceStr {
    if (value === 'ERR_INVALID_INPUT') {
      return resolveEngineDisplay(value);
    }
    return groupDecimalDigits(value);
  }

  /** 选择源/目标单位的 a11y 文案：资源含 %1$s，需 getStringSync 先解析再拼动态值 */
  private selectUnitA11y(isFrom: boolean): string {
    const current = isFrom ? this.unitFrom : this.unitTo;
    try {
      const name = this.unitDisplayName(current);
      const res = isFrom
        ? $r('app.string.conv_a11y_select_source_unit')
        : $r('app.string.conv_a11y_select_target_unit');
      // 格式化参数必须走 getStringSync 的可变参数：$r 烤入的参数只有 ArkUI 渲染管线会消费
      return getContext(this).resourceManager.getStringSync(res, name);
    } catch (err) {
      // 资源管理器不可用时回退为已解析的单位名
      return this.unitDisplayName(current);
    }
  }

  /** CE/⌫/± 键的 a11y 文案：accessibilityText 重载不接受 ResourceStr 联合类型，
   *  统一经 getStringSync 解析为 string；资源不可用时回退为键面字符。 */
  private keyA11y(label: string): string {
    try {
      if (label === 'CE') return getContext(this).resourceManager.getStringSync($r('app.string.conv_a11y_clear_entry'));
      if (label === '⌫') return getContext(this).resourceManager.getStringSync($r('app.string.conv_a11y_backspace'));
      if (label === '±') return getContext(this).resourceManager.getStringSync($r('app.string.conv_a11y_toggle_sign'));
    } catch (err) {
      // 资源管理器不可用时回退
    }
    return label;
  }

  @Builder
  converterDisplay() {
    Column() {
      Column({ space: 4 }) {
        Text(this.displayValue(this.unitInput))
          .fontSize(40)
          .fontWeight(this.activeSide === 'from' ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%');
        Row({ space: 8 }) {
          Text(this.unitDisplayName(this.unitFrom) + ' ▾')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleFromPicker(); })
            .accessibilityText(this.selectUnitA11y(true))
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
        Text(this.displayValue(this.unitOutput))
          .fontSize(40)
          .fontWeight(this.activeSide === 'to' ? FontWeight.Bold : FontWeight.Regular)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.Start)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%');
        Row({ space: 8 }) {
          Text(this.unitDisplayName(this.unitTo) + ' ▾')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleToPicker(); })
            .accessibilityText(this.selectUnitA11y(false))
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
          Text(unitLabel(unit, this.currentLang()))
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
      .accessibilityText(this.keyA11y(label));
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
        if (this.allowNegative) {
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
