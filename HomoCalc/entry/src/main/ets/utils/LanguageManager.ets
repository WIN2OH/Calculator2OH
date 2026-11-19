import I18n from '@ohos.i18n';
import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';

/**
 * 语言设置。'auto' 跟随系统；其余为应用内可选语言。
 * 双语数据表（单位/货币/键位 a11y）仅有 zh/en 两套：getCurrentLanguage() 对
 * 其他语言回退 'en'，待数据表扩充后无需再改调用方。
 */
export type SpecificLanguage = 'zh' | 'en' | 'ja' | 'ko' | 'fr' | 'de' | 'es';
export type LanguageSetting = 'auto' | SpecificLanguage;

const PREFERENCES_NAME = 'app_settings';
const KEY_LANGUAGE = 'app_language';

/** 各语言设置对应的 BCP-47 标签（与 resources 下 qualifier 目录一一对应；'auto' 由调用方单独解析）。 */
const LANGUAGE_TAGS: Record<SpecificLanguage, string> = {
  'zh': 'zh-Hans-CN',
  'en': 'en-Latn-US',
  'ja': 'ja-JP',
  'ko': 'ko-KR',
  'fr': 'fr-FR',
  'de': 'de-DE',
  'es': 'es-ES',
};

export class LanguageManager {
  private static instance: LanguageManager | null = null;
  private context: Context | null = null;
  /** 已加载/已保存的语言设置的同步缓存；null 表示尚未加载。 */
  private savedSetting: LanguageSetting | null = null;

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
      this.savedSetting = setting;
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
      this.savedSetting = setting;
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
        // 跟随系统语言：显式设置系统语言标签以触发配置更新；
        // 'default' 只清除偏好而不触发 UI 刷新，需重启才生效。
        I18n.System.setAppPreferredLanguage(I18n.System.getSystemLanguage());
      } else {
        const tag = LANGUAGE_TAGS[setting];
        if (tag) {
          I18n.System.setAppPreferredLanguage(tag);
        }
      }
    } catch (err) {
      console.error(`Failed to apply language: ${err}`);
    }
  }

  /**
   * 解析当前生效语言（同步，供页面层与其他模块使用）：
   * 双语数据表（单位/货币/键位 a11y）仅覆盖 zh/en——'zh' 返回 'zh'，
   * 其余语言一律回退 'en'；'auto' 时读取系统应用偏好语言判定。
   */
  getCurrentLanguage(): 'zh' | 'en' {
    let saved: LanguageSetting;
    try {
      // loadLanguageSetting 是异步的；此处用缓存标记保证未初始化时也能同步回退。
      if (!this.context || this.savedSetting === null) {
        saved = 'auto';
      } else {
        saved = this.savedSetting;
      }
    } catch (err) {
      saved = 'auto';
    }
    if (saved === 'zh') return 'zh';
    if (saved !== 'auto' && saved !== 'en') {
      // ja/ko/fr/de/es：数据表回退英文，但不得吞掉 zh
      return 'en';
    }
    if (saved === 'en') return 'en';
    try {
      const lang = I18n.System.getAppPreferredLanguage();
      if (typeof lang === 'string' && lang.startsWith('zh')) {
        return 'zh';
      }
      return 'en';
    } catch (err) {
      console.error(`Failed to get app preferred language: ${err}`);
      return 'zh';
    }
  }

  /**
   * 获取当前语言设置的显示名称
   */
  getLanguageDisplayName(setting: LanguageSetting): ResourceStr {
    if (setting === 'zh') return $r('app.string.settings_language_zh');
    if (setting === 'en') return $r('app.string.settings_language_en');
    if (setting === 'ja') return $r('app.string.settings_language_ja');
    if (setting === 'ko') return $r('app.string.settings_language_ko');
    if (setting === 'fr') return $r('app.string.settings_language_fr');
    if (setting === 'de') return $r('app.string.settings_language_de');
    if (setting === 'es') return $r('app.string.settings_language_es');
    return $r('app.string.settings_language_auto');
  }
}
