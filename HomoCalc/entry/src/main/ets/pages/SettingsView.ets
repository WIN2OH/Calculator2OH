import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';

@Component
export struct SettingsView {
  @Prop appTheme: string = '系统';
  @Prop appLanguage: LanguageSetting = 'auto';
  @State themeExpanded: boolean = false;
  @State languageExpanded: boolean = false;
  @State aboutExpanded: boolean = false;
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
        .fontColor($r('app.color.primary_text'))
        .onClick(() => {
          this.onThemeChange(value);
        });
      Blank();
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 ,left:50 });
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
    .width('100%')
    .padding({ top: 8, bottom: 8 ,left:50 });
  }

  /**
   * Centered blue link row shown inside the expanded About card, matching the
   * Windows reference (license terms, services agreement, privacy statement).
   */
  @Builder
  aboutLink(label: ResourceStr) {
    Text(label)
      .fontSize(15)
      .fontColor(this.accentColor)
      .textAlign(TextAlign.Start)
      .width('100%')
      .padding({left:80});
  }

  /**
   * Two-line header for a collapsible settings group, mirroring the Windows
   * `toolkit:SettingsExpander` header: bold title, secondary subtitle and a
   * chevron that rotates when expanded. No leading icon and no right-side
   * value, matching the Windows reference.
   */
  @Builder
  expanderHeader(
    title: ResourceStr,
    subtitle: ResourceStr | null,
    expanded: boolean,
    onToggle: () => void
  ) {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(title)
          .fontSize(16)
          .fontColor($r('app.color.primary_text'));
        if (subtitle !== null) {
          Text(subtitle)
            .fontSize(13)
            .fontColor($r('app.color.muted_text'));
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      SymbolGlyph(expanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
        .fontSize(14)
        .fontColor([$r('app.color.muted_text')]);
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => onToggle())
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .accessibilityDescription(
      expanded ? $r('app.string.a11y_settings_expander_collapse') : $r('app.string.a11y_settings_expander_expand')
    );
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
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 8 });

          // App theme expander — collapsed shows header only, expanded shows radios.
          Column() {
            this.expanderHeader(
              $r('app.string.settings_app_theme'),
              $r('app.string.settings_app_theme_desc'),
              this.themeExpanded,
              () => { this.themeExpanded = !this.themeExpanded; }
            );
            if (this.themeExpanded) {
              Divider().color($r('app.color.divider_color')).strokeWidth(1);
              Column() {
                this.themeRadioButton('浅色', '浅色');
                this.themeRadioButton('深色', '深色');
                this.themeRadioButton('系统', '系统');
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 4, bottom: 12 });
            }
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_language'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          // Language expander — collapsed shows header + current language, expanded shows radios.
          Column() {
            this.expanderHeader(
              $r('app.string.settings_language'),
              LanguageManager.getInstance().getLanguageDisplayName(this.appLanguage) as ResourceStr,
              this.languageExpanded,
              () => { this.languageExpanded = !this.languageExpanded; }
            );
            if (this.languageExpanded) {
              Divider().color($r('app.color.divider_color')).strokeWidth(1);
              Column() {
                this.languageRadioButton('自动（跟随系统）', 'auto');
                this.languageRadioButton('简体中文', 'zh');
                this.languageRadioButton('English', 'en');
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 4, bottom: 12 });
            }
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
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          // About expander — always shows copyright + version, expands to centered license links.
          Column() {
            this.expanderHeader(
              $r('app.string.settings_app_name'),
              $r('app.string.settings_app_copyright'),
              this.aboutExpanded,
              () => { this.aboutExpanded = !this.aboutExpanded; }
            );
            Text($r('app.string.settings_version'))
              .fontSize(13)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .padding({ left: 16, right: 16, top: 8, bottom: 8 });
            if (this.aboutExpanded) {
              Divider().color($r('app.color.divider_color')).strokeWidth(1);
              Column({ space: 24 }) {
                this.aboutLink($r('app.string.settings_eula'));
                this.aboutLink($r('app.string.settings_services_agreement'));
                this.aboutLink($r('app.string.settings_privacy_statement'));
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
              .padding({ top: 20, bottom: 20 });
            }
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
