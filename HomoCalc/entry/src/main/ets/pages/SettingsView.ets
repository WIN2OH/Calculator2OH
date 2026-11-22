import { TIPS_NO_ARROW } from '../utils/Tips';
import { LanguageManager, LanguageSetting } from '../utils/LanguageManager';
import { DEFAULT_RATE_SOURCE_URL } from '../utils/CurrencyRateService';
import { common, Want } from '@kit.AbilityKit';

/**
 * Two-line header for a collapsible settings group, mirroring the Windows
 * `toolkit:SettingsExpander` header. Implemented as a separate `@Component`
 * (not a `@Builder`) because `@Builder` parameters are captured by value and
 * do not update when the parent's `@State` changes — a dedicated component
 * with `@Prop expanded` re-renders and rotates the chevron correctly.
 */

function startBrowsableAbility(context: common.UIAbilityContext, url: string): void {
  let want: Want = {
    action: 'ohos.want.action.viewData',
    entities: ['entity.system.browsable'],
    uri: url,
    parameters: {
      'ohos.ability.params.showDefaultPicker': true
    }
  };
  context.startAbility(want)
    .then(() => {
      console.error('Start ' + url + ' successfully.');
    })
    .catch((err: BusinessError) => {
      console.error(`Failed to startAbility. Code: ${err.code}, message: ${err.message}`);
    });
}

@Component
struct ExpanderHeader {
  @Prop title: ResourceStr = '';
  @Prop subtitle: ResourceStr | null = null;
  @Prop expanded: boolean = false;
  onToggle: () => void = () => {};

  build() {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(16)
          .fontColor($r('app.color.primary_text'));
        if (this.subtitle !== null) {
          Text(this.subtitle)
            .fontSize(13)
            .fontColor($r('app.color.muted_text'));
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1);

      Text('󰃛')
        .fontSize(16)
        .fontColor($r('app.color.muted_text'))
        .rotate({ angle: this.expanded ? 180 : 0 })
        .animation({ duration: 250, curve: Curve.Friction });
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => this.onToggle())
    .accessibilityRole(AccessibilityRoleType.BUTTON)
    .accessibilityDescription(
      this.expanded
        ? $r('app.string.a11y_settings_expander_collapse')
        : $r('app.string.a11y_settings_expander_expand')
    );
  }
}

@Component
export struct SettingsView {
  @Prop appTheme: string = 'system';
  @Prop appLanguage: LanguageSetting = 'auto';
  @State themeExpanded: boolean = false;
  @State languageExpanded: boolean = false;
  /** 汇率更新源：外部传入的持久化值 + 本地编辑态 */
  @Prop rateSource: string = '';
  @State rateSourceDraft: string = '';
  @State rateSourceExpanded: boolean = false;
  @State aboutExpanded: boolean = false;
  @Prop primaryText: string = '#1A1A1A';
  @Prop mutedText: string = '#999999';
  @Prop cardBackground: string = '#FFFFFF';
  @Prop dividerColor: string = '#E5E5E5';
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onThemeChange: (theme: string) => void = (_theme: string) => {};
  onLanguageChange: (language: LanguageSetting) => void = (_language: LanguageSetting) => {};
  onRateSourceChange: (url: string) => void = (_url: string) => {};

  private themeLabel(value: string): Resource {
    if (value === 'light') return $r('app.string.settings_theme_light');
    if (value === 'dark') return $r('app.string.settings_theme_dark');
    return $r('app.string.settings_theme_system');
  }

  /**
   * Expand/collapse transition. `animateTo` drives both the conditional content
   * height change and the chevron rotation so the panel animates smoothly.
   */
  private animateToggle(toggle: () => void): void {
    animateTo({ duration: 250, curve: Curve.Friction }, () => {
      toggle();
    });
  }

  private toggleTheme(): void {
    this.animateToggle(() => { this.themeExpanded = !this.themeExpanded; });
  }

  private toggleLanguage(): void {
    this.animateToggle(() => { this.languageExpanded = !this.languageExpanded; });
  }

  private toggleAbout(): void {
    this.animateToggle(() => { this.aboutExpanded = !this.aboutExpanded; });
  }

  private startSettingPage(uri: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const want: Want = {
      bundleName: 'com.huawei.hmos.settings',
      abilityName: 'com.huawei.hmos.settings.MainAbility',
      uri: uri
    };
    context.startAbility(want)
      .then(() => {
      })
      .catch((err: BusinessError) => {
      });
  }

