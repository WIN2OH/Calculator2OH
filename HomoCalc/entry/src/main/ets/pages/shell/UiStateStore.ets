import { common } from '@kit.AbilityKit';
import { AppPreferences, AppSettingsData, PersistedUiState, SavedPage } from '../AppPreferences';

/**
 * 页面级 UI 状态的持久化编排：主题、启动恢复、页面恢复、汇率缓存。
 *
 * Preferences 的键名与同步/异步细节留在 AppPreferences；这里只处理
 * 「读出来交给谁」以及恢复期间抑制写回的时序，Index 不再关心存储细节。
 * 恢复用回调注入，是因为应用恢复结果需要调用 Index.enterMode（页面动作），
 * store 不反向依赖页面。
 */
export class UiStateStore {
  /** 恢复期间抑制 persistPage，避免 enterMode 用默认值覆盖刚读取的存储 */
  private restoring: boolean = false;

  /** 读取主题（含旧值迁移）与汇率缓存原始值 */
  async loadSettings(ctx: common.UIAbilityContext): Promise<AppSettingsData> {
    return AppPreferences.loadSettings(ctx);
  }

  async saveTheme(ctx: common.UIAbilityContext, theme: string): Promise<void> {
    return AppPreferences.saveTheme(ctx, theme);
  }

  /** 保存货币汇率在线刷新结果缓存（rates JSON + 更新时间） */
  async saveRateCache(ctx: common.UIAbilityContext, ratesJson: string, updatedAt: string): Promise<void> {
    return AppPreferences.saveRateCache(ctx, ratesJson, updatedAt);
  }

  /**
   * 读取上次页面并在「恢复中」抑制下交给 apply 应用。
   * 一次性全部读出后再应用：apply 里的 enterMode 会触发持久化，
   * 必须先取值防止自覆盖。
   */
  restorePage(ctx: common.UIAbilityContext, apply: (saved: SavedPage) => void): void {
    const saved: SavedPage = AppPreferences.restoreLastPage(ctx);
    this.restoring = true;
    try {
      apply(saved);
    } finally {
      this.restoring = false;
    }
  }

  /** 保存当前页面状态（模式/类别/币种对），供下次启动恢复 */
  persistPage(ctx: common.UIAbilityContext, mode: string, unitCategory: string, currencyFrom: string, currencyTo: string): void {
    if (this.restoring) {
      return;
    }
    const state = new PersistedUiState();
    state.mode = mode;
    state.unitCategory = unitCategory;
    state.currencyFrom = currencyFrom;
    state.currencyTo = currencyTo;
    AppPreferences.persistUiState(ctx, state);
  }
}