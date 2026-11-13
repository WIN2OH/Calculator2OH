@Component
export struct SettingsView {
  @Prop appTheme: string = '系统';
  @Prop primaryText: string = '#1A1A1A';
  @Prop mutedText: string = '#999999';
  @Prop cardBackground: string = '#FFFFFF';
  @Prop dividerColor: string = '#E5E5E5';
  @Prop blue: string = '#0067C0';
  onThemeChange: (theme: string) => void = (_theme: string) => {};

  @Builder
  themeRadioButton(label: string, value: string) {
    Row({ space: 12 }) {
      Radio({ value: label, group: 'theme' })
        .checked(this.appTheme === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.onThemeChange(value);
          }
        });
      Text(label)
        .fontSize(15)
        .fontColor(this.primaryText);
      Blank();
    }
    .width('100%');
  }

  build() {
    Column() {
      Text('设置')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.primaryText)
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 16 });

      Scroll() {
        Column() {
          Text('外观')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 8 });

          Column() {
            Row() {
              Text('应用程序主题')
                .fontSize(16)
                .fontColor(this.primaryText);
              Blank();
              Text(this.appTheme)
                .fontSize(14)
                .fontColor(this.mutedText);
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });

            Divider().color(this.dividerColor).strokeWidth(1);

            Column({ space: 4 }) {
              this.themeRadioButton('浅色', '浅色');
              this.themeRadioButton('深色', '深色');
              this.themeRadioButton('系统', '系统');
            }
            .width('100%')
            .padding({ left: 16, top: 8, bottom: 8 });
          }
          .backgroundColor(this.cardBackground)
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('关于')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Column() {
            Row() {
              Text('计算器')
                .fontSize(16)
                .fontColor(this.primaryText);
              Blank();
              Text('版本 11.2607.0.0')
                .fontSize(14)
                .fontColor(this.mutedText);
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });
          }
          .backgroundColor(this.cardBackground)
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text('发送反馈')
            .fontSize(15)
            .fontColor(this.blue)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Text('若要了解如何参与 Windows 计算器，请在 GitHub 上查看该项目。')
            .fontSize(14)
            .fontColor(this.mutedText)
            .width('100%')
            .padding({ left: 20, top: 12, bottom: 16 });
        }
        .width('100%');
      }
      .align(Alignment.Top)
      .layoutWeight(1)
      .width('100%');
    }
    .width('100%')
    .height('100%');
  }
}