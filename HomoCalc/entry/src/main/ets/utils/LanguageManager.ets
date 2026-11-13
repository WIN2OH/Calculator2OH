import I18n from '@ohos.i18n';
import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';

export type LanguageSetting = 'auto' | 'zh' | 'en';

const PREFERENCES_NAME = 'app_settings';
const KEY_LANGUAGE = 'app_language';

export class LanguageManager {
  private static instance: LanguageManager | null = null;
  private context: Context | null = null;

  private constructor() {}

  static getInstance(): LanguageManager {
    if (!LanguageManager.instance) {
      LanguageManager.instance = new LanguageManager();
    }
    return LanguageManager.instance;
  }

  init(context: Context): void {
    this.context = context;
  }

  /**
   * 保存语言设置到 Preferences
   */
  async saveLanguageSetting(setting: LanguageSetting): Promise<void> {
    if (!this.context) return;

    try {
      const dataPreferences = await preferences.getPreferences(this.context, PREFERENCES_NAME);
      await dataPreferences.put(KEY_LANGUAGE, setting);
      await dataPreferences.flush();
    } catch (err) {
      console.error(`Failed to save language setting: ${err}`);
    }
  }

  /**
   * 从 Preferences 读取语言设置
   */
  async loadLanguageSetting(): Promise<LanguageSetting> {
    if (!this.context) return 'auto';

    try {
      const dataPreferences = await preferences.getPreferences(this.context, PREFERENCES_NAME);
      const setting = await dataPreferences.get(KEY_LANGUAGE, 'auto') as LanguageSetting;
      return setting;
    } catch (err) {
      console.error(`Failed to load language setting: ${err}`);
      return 'auto';
    }
  }

  /**
   * 应用语言设置到系统
   * @param setting 语言设置（'auto' | 'zh' | 'en'）
   */
  applyLanguage(setting: LanguageSetting): void {
    try {
      if (setting === 'auto') {
        // 跟随系统语言
        I18n.System.setAppPreferredLanguage('default');
      } else if (setting === 'zh') {
        // 简体中文
        I18n.System.setAppPreferredLanguage('zh-Hans-CN');
      } else if (setting === 'en') {
        // English
        I18n.System.setAppPreferredLanguage('en-Latn-US');
      }
    } catch (err) {
      console.error(`Failed to apply language: ${err}`);
    }
  }

  /**
   * 获取当前语言设置的显示名称
   */
  getLanguageDisplayName(setting: LanguageSetting): ResourceStr {
    if (setting === 'zh') return $r('app.string.settings_language_zh');
    if (setting === 'en') return $r('app.string.settings_language_en');
    return $r('app.string.settings_language_auto');
  }
}
