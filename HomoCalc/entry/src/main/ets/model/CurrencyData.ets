export interface CurrencyInfo {
  code: string;        // ISO 4217 货币代码
  nameZh: string;      // 中文名
  nameEn: string;      // 英文名
  symbol: string;      // 符号
  country: string;     // 国家/地区（中文）
  countryEn: string;   // 国家/地区（英文）
  rateToUsd: number;   // 1 USD = X 该币种
}

export interface CurrencySnapshot {
  base: 'USD';
  updatedAt: string;   // ISO 8601 格式
  source: 'bundled' | 'online';
}

// 打包的汇率快照（快照日期：2026-11-13）
// 实际生产环境应从 API 动态获取
export const CURRENCY_SNAPSHOT: CurrencySnapshot = {
  base: 'USD',
  updatedAt: '2026-11-13T12:00:00Z',
  source: 'bundled'
};

// 主流货币列表（约 20 个），按国家/地区字母排序
export const CURRENCIES: CurrencyInfo[] = [
  { code: 'USD', nameZh: '美元', nameEn: 'US Dollar', symbol: '$', country: '美国', countryEn: 'United States', rateToUsd: 1.0 },
  { code: 'CNY', nameZh: '人民币', nameEn: 'Chinese Yuan', symbol: '¥', country: '中国', countryEn: 'China', rateToUsd: 7.24 },
  { code: 'EUR', nameZh: '欧元', nameEn: 'Euro', symbol: '€', country: '欧盟', countryEn: 'European Union', rateToUsd: 0.92 },
  { code: 'GBP', nameZh: '英镑', nameEn: 'British Pound', symbol: '£', country: '英国', countryEn: 'United Kingdom', rateToUsd: 0.79 },
  { code: 'JPY', nameZh: '日元', nameEn: 'Japanese Yen', symbol: '¥', country: '日本', countryEn: 'Japan', rateToUsd: 149.50 },
  { code: 'KRW', nameZh: '韩元', nameEn: 'South Korean Won', symbol: '₩', country: '韩国', countryEn: 'South Korea', rateToUsd: 1325.50 },
  { code: 'HKD', nameZh: '港币', nameEn: 'Hong Kong Dollar', symbol: 'HK$', country: '香港', countryEn: 'Hong Kong', rateToUsd: 7.82 },
  { code: 'TWD', nameZh: '新台币', nameEn: 'New Taiwan Dollar', symbol: 'NT$', country: '台湾', countryEn: 'Taiwan', rateToUsd: 32.15 },
  { code: 'SGD', nameZh: '新加坡元', nameEn: 'Singapore Dollar', symbol: 'S$', country: '新加坡', countryEn: 'Singapore', rateToUsd: 1.34 },
  { code: 'AUD', nameZh: '澳元', nameEn: 'Australian Dollar', symbol: 'A$', country: '澳大利亚', countryEn: 'Australia', rateToUsd: 1.53 },
  { code: 'CAD', nameZh: '加元', nameEn: 'Canadian Dollar', symbol: 'C$', country: '加拿大', countryEn: 'Canada', rateToUsd: 1.36 },
  { code: 'CHF', nameZh: '瑞士法郎', nameEn: 'Swiss Franc', symbol: 'Fr', country: '瑞士', countryEn: 'Switzerland', rateToUsd: 0.88 },
  { code: 'INR', nameZh: '印度卢比', nameEn: 'Indian Rupee', symbol: '₹', country: '印度', countryEn: 'India', rateToUsd: 83.20 },
  { code: 'RUB', nameZh: '俄罗斯卢布', nameEn: 'Russian Ruble', symbol: '₽', country: '俄罗斯', countryEn: 'Russia', rateToUsd: 92.50 },
  { code: 'BRL', nameZh: '巴西雷亚尔', nameEn: 'Brazilian Real', symbol: 'R$', country: '巴西', countryEn: 'Brazil', rateToUsd: 4.97 },
  { code: 'MXN', nameZh: '墨西哥比索', nameEn: 'Mexican Peso', symbol: 'Mex$', country: '墨西哥', countryEn: 'Mexico', rateToUsd: 17.25 },
  { code: 'THB', nameZh: '泰铢', nameEn: 'Thai Baht', symbol: '฿', country: '泰国', countryEn: 'Thailand', rateToUsd: 35.80 },
  { code: 'MYR', nameZh: '马来西亚林吉特', nameEn: 'Malaysian Ringgit', symbol: 'RM', country: '马来西亚', countryEn: 'Malaysia', rateToUsd: 4.72 },
  { code: 'IDR', nameZh: '印尼盾', nameEn: 'Indonesian Rupiah', symbol: 'Rp', country: '印度尼西亚', countryEn: 'Indonesia', rateToUsd: 15750 },
  { code: 'PHP', nameZh: '菲律宾比索', nameEn: 'Philippine Peso', symbol: '₱', country: '菲律宾', countryEn: 'Philippines', rateToUsd: 56.30 },
  { code: 'VND', nameZh: '越南盾', nameEn: 'Vietnamese Dong', symbol: '₫', country: '越南', countryEn: 'Vietnam', rateToUsd: 25400 },
  { code: 'NZD', nameZh: '新西兰元', nameEn: 'New Zealand Dollar', symbol: 'NZ$', country: '新西兰', countryEn: 'New Zealand', rateToUsd: 1.65 },
  { code: 'SEK', nameZh: '瑞典克朗', nameEn: 'Swedish Krona', symbol: 'kr', country: '瑞典', countryEn: 'Sweden', rateToUsd: 10.85 },
  { code: 'NOK', nameZh: '挪威克朗', nameEn: 'Norwegian Krone', symbol: 'kr', country: '挪威', countryEn: 'Norway', rateToUsd: 10.92 },
  { code: 'DKK', nameZh: '丹麦克朗', nameEn: 'Danish Krone', symbol: 'kr', country: '丹麦', countryEn: 'Denmark', rateToUsd: 6.87 },
  { code: 'PLN', nameZh: '波兰兹罗提', nameEn: 'Polish Zloty', symbol: 'zł', country: '波兰', countryEn: 'Poland', rateToUsd: 4.02 },
  { code: 'CZK', nameZh: '捷克克朗', nameEn: 'Czech Koruna', symbol: 'Kč', country: '捷克', countryEn: 'Czech Republic', rateToUsd: 22.85 },
  { code: 'HUF', nameZh: '匈牙利福林', nameEn: 'Hungarian Forint', symbol: 'Ft', country: '匈牙利', countryEn: 'Hungary', rateToUsd: 362 },
  { code: 'TRY', nameZh: '土耳其里拉', nameEn: 'Turkish Lira', symbol: '₺', country: '土耳其', countryEn: 'Turkey', rateToUsd: 34.20 },
  { code: 'ZAR', nameZh: '南非兰特', nameEn: 'South African Rand', symbol: 'R', country: '南非', countryEn: 'South Africa', rateToUsd: 18.45 },
  { code: 'AED', nameZh: '阿联酋迪拉姆', nameEn: 'UAE Dirham', symbol: 'د.إ', country: '阿联酋', countryEn: 'United Arab Emirates', rateToUsd: 3.67 },
  { code: 'SAR', nameZh: '沙特里亚尔', nameEn: 'Saudi Riyal', symbol: '﷼', country: '沙特阿拉伯', countryEn: 'Saudi Arabia', rateToUsd: 3.75 },
];

// 按 code 查找货币信息
export function findCurrencyByCode(code: string): CurrencyInfo | undefined {
  return CURRENCIES.find((c) => c.code === code);
}

// 按语言解析货币显示名（纯 TS，语言由视图层传入 'zh' | 'en'）
export function currencyDisplay(c: CurrencyInfo, lang: string): string {
  return lang === 'en' ? c.nameEn : c.nameZh;
}

// 获取货币显示标签（含货币代码，按语言解析）
export function getCurrencyLabel(currency: CurrencyInfo, lang: string): string {
  return `${currencyDisplay(currency, lang)} (${currency.code})`;
}
