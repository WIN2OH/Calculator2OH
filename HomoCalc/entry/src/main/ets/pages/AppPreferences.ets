import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DEFAULT_RATE_SOURCE_URL } from '../utils/CurrencyRateService';

/** Preferences 存储名与键名：主题、货币汇率缓存、页面恢复 */
const THEME_PREFS_NAME = 'app_settings';
const KEY_THEME = 'app_theme';
// 货币汇率：自定义更新源 URL 与上次在线结果的缓存
const KEY_RATE_SOURCE = 'currency_rate_source';
const KEY_RATE_CACHE = 'currency_rates_cache';
const KEY_RATE_UPDATED = 'currency_rates_updated';
// 页面恢复：上次所在模式 + 转换器类别 + 货币币种对（对齐原版退出重开回到上次页面）
const KEY_LAST_MODE = 'last_mode';
const KEY_LAST_UNIT_CATEGORY = 'last_unit_category';
const KEY_LAST_CURRENCY_FROM = 'last_currency_from';
const KEY_LAST_CURRENCY_TO = 'last_currency_to';

/** 启动设置载入结果：主题稳定 key + 汇率源/缓存原始值 */
export class AppSettingsData {
  theme: string = 'system';
  rateSource: string = DEFAULT_RATE_SOURCE_URL;
  rateCacheJson: string = '';
  rateCacheUpdatedAt: string = '';
}

/** 页面恢复读取结果（原始存储值，合法性校验由调用方完成） */
export class SavedPage {
  mode: string = '';
  unitCategory: string = '';
  currencyFrom: string = '';
  currencyTo: string = '';
}

/** 页面持久化入参：上次所在模式 + 转换器类别 + 货币币种对 */
export class PersistedUiState {
  mode: string = '';
  unitCategory: string = '';
  currencyFrom: string = '';
  currencyTo: string = '';
}

/**
 * 应用持久化统一入口：主题/货币汇率缓存/页面恢复的 Preferences 读写。
 * 纯逻辑类，不持有任何 UI 状态（ArkTS @State 必须留在组件内）；
 * 调用方（Index）负责把读取结果应用到引擎/界面，并维护 restoringPage 抑制时序。
 */
export class AppPreferences {
  /** 旧版本 Preferences 以本地化中文文本存储主题，迁移映射为稳定 key（'system' | 'light' | 'dark'） */
  private static normalizeThemeValue(value: string): string {
    if (value === '深色') return 'dark';
    if (value === '浅色') return 'light';
    if (value === '系统') return 'system';
    return value;
  }

  /** 读取主题（含旧值迁移回写）与货币汇率自定义源/上次在线缓存 */
  static async loadSettings(ctx: common.UIAbilityContext): Promise<AppSettingsData> {
    const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
    const rawTheme = await prefs.get(KEY_THEME, 'system') as string;
    const theme = AppPreferences.normalizeThemeValue(rawTheme);
    if (theme !== rawTheme) {
      // 旧值迁移后回写，避免下次启动重复迁移
      await prefs.put(KEY_THEME, theme);
      await prefs.flush();
    }
    const data = new AppSettingsData();
    data.theme = theme;
    data.rateSource = await prefs.get(KEY_RATE_SOURCE, DEFAULT_RATE_SOURCE_URL) as string;
    data.rateCacheJson = await prefs.get(KEY_RATE_CACHE, '') as string;
    data.rateCacheUpdatedAt = await prefs.get(KEY_RATE_UPDATED, '') as string;
    return data;
  }

  /** 保存主题稳定 key（'system' | 'light' | 'dark'） */
  static async saveTheme(ctx: common.UIAbilityContext, theme: string): Promise<void> {
    const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
    await prefs.put(KEY_THEME, theme);
    await prefs.flush();
  }

  /** 保存货币自定义汇率更新源 URL（设置页可改） */
  static async saveRateSource(ctx: common.UIAbilityContext, sourceUrl: string): Promise<void> {
    const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
    await prefs.put(KEY_RATE_SOURCE, sourceUrl);
    await prefs.flush();
  }

  /** 保存货币汇率在线刷新结果缓存（rates JSON + 更新时间） */
  static async saveRateCache(ctx: common.UIAbilityContext, ratesJson: string, updatedAt: string): Promise<void> {
    const prefs = await preferences.getPreferences(ctx, THEME_PREFS_NAME);
    await prefs.put(KEY_RATE_CACHE, ratesJson);
    await prefs.put(KEY_RATE_UPDATED, updatedAt);
    await prefs.flush();
  }

  /** 恢复上次所在页面：同步读 Preferences（aboutToAppear 阶段，先于首帧渲染）。
   *  仅读取模式 + 转换器类别 + 货币币种对；会话内容（输入/历史/记忆）不在范围内。
   *  一次性全部读出交调用方应用：enterMode 内部会触发持久化，必须先取值防止自覆盖。 */
  static restoreLastPage(ctx: common.UIAbilityContext): SavedPage {
    const prefs = preferences.getPreferencesSync(ctx, { name: THEME_PREFS_NAME });
    const saved = new SavedPage();
    saved.mode = prefs.getSync(KEY_LAST_MODE, '') as string;
    saved.unitCategory = prefs.getSync(KEY_LAST_UNIT_CATEGORY, '') as string;
    saved.currencyFrom = prefs.getSync(KEY_LAST_CURRENCY_FROM, '') as string;
    saved.currencyTo = prefs.getSync(KEY_LAST_CURRENCY_TO, '') as string;
    return saved;
  }

  /** 保存当前页面状态（模式/类别/币种对），供下次启动恢复。仅在导航与选择变更时调用。 */
  static persistUiState(ctx: common.UIAbilityContext, state: PersistedUiState): void {
    const prefs = preferences.getPreferencesSync(ctx, { name: THEME_PREFS_NAME });
    prefs.putSync(KEY_LAST_MODE, state.mode);
    prefs.putSync(KEY_LAST_UNIT_CATEGORY, state.unitCategory);
    prefs.putSync(KEY_LAST_CURRENCY_FROM, state.currencyFrom);
    prefs.putSync(KEY_LAST_CURRENCY_TO, state.currencyTo);
    prefs.flush();
  }
}
