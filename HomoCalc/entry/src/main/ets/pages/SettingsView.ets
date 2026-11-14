import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';

@Component
export struct SettingsView {
  @Prop appTheme: string = '系统';
  @Prop appLanguage: LanguageSetting = 'auto';
  @Prop primaryText: string = '#1A1A1A';
  @Prop mutedText: string = '#999999';
  @Prop cardBackground: string = '#FFFFFF';
  @Prop dividerColor: string = '#E5E5E5';
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onThemeChange: (theme: string) => void = (_theme: string) => {};
  onLanguageChange: (language: LanguageSetting) => void = (_language: LanguageSetting) => {};

  private themeLabel(value: string): ResourceStr {
    if (value === '浅色') return $r('app.string.settings_theme_light');
    if (value === '深色') return $r('app.string.settings_theme_dark');
    return $r('app.string.settings_theme_system');
  }

  @Builder
  themeRadioButton(label: string, value: string) {
    Row({ space: 12 }) {
      Radio({ value: value, group: 'theme' })
        .checked(this.appTheme === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.onThemeChange(value);
          }
        })
        .accessibilityText(label);
      Text(this.themeLabel(value))
        .fontSize(15)
        .fontColor($r('app.color.primary_text'));
      Blank();
    }
    .width('100%');
  }

  @Builder
  languageRadioButton(label: string, value: LanguageSetting) {
    Row({ space: 12 }) {
      Radio({ value: value, group: 'language' })
        .checked(this.appLanguage === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.onLanguageChange(value);
          }
        })
        .accessibilityText(label);
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'));
      Blank();
    }
    .width('100%');
  }

  build() {
    Column() {
      Text($r('app.string.settings_title'))
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.primary_text'))
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 16 });

      Scroll() {
        Column() {
          Text($r('app.string.settings_appearance'))
            .fontSize(14)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 8 });

          Column() {
            Row() {
              Text($r('app.string.settings_app_theme'))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'));
              Blank();
              Text(this.themeLabel(this.appTheme))
                .fontSize(14)
                .fontColor($r('app.color.muted_text'));
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });

            Divider().color($r('app.color.divider_color')).strokeWidth(1);

            Column({ space: 4 }) {
              this.themeRadioButton('浅色', '浅色');
              this.themeRadioButton('深色', '深色');
              this.themeRadioButton('系统', '系统');
            }
            .width('100%')
            .padding({ left: 16, top: 8, bottom: 8 });
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_language'))
            .fontSize(14)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Column() {
            Row() {
              Text($r('app.string.settings_language'))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'));
              Blank();
              Text(LanguageManager.getInstance().getLanguageDisplayName(this.appLanguage))
                .fontSize(14)
                .fontColor($r('app.color.muted_text'));
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });

            Divider().color($r('app.color.divider_color')).strokeWidth(1);

            Column({ space: 4 }) {
              this.languageRadioButton('自动（跟随系统）', 'auto');
              this.languageRadioButton('简体中文', 'zh');
              this.languageRadioButton('English', 'en');
            }
            .width('100%')
            .padding({ left: 16, top: 8, bottom: 8 });
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_language_restart_hint'))
            .fontSize(12)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 32, top: 8, bottom: 8 });

          Text($r('app.string.settings_about'))
            .fontSize(14)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Column() {
            Row() {
              Text($r('app.string.settings_app_name'))
                .fontSize(16)
                .fontColor($r('app.color.primary_text'));
              Blank();
              Text($r('app.string.settings_version'))
                .fontSize(14)
                .fontColor($r('app.color.muted_text'));
            }
            .width('100%')
            .height(48)
            .padding({ left: 16, right: 16 });
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_feedback'))
            .fontSize(15)
            .fontColor(this.accentColor)
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          Text($r('app.string.settings_contribute'))
            .fontSize(14)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 12, bottom: 16 });
        }
        .width('100%');
      }
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
      .layoutWeight(1)
      .width('100%');
    }
    .width('100%')
    .height('100%');
  }
}
