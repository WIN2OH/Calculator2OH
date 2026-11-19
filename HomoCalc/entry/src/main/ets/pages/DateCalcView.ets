@Component
export struct DateCalcView {
  @Prop dateCalcType: string = 'diff';
  @Prop dateFrom: Date = new Date();
  @Prop dateTo: Date = new Date();
  @Prop dateOffsetFrom: Date = new Date();
  @Prop dateYearOffset: number = 0;
  @Prop dateMonthOffset: number = 0;
  @Prop dateDayOffset: number = 0;
  @Prop dateIsAdd: boolean = true;
  @Prop dateDiffDisplay: string = '';
  @Prop dateDiffTotalDays: number = 0;
  @Prop dateOffsetDisplay: string = '';
  onSetCalcType: (type: string) => void = (_type: string) => {};
  onSetFrom: (d: Date) => void = (_d: Date) => {};
  onSetTo: (d: Date) => void = (_d: Date) => {};
  onSetOffsetFrom: (d: Date) => void = (_d: Date) => {};
  onSetYearOffset: (v: number) => void = (_v: number) => {};
  onSetMonthOffset: (v: number) => void = (_v: number) => {};
  onSetDayOffset: (v: number) => void = (_v: number) => {};
  onSetAdd: (isAdd: boolean) => void = (_isAdd: boolean) => {};
  @State DateFromOnHover: boolean = false;
  @State DateToOnHover: boolean = false;

  private formatDate(date: Date): string {
    const y = date.getFullYear();
    const m = date.getMonth() + 1;
    const d = date.getDate();
    return `${y}年${m}月${d}日`;
  }

  private openDatePicker(which: number): void {
    const selected: Date = which === 1 ? this.dateFrom : which === 2 ? this.dateTo : this.dateOffsetFrom;
    CalendarPickerDialog.show({
      selected: selected,
      onAccept: (value: Date) => {
        if (which === 1) {
          this.onSetFrom(value);
        } else if (which === 2) {
          this.onSetTo(value);
        } else {
          this.onSetOffsetFrom(value);
        }
      }
    });
  }

  private offsetOptions: SelectOption[] = [];

  aboutToAppear(): void {
    for (let i = 0; i <= 999; i++) {
      this.offsetOptions.push({ value: i.toString() });
    }
  }

