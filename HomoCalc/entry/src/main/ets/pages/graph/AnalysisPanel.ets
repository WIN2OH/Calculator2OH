/**
 * 函数分析面板（从 GraphingView 迁出，阶段 2 第二批）。
 *
 * 结构对齐原版 KeyGraphFeaturesPanel.xaml：
 * 顶部返回按钮 + 公式、20 号标题、12 号次要标题 + 14 号结果值的条目列表。
 * 只负责展示；分析计算与错误码解析仍由页面的 onAnalyzeEquation 完成。
 */

import { resStr } from '../../utils/ResourceText';
import { TIPS_NO_ARROW } from '../../utils/Tips';
import { AnalysisGridRow, AnalysisItem } from '../../model/cas/Types';

@Component
export struct AnalysisPanel {
  @Prop equationText: string = '';
  @Prop equationIndex: number = 0;
  @Prop lineColor: string = '#0063B1';
  @Prop items: AnalysisItem[] = [];
  @Prop error: string = '';
  onClose: () => void = () => {};

  /** 本地化字符串：必须走数字 id 路径才会按应用语言解析（见 utils/ResourceText.ets） */
  private res(res: Resource, a1?: string | number, a2?: string | number): string {
    try {
      return resStr(getContext(this).resourceManager, res, a1, a2);
    } catch (err) {
      return '';
    }
  }

  build() {
    Column() {
      Row() {
        Row() {
          SymbolGlyph($r('sys.symbol.arrow_left'))
            .fontSize(18)
            .fontColor([Color.White])
          Text('ƒ' + this.equationIndex.toString())
            .fontSize(16)
            .fontStyle(FontStyle.Italic)
            .fontColor(Color.White)
        }
        .height(40)
        .padding({ left: 8, right: 8 })
        .borderRadius(6)
        .backgroundColor(this.lineColor)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.onClose(); })
        .bindTips(this.res($r('app.string.graph_a11y_analysis_back')), TIPS_NO_ARROW)
        .accessibilityText(this.res($r('app.string.graph_a11y_analysis_back')))
        Text(this.equationText)
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ left: 10 })
          .accessibilityText(this.res($r('app.string.graph_analysis_equation_a11y')))
      }
      .width('100%')
      .padding({ left: 4, right: 10, top: 4, bottom: 4 })
      .backgroundColor($r('app.color.function_background'))
      .borderRadius(6)

      Text($r('app.string.graph_analysis_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.primary_text'))
        .width('100%')
        .padding({ left: 12, right: 10, top: 12 })

      if (this.error.length > 0) {
        Text(this.error)
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .width('100%')
          .padding({ left: 12, right: 10, top: 10 })
      } else {
        Scroll() {
          Column() {
            ForEach(this.items, (item: AnalysisItem) => {
              Column() {
                Text(item.title)
                  .fontSize(12)
                  .fontColor($r('app.color.secondary_text'))
                  .width('100%')
                if (item.gridRows.length > 0) {
                  ForEach(item.gridRows, (row: AnalysisGridRow) => {
                    Row() {
                      Text(row.interval)
                        .fontSize(14)
                        .fontColor($r('app.color.primary_text'))
                        .constraintSize({ minWidth: 64 })
                      Text(row.direction)
                        .fontSize(14)
                        .fontColor($r('app.color.primary_text'))
                        .margin({ left: 8 })
                    }
                    .width('100%')
                  }, (row: AnalysisGridRow) => row.interval + '|' + row.direction)
                } else {
                  ForEach(item.values, (value: string, index: number) => {
                    Text(value)
                      .fontSize(14)
                      .fontColor($r('app.color.primary_text'))
                      .width('100%')
                      .margin({ top: 2 })
                  }, (value: string, index: number) => value + '_' + index.toString())
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding({ top: 10, bottom: 10 })
              .accessibilityGroup(true)
            }, (item: AnalysisItem) => item.title)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 12, right: 10, top: 10, bottom: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .edgeEffect(EdgeEffect.Spring)
        .scrollBar(BarState.Auto)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
  }
}
