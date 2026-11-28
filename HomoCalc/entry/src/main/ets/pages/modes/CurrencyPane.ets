import { common } from '@kit.AbilityKit';
import { CurrencyModeController } from '../../model/modes/CurrencyModeController';
import { CurrencyConverterView } from '../CurrencyConverterView';
import { UiStateStore } from '../shell/UiStateStore';
import { DEFAULT_RATE_SOURCE_URL, fetchRatesFrom } from '../../utils/CurrencyRateService';
import { resStr } from '../../utils/ResourceText';

/**
 * 货币模式面板（阶段 3C-2）：持有币种/输入/汇率行的渲染镜像，
 * 在线刷新与缓存写入也在这里（控制器负责换算与汇率行格式化）。
 * 币种变更通过 onPersistNeeded 通知 Index 持久化页面状态。
 */
@Component
export struct CurrencyPane {
  @Prop isDocked: boolean = false;
  /** 外部（快捷键）改动控制器后的重同步计数 */
  @Prop @Watch('onSyncTick') syncTick: number = 0;
  controller: CurrencyModeController = new CurrencyModeController();
  onPersistNeeded: () => void = () => {};

  private uiStateStore: UiStateStore = new UiStateStore();

  @State fromCurrencyCode: string = 'CNY';
  @State toCurrencyCode: string = 'USD';
  @State currencyInput: string = '0';
  @State currencyOutput: string = '0';
  /** 当前活跃输入侧（顶部/底部），点击数值切换，切模式回来仍保持 */
  @State currencyActiveSide: string = 'from';
  @State exchangeRateText: string = '';
  @State currencyUpdatedAt: string = '';
  @State isCurrencyOffline: boolean = true;
  @State isRateOld: boolean = false;
  @State showFromPicker: boolean = false;
  @State showToPicker: boolean = false;
  @State currencyRefreshing: boolean = false;

  aboutToAppear(): void {
    this.syncFromController();
  }

  private onSyncTick(): void {
    this.syncFromController();
  }

  private syncFromController(): void {
    const snapshot = this.controller.getSnapshot();
    this.fromCurrencyCode = snapshot.fromCurrency.code;
    this.toCurrencyCode = snapshot.toCurrency.code;
    this.currencyInput = snapshot.input;
    this.currencyOutput = snapshot.output;
    this.currencyActiveSide = snapshot.activeSide;
    this.exchangeRateText = this.controller.exchangeRateText();
    this.currencyUpdatedAt = this.controller.formattedTimestamp();
    this.isCurrencyOffline = snapshot.isOffline;
    this.isRateOld = this.controller.isRateOlderThanWeek();
  }

  private handleKey(label: string, kind: string): void {
    this.controller.handleKey(label, kind);
    this.syncFromController();
  }

  /** 拉取在线汇率（固定默认源），成功后应用、缓存并重算 */
  private async refreshRates(): Promise<void> {
    if (this.currencyRefreshing) {
      return;
    }
    this.currencyRefreshing = true;
    try {
      const result = await fetchRatesFrom(DEFAULT_RATE_SOURCE_URL);
      const mgr = getContext(this).resourceManager;
      if (result.ok && result.rates !== null) {
        this.controller.applyRates(result.rates, result.updatedAt);
        this.syncFromController();
        try {
          const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
          this.uiStateStore.saveRateCache(ctx, this.controller.exportRatesJson(), result.updatedAt);
        } catch (cacheErr) {
          console.error(`Failed to cache rates: ${cacheErr}`);
        }
        this.getUIContext().getPromptAction().showToast({
          message: resStr(mgr, $r('app.string.currency_refresh_ok'))
        });
      } else {
        this.getUIContext().getPromptAction().showToast({
          message: resStr(mgr, $r('app.string.currency_refresh_fail'))
        });
      }
    } finally {
      this.currencyRefreshing = false;
    }
  }

  build() {
    CurrencyConverterView({
      fromCurrencyCode: this.fromCurrencyCode,
      toCurrencyCode: this.toCurrencyCode,
      currencyInput: this.currencyInput,
      currencyOutput: this.currencyOutput,
      activeSide: this.currencyActiveSide,
      exchangeRateText: this.exchangeRateText,
      currencyUpdatedAt: this.currencyUpdatedAt,
      isCurrencyOffline: this.isCurrencyOffline,
      isRateOld: this.isRateOld,
      showFromPicker: this.showFromPicker,
      showToPicker: this.showToPicker,
      isDocked: this.isDocked,
      isRefreshing: this.currencyRefreshing,
      onRefreshRates: () => { this.refreshRates(); },
      onCurrencyKey: (label: string, kind: string) => this.handleKey(label, kind),
      onSetFromCurrency: (code: string) => {
        this.controller.selectFromCurrency(code);
        this.syncFromController();
        this.onPersistNeeded();
        this.showFromPicker = false;
      },
      onSetToCurrency: (code: string) => {
        this.controller.selectToCurrency(code);
        this.syncFromController();
        this.onPersistNeeded();
        this.showToPicker = false;
      },
      onToggleFromPicker: () => {
        this.showToPicker = false;
        this.showFromPicker = !this.showFromPicker;
      },
      onToggleToPicker: () => {
        this.showFromPicker = false;
        this.showToPicker = !this.showToPicker;
      },
      onCloseFromPicker: () => { this.showFromPicker = false; },
      onCloseToPicker: () => { this.showToPicker = false; },
      onToggleActiveSide: (side: string) => {
        this.controller.setActiveSide(side);
        this.syncFromController();
      }
    })
  }
}