  @Builder
  themeRadioButton(value: string) {
    Row({ space: 12 }) {
      Radio({ value: value, group: 'theme', indicatorType: RadioIndicatorType.DOT })
        .checked(this.appTheme === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.onThemeChange(value);
          }
        })
        .accessibilityText(this.themeLabel(value));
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
  languageRadioButton(label: Resource, value: LanguageSetting) {
    Row({ space: 12 }) {
      Radio({ value: value, group: 'language', indicatorType: RadioIndicatorType.DOT })
        .checked(this.appLanguage === value)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.onLanguageChange(value);
          }
        })
        .accessibilityText(label);
      Text(label)
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .onClick(() => {
          this.onLanguageChange(value);
        });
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
  aboutLink(label: ResourceStr, url: string) {
    Text(label)
      .fontSize(15)
      .fontColor(this.accentColor)
      .textAlign(TextAlign.Start)
      .width('100%')
      .padding({left:80})
      // 对齐原版：许可条款链接悬浮显示目标地址（ms-settings 页显示协议路径）
      .bindTips(url === '' ? 'ms-settings:about' : url, TIPS_NO_ARROW)
      .onClick(() => {
        const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
        if (url == '') {
          this.startSettingPage('about_device');
        } else {
          startBrowsableAbility(context, url);
        }
      });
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
            ExpanderHeader({
              title: $r('app.string.settings_app_theme'),
              subtitle: $r('app.string.settings_app_theme_desc'),
              expanded: this.themeExpanded,
              onToggle: () => { this.toggleTheme(); }
            })
            if (this.themeExpanded) {
              Divider();
              Column() {
                this.themeRadioButton('light');
                this.themeRadioButton('dark');
                this.themeRadioButton('system');
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 4, bottom: 12 })
              .clip(true);
            }
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_language'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          // Language expander — collapsed shows header + current language, expanded shows radios.
          Column() {
            ExpanderHeader({
              title: $r('app.string.settings_language'),
              subtitle: LanguageManager.getInstance().getLanguageDisplayName(this.appLanguage) as ResourceStr,
              expanded: this.languageExpanded,
              onToggle: () => { this.toggleLanguage(); }
            })
            if (this.languageExpanded) {
              Divider();
              Column() {
                this.languageRadioButton($r('app.string.settings_language_auto'), 'auto');
                this.languageRadioButton($r('app.string.settings_language_zh'), 'zh');
                this.languageRadioButton($r('app.string.settings_language_en'), 'en');
                this.languageRadioButton($r('app.string.settings_language_ja'), 'ja');
                this.languageRadioButton($r('app.string.settings_language_ko'), 'ko');
                this.languageRadioButton($r('app.string.settings_language_fr'), 'fr');
                this.languageRadioButton($r('app.string.settings_language_de'), 'de');
                this.languageRadioButton($r('app.string.settings_language_es'), 'es');
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 4, bottom: 12 })
              .clip(true);
            }
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_language_restart_hint'))
            .fontSize(12)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 32, right: 16, top: 8, bottom: 8 });

          Text($r('app.string.mode_currency'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          // 汇率更新源 expander：自定义货币在线汇率数据地址
          Column() {
            ExpanderHeader({
              title: $r('app.string.settings_rate_source'),
              subtitle: $r('app.string.settings_rate_source_desc'),
              expanded: this.rateSourceExpanded,
              onToggle: () => { this.animateToggle(() => { this.rateSourceExpanded = !this.rateSourceExpanded; }); }
            })
            if (this.rateSourceExpanded) {
              Divider();
              Column({ space: 8 }) {
                TextInput({
                  text: this.rateSourceDraft.length > 0 ? this.rateSourceDraft : this.rateSource,
                  placeholder: DEFAULT_RATE_SOURCE_URL
                })
                  .fontSize(14)
                  .fontColor($r('app.color.primary_text'))
                  .backgroundColor($r('app.color.function_background'))
                  .borderRadius(6)
                  .borderWidth(1)
                  .borderColor($r('app.color.button_outline'))
                  .height(40)
                  .width('100%')
                  .onChange((v: string) => { this.rateSourceDraft = v; });
                Row({ space: 8 }) {
                  Button($r('app.string.settings_rate_source_save'))
                    .fontSize(14)
                    .height(32)
                    .backgroundColor($r('app.color.accent_color'))
                    .fontColor(Color.White)
                    .onClick(() => { this.onRateSourceChange(this.rateSourceDraft.length > 0 ? this.rateSourceDraft : this.rateSource); })
                  Button($r('app.string.settings_rate_source_reset'))
                    .fontSize(14)
                    .height(32)
                    .backgroundColor($r('app.color.function_background'))
                    .fontColor($r('app.color.primary_text'))
                    .onClick(() => {
                      this.rateSourceDraft = '';
                      this.onRateSourceChange('');
                    })
                }
                .width('100%')
                .justifyContent(FlexAlign.End)
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 8, bottom: 12 })
              .clip(true);
            }
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_about'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.muted_text'))
            .width('100%')
            .padding({ left: 20, top: 24, bottom: 8 });

          // About expander — always shows copyright + version, expands to centered license links.
          Column() {
            ExpanderHeader({
              title: $r('app.string.settings_app_name'),
              subtitle: $r('app.string.settings_app_copyright'),
              expanded: this.aboutExpanded,
              onToggle: () => { this.toggleAbout(); }
            })
            Text($r('app.string.settings_version'))
              .fontSize(13)
              .fontColor($r('app.color.muted_text'))
              .width('100%')
              .padding({ left: 16, right: 16, top: 8, bottom: 8 });
            if (this.aboutExpanded) {
              Divider()
              Column({ space: 24 }) {
                this.aboutLink($r('app.string.settings_eula'),'');
                this.aboutLink($r('app.string.settings_services_agreement'),'https://www.microsoft.com/zh-cn/servicesagreement');
                this.aboutLink($r('app.string.settings_privacy_statement'),'https://www.microsoft.com/zh-cn/privacy/privacystatement');
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
              .padding({ top: 20, bottom: 20 })
              .clip(true);
            }
          }
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(8)
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .margin({ left: 16, right: 16 });

          Text($r('app.string.settings_feedback'))
            .fontSize(15)
            .fontColor(this.accentColor)
            .width('100%')
            .padding({ left: 40, top: 24, bottom: 8 })
            .onClick(() => {
              const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
              startBrowsableAbility(context,'https://gitee.com/system_administrator/homocalc/issues/new');
            })
            .bindTips('https://gitee.com/system_administrator/homocalc/issues/new', TIPS_NO_ARROW);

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
    .layoutWeight(1);
  }
}
