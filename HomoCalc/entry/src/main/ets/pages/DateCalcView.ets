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
  @Prop showDatePicker: number = 0;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onToggleCalcType: () => void = () => {};
  onShowDatePicker: (which: number) => void = (_which: number) => {};
  onHideDatePicker: () => void = () => {};
  onSetFrom: (d: Date) => void = (_d: Date) => {};
  onSetTo: (d: Date) => void = (_d: Date) => {};
  onSetOffsetFrom: (d: Date) => void = (_d: Date) => {};
  onSetYearOffset: (v: number) => void = (_v: number) => {};
  onSetMonthOffset: (v: number) => void = (_v: number) => {};
  onSetDayOffset: (v: number) => void = (_v: number) => {};
  onSetAdd: (isAdd: boolean) => void = (_isAdd: boolean) => {};
  @State DateCalcTypeOnHover: boolean = false;
  @State DateFromOnHover: boolean = false;
  @State DateToOnHover: boolean = false;

  private formatDate(date: Date): string {
    const y = date.getFullYear();
    const m = date.getMonth() + 1;
    const d = date.getDate();
    return `${y}-${m.toString().padStart(2, '0')}-${d.toString().padStart(2, '0')}`;
  }

  @Builder
  dateOffsetKey(label: string, value: number, onDec: () => void, onInc: () => void) {
    Row({ space: 6 }) {
      Button('-')
        .fontSize(16)
        .backgroundColor('#E9E9E9')
        .fontColor($r('app.color.primary_text'))
        .width(40)
        .height(34)
        .onClick(() => onDec())
        .accessibilityText('减少' + label);
      Text(label + ': ' + value)
        .fontSize(14)
        .fontColor($r('app.color.primary_text'))
        .layoutWeight(1)
        .textAlign(TextAlign.Start);
      Button('+')
        .fontSize(16)
        .backgroundColor('#E9E9E9')
        .fontColor($r('app.color.primary_text'))
        .width(40)
        .height(34)
        .onClick(() => onInc())
        .accessibilityText('增加' + label);
    }
    .layoutWeight(1)
    .width('100%');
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
          .borderRadius(6)
          .onClick(() => this.onToggleCalcType())
          .accessibilityText('切换计算类型，当前' + (this.dateCalcType === 'diff' ? '日期差值' : '日期加减'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .onClick(() => this.onToggleCalcType())
          .foregroundColor($r('app.color.primary_text'))
      }
      .padding({ left: 20, right: 20 })
      .backgroundColor(this.DateCalcTypeOnHover ? $r('app.color.operator_panel_background') : Color.Transparent)
      .onHover((hover: boolean) => { this.DateCalcTypeOnHover = hover; });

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
              .onClick(() => { this.onShowDatePicker(1); })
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
              .onClick(() => { this.onShowDatePicker(2); })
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
          if (this.showDatePicker > 0) {
            DatePicker({
              start: new Date(1, 0, 1),
              end: new Date(9999, 11, 31),
              selected: this.showDatePicker === 1 ? this.dateFrom : this.dateTo
            })
              .width('100%')
              .onDateChange((value: Date) => {
                if (this.showDatePicker === 1) {
                  this.onSetFrom(value);
                } else {
                  this.onSetTo(value);
                }
              });
            Button($r('app.string.date_confirm'))
              .width('100%')
              .fontSize(16)
              .backgroundColor(this.accentColor)
              .onClick(() => { this.onHideDatePicker(); })
              .accessibilityText($r('app.string.a11y_date_confirm'));
          }
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 12 });
      } else {
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Text($r('app.string.date_start'))
              .fontSize(16)
              .fontColor($r('app.color.secondary_text'));
            Text(this.formatDate(this.dateOffsetFrom))
              .fontSize(16)
              .fontColor(this.accentColor)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Color.Transparent)
              .borderRadius(6)
              .layoutWeight(1)
              .textAlign(TextAlign.Start)
              .onClick(() => { this.onShowDatePicker(3); })
              .accessibilityText('选择起始日期，当前' + this.formatDate(this.dateOffsetFrom));
          }
          .width('100%');
          Row({ space: 8 }) {
            Text(this.dateIsAdd ? $r('app.string.date_add') : $r('app.string.date_subtract'))
              .fontSize(16)
              .fontColor($r('app.color.secondary_text'));
            Text(this.dateYearOffset.toString() + ' ' + $r('app.string.date_year'))
              .fontSize(15)
              .fontColor($r('app.color.muted_text'))
              .layoutWeight(1);
            Text(this.dateMonthOffset.toString() + ' ' + $r('app.string.date_month'))
              .fontSize(15)
              .fontColor($r('app.color.muted_text'))
              .layoutWeight(1);
            Text(this.dateDayOffset.toString() + ' ' + $r('app.string.date_day'))
              .fontSize(15)
              .fontColor($r('app.color.muted_text'))
              .layoutWeight(1);
          }
          .width('100%');
          Row({ space: 4 }) {
            this.dateOffsetKey('Y+', this.dateYearOffset,
              () => this.onSetYearOffset(Math.max(0, this.dateYearOffset - 1)),
              () => this.onSetYearOffset(Math.min(999, this.dateYearOffset + 1)));
            this.dateOffsetKey('M+', this.dateMonthOffset,
              () => this.onSetMonthOffset(Math.max(0, this.dateMonthOffset - 1)),
              () => this.onSetMonthOffset(Math.min(999, this.dateMonthOffset + 1)));
            this.dateOffsetKey('D+', this.dateDayOffset,
              () => this.onSetDayOffset(Math.max(0, this.dateDayOffset - 1)),
              () => this.onSetDayOffset(Math.min(999, this.dateDayOffset + 1)));
          }
          .width('100%');
          Row({ space: 4 }) {
            Button($r('app.string.date_add'))
              .fontSize(14)
              .fontColor(this.dateIsAdd ? '#FFFFFF' : '#333333')
              .backgroundColor(this.dateIsAdd ? this.accentColor : '#E9E9E9')
              .borderRadius(6)
              .layoutWeight(1)
              .height(34)
              .onClick(() => { this.onSetAdd(true); })
              .accessibilityText($r('app.string.a11y_date_add'));
            Button($r('app.string.date_subtract'))
              .fontSize(14)
              .fontColor(!this.dateIsAdd ? '#FFFFFF' : '#333333')
              .backgroundColor(!this.dateIsAdd ? this.accentColor : '#E9E9E9')
              .borderRadius(6)
              .layoutWeight(1)
              .height(34)
              .onClick(() => { this.onSetAdd(false); })
              .accessibilityText($r('app.string.a11y_date_subtract'));
          }
          .width('100%');
          Column({ space: 6 }) {
            Text($r('app.string.date_result'))
              .fontSize(14)
              .fontColor($r('app.color.muted_text'))
              .width('100%');
            Text(this.dateOffsetDisplay)
              .fontSize(20)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.primary_text'))
              .width('100%')
              .textAlign(TextAlign.Start);
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8);
          if (this.showDatePicker === 3) {
            DatePicker({
              start: new Date(1, 0, 1),
              end: new Date(9999, 11, 31),
              selected: this.dateOffsetFrom
            })
              .width('100%')
              .onDateChange((value: Date) => {
                this.onSetOffsetFrom(value);
              });
            Button($r('app.string.date_confirm'))
              .width('100%')
              .fontSize(16)
              .backgroundColor(this.accentColor)
              .onClick(() => { this.onHideDatePicker(); })
              .accessibilityText($r('app.string.a11y_date_confirm'));
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 12 });
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .layoutWeight(1);
  }
}
