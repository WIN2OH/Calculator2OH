/**
 * 绘图键盘分类浮层：三角学 / 不等式 / 函数（从 GraphingView 迁出，阶段 2 第二批）。
 *
 * 纯展示 + 回调；三角行的 2ⁿᵈ/hyp 切换状态由页面持有，通过 @Prop + 回调传入。
 */

import { funcLabel, funcToken, ineqLabel, trigLabel } from '../../model/graph/GraphKeyboardModel';

@Component
export struct GraphCategoryMenu {
  @Prop category: string = 'trig';
  @Prop trigShift: boolean = false;
  @Prop trigHyp: boolean = false;
  onToggleShift: () => void = () => {};
  onToggleHyp: () => void = () => {};
  onInsert: (token: string) => void = (_token: string) => {};
  onClose: () => void = () => {};

  @Builder
  trigMenu() {
    // 三角学：左侧 2nd/hyp 切换列 + 右侧 3×2 函数网格
    Row({ space: 8 }) {
      Column({ space: 6 }) {
        Button(this.trigShift ? '2ⁿᵈ' : '⁻¹')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.trigShift ? $r('app.color.popup_highlight') : $r('app.color.popup_background'))
          .borderRadius(5)
          .borderColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => { this.onToggleShift(); })
          .accessibilityText($r('app.string.graph_a11y_trig_shift'));
        Button('hyp')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.popup_background'))
          .borderRadius(5)
          .borderColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .width('100%')
          .onClick(() => { this.onToggleHyp(); })
          .accessibilityText($r('app.string.graph_a11y_trig_hyp'));
      }
      .layoutWeight(1)
      .height('100%');
      ForEach([0, 1, 2], (col: number) => {
        Column({ space: 6 }) {
          Button(trigLabel(col, this.trigShift, this.trigHyp))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => {
              this.onInsert(trigLabel(col, this.trigShift, this.trigHyp) + '(');
              this.onClose();
            })
            .accessibilityText($r('app.string.graph_a11y_insert', trigLabel(col, this.trigShift, this.trigHyp)));
          Button(trigLabel(col + 3, this.trigShift, this.trigHyp))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => {
              this.onInsert(trigLabel(col + 3, this.trigShift, this.trigHyp) + '(');
              this.onClose();
            })
            .accessibilityText($r('app.string.graph_a11y_insert', trigLabel(col + 3, this.trigShift, this.trigHyp)));
        }
        .layoutWeight(1)
        .height('100%');
      }, (col: number) => 'trigcol' + col.toString());
    }
    .padding(8)
    .width(300)
    .height(96);
  }

  @Builder
  inequalityMenu() {
    Row({ space: 8 }) {
      ForEach([0, 1, 2, 3, 4], (i: number) => {
        Button(ineqLabel(i))
          .fontSize(16)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(5)
          .borderColor($r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .height(44)
          .onClick(() => {
            this.onInsert(ineqLabel(i));
            this.onClose();
          })
          .accessibilityText($r('app.string.graph_a11y_insert', ineqLabel(i)));
      }, (i: number) => 'ineq' + i.toString());
    }
    .padding(8)
    .width(280);
  }

  @Builder
  functionMenu() {
    Row({ space: 8 }) {
      ForEach([0, 1, 2], (i: number) => {
        Button(funcLabel(i))
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(5)
          .borderColor($r('app.color.button_outline'))
          .borderWidth(1)
          .layoutWeight(1)
          .height(44)
          .onClick(() => {
            this.onInsert(funcToken(funcLabel(i)));
            this.onClose();
          })
          .accessibilityText($r('app.string.graph_a11y_insert', funcLabel(i)));
      }, (i: number) => 'func' + i.toString());
    }
    .padding(8)
    .width(200);
  }

  build() {
    if (this.category === 'trig') {
      this.trigMenu();
    } else if (this.category === 'inequality') {
      this.inequalityMenu();
    } else {
      this.functionMenu();
    }
  }
}