  @Builder
  dateOffsetSelect(label: ResourceStr, a11yLabel: string, value: number, onPick: (v: number) => void) {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.muted_text'))
        .textAlign(TextAlign.Start);
      Select(this.offsetOptions)
        .selected(value)
        .value(value.toString())
        .fontColor($r('app.color.primary_text'))
        .font({ size: 16 })
        .backgroundColor($r('app.color.card_background'))
        .borderRadius(4)
        .height(36)
        .width(80)
        .onSelect((index: number) => { onPick(index); })
        .accessibilityText('选择' + a11yLabel + '偏移量，当前' + value);
    }
    .layoutWeight(0)
    .alignItems(HorizontalAlign.Start);
  }

  @Builder
  calcTypeMenuItem(type: string, label: ResourceStr) {
    Row() {
      Column()
        .width(4)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.dateCalcType === type ? $r('app.color.accent_color') : Color.Transparent);
      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.primary_text'))
        .margin({ left: 10 })
        .maxLines(1)
        .textAlign(TextAlign.Start);
    }
    .width(230)
    .height(36)
    .padding({ left: 8, right: 12 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.onSetCalcType(type); })
    .accessibilityText('选择计算类型：' + label);
  }

  @Builder
  calcTypeMenu() {
    Column() {
      this.calcTypeMenuItem('diff', $r('app.string.date_diff'));
      this.calcTypeMenuItem('offset', $r('app.string.date_offset'));
    }
    .padding(0)
    .backgroundColor(Color.Transparent)
    .backdropBlur(100)
    .borderRadius(8)
  }

  build() {
    Column({ space: 16 }) {
      Row({ space: 8 }) {
        Text(this.dateCalcType === 'diff' ? $r('app.string.date_diff') : $r('app.string.date_offset'))
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .fontWeight(FontWeight.Medium)
          .padding({ left: 0, right: 10, top: 4, bottom: 4 })
          .backgroundColor(Color.Transparent)
          .borderRadius(6);
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontColor([$r('app.color.primary_text')])
      }
      .padding({ left: 20, right: 20 })
      .bindMenu(this.calcTypeMenu,{backgroundColor:$r('app.color.card_background'),borderRadius:8,backgroundBlurStyle:BlurStyle.NONE})
      .accessibilityText('切换计算类型，当前' + (this.dateCalcType === 'diff' ? '日期差值' : '日期加减'));

      if (this.dateCalcType === 'diff') {
        Column({ space: 16 }) {
          Column({ space: 8 }) {
            Text($r('app.string.date_from'))
              .fontSize(16)
              .fontColor($r('app.color.muted_text'));
            Text(this.formatDate(this.dateFrom))
              .fontSize(16)
              .fontColor($r('app.color.primary_text'))
              .padding({ left: 0, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Color.Transparent)
              .borderRadius(6)
              .layoutWeight(0)
              .textAlign(TextAlign.Start)
              .onClick(() => { this.openDatePicker(1); })
              .accessibilityText('选择起始日期，当前' + this.formatDate(this.dateFrom));
          }
          .alignItems(HorizontalAlign.Start)
          .backgroundColor(this.DateFromOnHover ? $r('app.color.operator_panel_background') : Color.Transparent)
          .onHover((hover: boolean) => { this.DateFromOnHover = hover; });
          Column({ space: 8 }) {
            Text($r('app.string.date_to'))
              .fontSize(16)
              .fontColor($r('app.color.muted_text'));
            Text(this.formatDate(this.dateTo))
              .fontSize(16)
              .fontColor($r('app.color.primary_text'))
              .padding({ left: 0, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Color.Transparent)
              .borderRadius(6)
              .layoutWeight(0)
              .textAlign(TextAlign.Start)
              .onClick(() => { this.openDatePicker(2); })
              .accessibilityText('选择结束日期，当前' + this.formatDate(this.dateTo));
          }
          .alignItems(HorizontalAlign.Start)
          .backgroundColor(this.DateToOnHover ? $r('app.color.operator_panel_background') : Color.Transparent)
          .onHover((hover: boolean) => { this.DateToOnHover = hover; });
          Column({ space: 8 }) {
            Text($r('app.string.date_difference'))
              .fontSize(14)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .textAlign(TextAlign.Start);
            Text(this.dateDiffDisplay)
              .fontSize(24)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.primary_text'))
              .width('100%')
              .textAlign(TextAlign.Start);
            if (this.dateDiffTotalDays > 0 && this.dateDiffDisplay !== '' && this.dateDiffDisplay !== '相同日期') {
              Text(this.dateDiffTotalDays + ' 天')
                .fontSize(16)
                .fontColor($r('app.color.secondary_text'))
                .width('100%')
                .textAlign(TextAlign.Start);
            }
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor(Color.Transparent)
          .borderRadius(8);
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 12 });
      } else {
        Column() {
          Column({ space: 8 }) {
            Text($r('app.string.date_start'))
              .fontSize(14)
              .fontColor($r('app.color.muted_text'));
            Row({ space: 8 }) {
              Text(this.formatDate(this.dateOffsetFrom))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'))
                .layoutWeight(0)
                .textAlign(TextAlign.Start);
              SymbolGlyph($r('sys.symbol.calendar'))
                .fontSize(20)
                .fontColor([$r('app.color.secondary_text')]);
            }
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(4)
            .border({ width: 1, color: $r('app.color.divider_color') })
            .onClick(() => { this.openDatePicker(3); })
            .accessibilityText('选择开始日期，当前' + this.formatDate(this.dateOffsetFrom));
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .margin({ top: 8 });

          Row({ space: 20 }) {
            Row({ space: 6 }) {
              Radio({ value: 'add', group: 'dateOffsetDirection', indicatorType: RadioIndicatorType.DOT })
                .checked(this.dateIsAdd)
                .onChange((checked: boolean) => { if (checked) { this.onSetAdd(true); } });
              Text($r('app.string.date_add'))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'));
            }
            .onClick(() => { this.onSetAdd(true); })
            .accessibilityText($r('app.string.a11y_date_add'));
            Row({ space: 6 }) {
              Radio({ value: 'subtract', group: 'dateOffsetDirection', indicatorType: RadioIndicatorType.DOT })
                .checked(!this.dateIsAdd)
                .onChange((checked: boolean) => { if (checked) { this.onSetAdd(false); } });
              Text($r('app.string.date_subtract'))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'));
            }
            .onClick(() => { this.onSetAdd(false); })
            .accessibilityText($r('app.string.a11y_date_subtract'));
          }
          .width('100%')
          .margin({ top: 24 });

          Row({ space: 12 }) {
            this.dateOffsetSelect($r('app.string.date_year'), '年', this.dateYearOffset,
              (v: number) => { this.onSetYearOffset(v); });
            this.dateOffsetSelect($r('app.string.date_month'), '月', this.dateMonthOffset,
              (v: number) => { this.onSetMonthOffset(v); });
            this.dateOffsetSelect($r('app.string.date_day'), '天', this.dateDayOffset,
              (v: number) => { this.onSetDayOffset(v); });
          }
          .width('100%')
          .align(Alignment.Start)
          .alignItems(VerticalAlign.Top)
          .margin({ top: 24 });

          Column({ space: 6 }) {
            Text($r('app.string.date_result'))
              .fontSize(14)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .textAlign(TextAlign.Start);
            Text(this.dateOffsetDisplay)
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.primary_text'))
              .width('100%')
              .textAlign(TextAlign.Start);
          }
          .width('100%')
          .margin({ top: 32 });
        }
        .padding({ left: 20, right: 20, bottom: 12 });
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .layoutWeight(1);
  }
}
