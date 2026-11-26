import { UNIT_CATEGORIES, UnitDefinition, UnitSuggestion } from '../model/UnitConverterEngine';
import { UNIT_NAME_RES } from './UnitResources';
import { ConverterKeypad, converterDisplayValue } from './ConverterShared';
import { resStr } from '../utils/ResourceText';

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
  /** 「约等于」补充结果（除源/目标外按数量级贴近度排序，趣味单位在末尾） */
  @Prop unitSuggested: UnitSuggestion[] = [];
  onUnitKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetUnitFrom: (key: string) => void = (_key: string) => {};
  onSetUnitTo: (key: string) => void = (_key: string) => {};
  onToggleFromPicker: () => void = () => {};
  onToggleToPicker: () => void = () => {};
  onCloseFromPicker: () => void = () => {};
  onCloseToPicker: () => void = () => {};
  onToggleActiveSide: (side: string) => void = (_side: string) => {};

  private currentCategoryUnits(): UnitDefinition[] {
    const category = UNIT_CATEGORIES.find((c): boolean => c.key === this.unitCategory);
    if (!category) return [];
    // 趣味单位仅用于补充结果行，不出现在单位选择器
    return category.units.filter((u: UnitDefinition) => u.whim !== true);
  }

  /** 按当前语言解析单位显示名（unitFrom/unitTo 状态存 key；未命中回退原值） */
  private unitDisplayName(unitKey: string): string {
    const res = UNIT_NAME_RES.get(unitKey);
    return res ? resStr(getContext(this).resourceManager, res) : unitKey;
  }

  /** 选择源/目标单位的 a11y 文案：数字 id 路径按当前语言解析并格式化 */
  private selectUnitA11y(isFrom: boolean): string {
    const current = isFrom ? this.unitFrom : this.unitTo;
    try {
      const name = this.unitDisplayName(current);
      const res = isFrom
        ? $r('app.string.conv_a11y_select_source_unit')
        : $r('app.string.conv_a11y_select_target_unit');
      return resStr(getContext(this).resourceManager, res, name);
    } catch (err) {
      // 资源管理器不可用时回退为已解析的单位名
      return this.unitDisplayName(current);
    }
  }

  @Builder
  converterDisplay() {
    Column() {
      Column({ space: 4 }) {
        Flex(){
          Text(converterDisplayValue(this.unitInput))
            .fontSize(40)
            .fontWeight(this.activeSide === 'from' ? FontWeight.Bold : FontWeight.Regular)
            .fontColor($r('app.color.primary_text'))
            .textAlign(TextAlign.Start)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .draggable(true)
            .copyOption(CopyOptions.LocalDevice)
            .hitTestBehavior(HitTestMode.Transparent)
          Blank()
        }
          .onFocus(() => { this.onToggleActiveSide('from'); });
        Row({ space: 8 }) {
          Text(this.unitDisplayName(this.unitFrom) + ' 󰃛')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleFromPicker(); })
            .accessibilityText(this.selectUnitA11y(true))
            .bindPopup(this.showUnitFromPicker, {
              builder: () => { this.converterUnitPicker(true); },
              placement: Placement.Bottom,
              autoCancel: true,
              popupColor: $r('app.color.card_background'),
              backgroundBlurStyle: BlurStyle.BACKGROUND_THICK,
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
        Flex(){
          Text(converterDisplayValue(this.unitOutput))
            .fontSize(40)
            .fontWeight(this.activeSide === 'to' ? FontWeight.Bold : FontWeight.Regular)
            .fontColor($r('app.color.primary_text'))
            .textAlign(TextAlign.Start)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .draggable(true)
            .copyOption(CopyOptions.LocalDevice)
            .hitTestBehavior(HitTestMode.Transparent)
          Blank()
        }
          .onFocus(() => { this.onToggleActiveSide('to'); });
        Row({ space: 8 }) {
          Text(this.unitDisplayName(this.unitTo) + ' 󰃛')
            .fontSize(18)
            .fontColor($r('app.color.secondary_text'))
            .onClick(() => { this.onToggleToPicker(); })
            .accessibilityText(this.selectUnitA11y(false))
            .bindPopup(this.showUnitToPicker, {
              builder: () => { this.converterUnitPicker(false); },
              placement: Placement.Bottom,
              autoCancel: true,
              popupColor: $r('app.color.card_background'),
              backgroundBlurStyle: BlurStyle.BACKGROUND_THICK,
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

      // ---------- 约等于（补充结果行，宽度不足时靠右的项被裁剪，与原版一致） ----------
      if (this.unitSuggested.length > 0) {
        Text($r('app.string.conv_approx_equal'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .padding({ left: 8, top: 2 });
        Row({ space: 20 }) {
          ForEach(this.unitSuggested, (item: UnitSuggestion) => {
            Row({ space: 4 }) {
              Text(converterDisplayValue(item.value))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.primary_text'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Clip });
              Text(this.unitDisplayName(item.key))
                .fontSize(13)
                .fontColor($r('app.color.secondary_text'))
                .maxLines(1);
            }
            .alignItems(VerticalAlign.Bottom)
          }, (item: UnitSuggestion) => item.key + '|' + item.value)
        }
        .width('100%')
        .height(24)
        .padding({ left: 8, right: 8 })
        .clip(true)
        .alignItems(VerticalAlign.Bottom);
      }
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
          Text(UNIT_NAME_RES.get(unit.key))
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

  build() {
    if (this.isDocked) {
      Row({ space: 8 }) {
        this.converterDisplay();
        ConverterKeypad({
          allowNegative: this.allowNegative,
          isDocked: this.isDocked,
          onKey: (label: string, kind: string) => this.onUnitKey(label, kind)
        });
      }
      .width('100%')
      .layoutWeight(1)
      .alignItems(VerticalAlign.Top)
      .padding({ left: 12, right: 12, bottom: 8 });
    } else {
      Column({ space: 8 }) {
        this.converterDisplay();
        ConverterKeypad({
          allowNegative: this.allowNegative,
          isDocked: this.isDocked,
          onKey: (label: string, kind: string) => this.onUnitKey(label, kind)
        });
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 8 });
    }
  }
}
