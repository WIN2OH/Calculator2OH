import { http } from '@kit.NetworkKit';
import { CURRENCIES, CurrencyInfo } from '../model/CurrencyData';

/**
 * 货币汇率在线获取服务。
 * 支持自定义源：返回 JSON 须为 USD 基准的 code→汇率映射，
 * 兼容 { rates: { USD: 1, CNY: 7.2, ... } }（er-api 等）与根对象两种形态。
 */

export const DEFAULT_RATE_SOURCE_URL: string = 'https://open.er-api.com/v6/latest/USD';

export interface FetchRatesResult {
  ok: boolean;
  rates: Map<string, number> | null;
  updatedAt: string;
  error: string;
}

export async function fetchRatesFrom(url: string): Promise<FetchRatesResult> {
  const fail = (error: string): FetchRatesResult => {
    return { ok: false, rates: null, updatedAt: '', error: error };
  };
  const client = http.createHttp();
  try {
    const resp = await client.request(url, {
      method: http.RequestMethod.GET,
      connectTimeout: 10000,
      readTimeout: 10000,
      header: { 'Accept': 'application/json' }
    });
    if (resp.responseCode !== 200) {
      return fail(`HTTP ${resp.responseCode}`);
    }
    let json: Record<string, Object> = {};
    try {
      json = JSON.parse(resp.result as string) as Record<string, Object>;
    } catch (parseErr) {
      return fail('invalid JSON');
    }
    let table: Record<string, Object> | null = null;
    if (json['rates'] !== undefined && typeof json['rates'] === 'object') {
      table = json['rates'] as Record<string, Object>;
    } else if (json['USD'] !== undefined) {
      table = json;
    }
    if (table === null || table['USD'] === undefined) {
      return fail('unsupported format: missing USD rate');
    }
    const rates = new Map<string, number>();
    CURRENCIES.forEach((c: CurrencyInfo) => {
      const v = Number(table![c.code]);
      if (isFinite(v) && v > 0) {
        rates.set(c.code, v);
      }
    });
    if (!rates.has('USD')) {
      return fail('no usable rates');
    }
    let updatedAt = new Date().toISOString();
    const remoteTime = json['time_last_update_utc'];
    if (typeof remoteTime === 'string') {
      const parsed = new Date(remoteTime);
      if (!isNaN(parsed.getTime())) {
        updatedAt = parsed.toISOString();
      }
    }
    return { ok: true, rates: rates, updatedAt: updatedAt, error: '' };
  } catch (err) {
    return fail(String(err));
  } finally {
    client.destroy();
  }
}
