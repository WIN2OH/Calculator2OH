import { UNIT_CATEGORIES, UnitCategory } from '../../model/UnitConverterEngine';
import { UNIT_CATEGORY_RES } from '../UnitResources';
import {
  CURRENCY_DESCRIPTOR,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_DESCRIPTORS,
  MODE_SETTINGS,
  ModeDescriptor,
  SETTINGS_DESCRIPTOR
} from './ModeCatalog';

/**
 * 侧边栏导航（SideBarContainer 的第一子组件）。
 *
 * 只负责「目录 → 条目」渲染与选中态；模式切换/分类选择通过回调交回 Index，
 * 因为切换模式要同步各控制器快照并持久化页面。
 * 新增模式只需 ModeCatalog 增加描述符，这里无需改动。
 */
@Component
export struct AppSideBar {
  @Prop currentMode: string = '';
  @Prop showSettings: boolean = false;
  @Prop unitCategory: string = '';
  onCloseSidebar: () => void = () => {};
  onSelectMode: (key: string) => void = (_key: string) => {};
  onSelectUnitCategory: (key: string) => void = (_key: string) => {};

  private modeIsActive(key: string): boolean {
    if (key === MODE_SETTINGS) return this.showSettings;
    return !this.showSettings && this.currentMode === key;
  }

  build() {
    Column() {
      Row() {
        SymbolGlyph($r('sys.symbol.line_3_horizontal'))
          .fontSize(22)
          .fontColor([$r('app.color.secondary_text')])
          .padding({ left: 16, top: 16, bottom: 8 })
          .onClick(() => { this.onCloseSidebar(); })
          .accessibilityText($r('app.string.a11y_close_sidebar'));
        Blank();
      }
      .width('100%');
      Scroll() {
        Column() {
          Text($r('app.string.sidebar_calculator'))
            .fontSize(12)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 16, bottom: 8 });
          ForEach(MODE_DESCRIPTORS, (mode: ModeDescriptor) => {
            this.sideBarButton(mode);
          }, (mode: ModeDescriptor) => mode.key)
          Text($r('app.string.sidebar_converter'))
            .fontSize(12)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 14, bottom: 4 });
          this.currencyEntryItem();
          ForEach(UNIT_CATEGORIES, (cat: UnitCategory) => {
            this.unitCategoryItem(cat);
          }, (cat: UnitCategory) => cat.key)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start);
      }
      .edgeEffect(EdgeEffect.Spring)
      .layoutWeight(1)
      .width('100%')
      .align(Alignment.TopStart)
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Auto);
      this.sideBarButton(SETTINGS_DESCRIPTOR);
    }
    .width(280)
    .height('100%')
    .backgroundColor($r('app.color.sidebar_background'))
    .backdropBlur(100)
    .padding({ bottom: 16 });
  }

  @Builder
  sideBarButton(mode: ModeDescriptor) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.modeIsActive(mode.key) ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(mode.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(mode.label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.modeIsActive(mode.key) ? $r('app.color.active_bar_item_background') : Color.Transparent)
    .borderRadius(6)
    .onClick(() => { this.onSelectMode(mode.key); })
    .accessibilityText(mode.a11yLabel);
  }

  @Builder
  currencyEntryItem() {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.modeIsActive(MODE_CURRENCY) ? $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(CURRENCY_DESCRIPTOR.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(CURRENCY_DESCRIPTOR.label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.modeIsActive(MODE_CURRENCY) ? '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => { this.onSelectMode(MODE_CURRENCY); })
    .accessibilityText(CURRENCY_DESCRIPTOR.a11yLabel);
  }

  @Builder
  unitCategoryItem(cat: UnitCategory) {
    Row() {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.currentMode === MODE_CONVERTER && !this.showSettings && this.unitCategory === cat.key ?
          $r('app.color.accent_color') : Color.Transparent)
        .margin({ left: 2, right: 9 });
      SymbolGlyph(cat.icon)
        .fontSize(20)
        .fontColor([$r('app.color.primary_text')])
        .width(24);
      Text(UNIT_CATEGORY_RES.get(cat.key) ?? cat.key)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .fontWeight(FontWeight.Regular)
        .margin({ left: 12 });
      Blank();
    }
    .width('100%')
    .height(44)
    .padding({ right: 16 })
    .backgroundColor(this.currentMode === MODE_CONVERTER && !this.showSettings && this.unitCategory === cat.key ?
      '#0C000000' : Color.Transparent)
    .borderRadius(6)
    .onClick(() => { this.onSelectUnitCategory(cat.key); });
  }
}
