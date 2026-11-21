export interface CurrencyInfo {
  code: string;        // ISO 4217 货币代码
  nameZh: string;      // 中文名
  nameEn: string;      // 英文名
  nameJa: string;      // 日文名
  nameKo: string;      // 韩文名
  nameFr: string;      // 法文名
  nameDe: string;      // 德文名
  nameEs: string;      // 西班牙文名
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

// 主流货币列表（32 个），按国家/地区字母排序。
// 币种名七语表：界面支持 zh/en/ja/ko/fr/de/es，与 resources qualifier 一一对应；
// 汇率源（open.er-api.com 等）只提供 code→rate，无名称数据，故名称内置。
export const CURRENCIES: CurrencyInfo[] = [
  { code: 'USD', nameZh: '美元', nameEn: 'US Dollar', nameJa: '米ドル', nameKo: '미국 달러', nameFr: 'Dollar américain', nameDe: 'US-Dollar', nameEs: 'Dólar estadounidense', symbol: '$', country: '美国', countryEn: 'United States', rateToUsd: 1.0 },
  { code: 'CNY', nameZh: '人民币', nameEn: 'Chinese Yuan', nameJa: '人民元', nameKo: '중국 위안', nameFr: 'Yuan chinois', nameDe: 'Chinesischer Yuan', nameEs: 'Yuan chino', symbol: '¥', country: '中国', countryEn: 'China', rateToUsd: 7.24 },
  { code: 'EUR', nameZh: '欧元', nameEn: 'Euro', nameJa: 'ユーロ', nameKo: '유로', nameFr: 'Euro', nameDe: 'Euro', nameEs: 'Euro', symbol: '€', country: '欧盟', countryEn: 'European Union', rateToUsd: 0.92 },
  { code: 'GBP', nameZh: '英镑', nameEn: 'British Pound', nameJa: '英ポンド', nameKo: '영국 파운드', nameFr: 'Livre sterling', nameDe: 'Britisches Pfund', nameEs: 'Libra esterlina', symbol: '£', country: '英国', countryEn: 'United Kingdom', rateToUsd: 0.79 },
  { code: 'JPY', nameZh: '日元', nameEn: 'Japanese Yen', nameJa: '日本円', nameKo: '일본 엔', nameFr: 'Yen japonais', nameDe: 'Japanischer Yen', nameEs: 'Yen japonés', symbol: '¥', country: '日本', countryEn: 'Japan', rateToUsd: 149.50 },
  { code: 'KRW', nameZh: '韩元', nameEn: 'South Korean Won', nameJa: '韓国ウォン', nameKo: '대한민국 원', nameFr: 'Won sud-coréen', nameDe: 'Südkoreanischer Won', nameEs: 'Won surcoreano', symbol: '₩', country: '韩国', countryEn: 'South Korea', rateToUsd: 1325.50 },
  { code: 'HKD', nameZh: '港币', nameEn: 'Hong Kong Dollar', nameJa: '香港ドル', nameKo: '홍콩 달러', nameFr: 'Dollar de Hong Kong', nameDe: 'Hongkong-Dollar', nameEs: 'Dólar de Hong Kong', symbol: 'HK$', country: '香港', countryEn: 'Hong Kong', rateToUsd: 7.82 },
  { code: 'TWD', nameZh: '新台币', nameEn: 'New Taiwan Dollar', nameJa: '新台湾ドル', nameKo: '대만 달러', nameFr: 'Dollar taïwanais', nameDe: 'Taiwan-Dollar', nameEs: 'Dólar taiwanés', symbol: 'NT$', country: '台湾', countryEn: 'Taiwan', rateToUsd: 32.15 },
  { code: 'SGD', nameZh: '新加坡元', nameEn: 'Singapore Dollar', nameJa: 'シンガポールドル', nameKo: '싱가포르 달러', nameFr: 'Dollar de Singapour', nameDe: 'Singapur-Dollar', nameEs: 'Dólar de Singapur', symbol: 'S$', country: '新加坡', countryEn: 'Singapore', rateToUsd: 1.34 },
  { code: 'AUD', nameZh: '澳元', nameEn: 'Australian Dollar', nameJa: 'オーストラリアドル', nameKo: '오스트레일리아 달러', nameFr: 'Dollar australien', nameDe: 'Australischer Dollar', nameEs: 'Dólar australiano', symbol: 'A$', country: '澳大利亚', countryEn: 'Australia', rateToUsd: 1.53 },
  { code: 'CAD', nameZh: '加元', nameEn: 'Canadian Dollar', nameJa: 'カナダドル', nameKo: '캐나다 달러', nameFr: 'Dollar canadien', nameDe: 'Kanadischer Dollar', nameEs: 'Dólar canadiense', symbol: 'C$', country: '加拿大', countryEn: 'Canada', rateToUsd: 1.36 },
  { code: 'CHF', nameZh: '瑞士法郎', nameEn: 'Swiss Franc', nameJa: 'スイスフラン', nameKo: '스위스 프랑', nameFr: 'Franc suisse', nameDe: 'Schweizer Franken', nameEs: 'Franco suizo', symbol: 'Fr', country: '瑞士', countryEn: 'Switzerland', rateToUsd: 0.88 },
  { code: 'INR', nameZh: '印度卢比', nameEn: 'Indian Rupee', nameJa: 'インドルピー', nameKo: '인도 루피', nameFr: 'Roupie indienne', nameDe: 'Indische Rupie', nameEs: 'Rupia india', symbol: '₹', country: '印度', countryEn: 'India', rateToUsd: 83.20 },
  { code: 'RUB', nameZh: '俄罗斯卢布', nameEn: 'Russian Ruble', nameJa: 'ロシアルーブル', nameKo: '러시아 루블', nameFr: 'Rouble russe', nameDe: 'Russischer Rubel', nameEs: 'Rublo ruso', symbol: '₽', country: '俄罗斯', countryEn: 'Russia', rateToUsd: 92.50 },
  { code: 'BRL', nameZh: '巴西雷亚尔', nameEn: 'Brazilian Real', nameJa: 'ブラジルレアル', nameKo: '브라질 헤알', nameFr: 'Réal brésilien', nameDe: 'Brasilianischer Real', nameEs: 'Real brasileño', symbol: 'R$', country: '巴西', countryEn: 'Brazil', rateToUsd: 4.97 },
  { code: 'MXN', nameZh: '墨西哥比索', nameEn: 'Mexican Peso', nameJa: 'メキシコペソ', nameKo: '멕시코 페소', nameFr: 'Peso mexicain', nameDe: 'Mexikanischer Peso', nameEs: 'Peso mexicano', symbol: 'Mex$', country: '墨西哥', countryEn: 'Mexico', rateToUsd: 17.25 },
  { code: 'THB', nameZh: '泰铢', nameEn: 'Thai Baht', nameJa: 'タイバーツ', nameKo: '태국 바트', nameFr: 'Baht thaïlandais', nameDe: 'Thailändischer Baht', nameEs: 'Baht tailandés', symbol: '฿', country: '泰国', countryEn: 'Thailand', rateToUsd: 35.80 },
  { code: 'MYR', nameZh: '马来西亚林吉特', nameEn: 'Malaysian Ringgit', nameJa: 'マレーシアリンギット', nameKo: '말레이시아 링깃', nameFr: 'Ringgit malaisien', nameDe: 'Malaysischer Ringgit', nameEs: 'Ringgit malayo', symbol: 'RM', country: '马来西亚', countryEn: 'Malaysia', rateToUsd: 4.72 },
  { code: 'IDR', nameZh: '印尼盾', nameEn: 'Indonesian Rupiah', nameJa: 'インドネシアルピア', nameKo: '인도네시아 루피아', nameFr: 'Roupie indonésienne', nameDe: 'Indonesische Rupie', nameEs: 'Rupia indonesia', symbol: 'Rp', country: '印度尼西亚', countryEn: 'Indonesia', rateToUsd: 15750 },
  { code: 'PHP', nameZh: '菲律宾比索', nameEn: 'Philippine Peso', nameJa: 'フィリピンペソ', nameKo: '필리핀 페소', nameFr: 'Peso philippin', nameDe: 'Philippinischer Peso', nameEs: 'Peso filipino', symbol: '₱', country: '菲律宾', countryEn: 'Philippines', rateToUsd: 56.30 },
  { code: 'VND', nameZh: '越南盾', nameEn: 'Vietnamese Dong', nameJa: 'ベトナムドン', nameKo: '베트남 동', nameFr: 'Dong vietnamien', nameDe: 'Vietnamesischer Dong', nameEs: 'Dong vietnamita', symbol: '₫', country: '越南', countryEn: 'Vietnam', rateToUsd: 25400 },
  { code: 'NZD', nameZh: '新西兰元', nameEn: 'New Zealand Dollar', nameJa: 'ニュージーランドドル', nameKo: '뉴질랜드 달러', nameFr: 'Dollar néo-zélandais', nameDe: 'Neuseeland-Dollar', nameEs: 'Dólar neozelandés', symbol: 'NZ$', country: '新西兰', countryEn: 'New Zealand', rateToUsd: 1.65 },
  { code: 'SEK', nameZh: '瑞典克朗', nameEn: 'Swedish Krona', nameJa: 'スウェーデンクローナ', nameKo: '스웨덴 크로나', nameFr: 'Couronne suédoise', nameDe: 'Schwedische Krone', nameEs: 'Corona sueca', symbol: 'kr', country: '瑞典', countryEn: 'Sweden', rateToUsd: 10.85 },
  { code: 'NOK', nameZh: '挪威克朗', nameEn: 'Norwegian Krone', nameJa: 'ノルウェークローネ', nameKo: '노르웨이 크로네', nameFr: 'Couronne norvégienne', nameDe: 'Norwegische Krone', nameEs: 'Corona noruega', symbol: 'kr', country: '挪威', countryEn: 'Norway', rateToUsd: 10.92 },
  { code: 'DKK', nameZh: '丹麦克朗', nameEn: 'Danish Krone', nameJa: 'デンマーククローネ', nameKo: '덴마크 크로네', nameFr: 'Couronne danoise', nameDe: 'Dänische Krone', nameEs: 'Corona danesa', symbol: 'kr', country: '丹麦', countryEn: 'Denmark', rateToUsd: 6.87 },
  { code: 'PLN', nameZh: '波兰兹罗提', nameEn: 'Polish Zloty', nameJa: 'ポーランドズロチ', nameKo: '폴란드 즈워티', nameFr: 'Zloty polonais', nameDe: 'Polnischer Zloty', nameEs: 'Zloty polaco', symbol: 'zł', country: '波兰', countryEn: 'Poland', rateToUsd: 4.02 },
  { code: 'CZK', nameZh: '捷克克朗', nameEn: 'Czech Koruna', nameJa: 'チェココルナ', nameKo: '체코 코루나', nameFr: 'Couronne tchèque', nameDe: 'Tschechische Krone', nameEs: 'Corona checa', symbol: 'Kč', country: '捷克', countryEn: 'Czech Republic', rateToUsd: 22.85 },
  { code: 'HUF', nameZh: '匈牙利福林', nameEn: 'Hungarian Forint', nameJa: 'ハンガリーフォリント', nameKo: '헝가리 포린트', nameFr: 'Forint hongrois', nameDe: 'Ungarischer Forint', nameEs: 'Florín húngaro', symbol: 'Ft', country: '匈牙利', countryEn: 'Hungary', rateToUsd: 362 },
  { code: 'TRY', nameZh: '土耳其里拉', nameEn: 'Turkish Lira', nameJa: 'トルコリラ', nameKo: '터키 리라', nameFr: 'Livre turque', nameDe: 'Türkische Lira', nameEs: 'Lira turca', symbol: '₺', country: '土耳其', countryEn: 'Turkey', rateToUsd: 34.20 },
  { code: 'ZAR', nameZh: '南非兰特', nameEn: 'South African Rand', nameJa: '南アフリカランド', nameKo: '남아프리카 랜드', nameFr: 'Rand sud-africain', nameDe: 'Südafrikanischer Rand', nameEs: 'Rand sudafricano', symbol: 'R', country: '南非', countryEn: 'South Africa', rateToUsd: 18.45 },
  { code: 'AED', nameZh: '阿联酋迪拉姆', nameEn: 'UAE Dirham', nameJa: 'UAEディルハム', nameKo: '아랍에미리트 디르함', nameFr: 'Dirham des Émirats arabes unis', nameDe: 'VAE-Dirham', nameEs: 'Dirham de los Emiratos Árabes Unidos', symbol: 'د.إ', country: '阿联酋', countryEn: 'United Arab Emirates', rateToUsd: 3.67 },
  { code: 'SAR', nameZh: '沙特里亚尔', nameEn: 'Saudi Riyal', nameJa: 'サウジアラビアリヤル', nameKo: '사우디아라비아 리얄', nameFr: 'Riyal saoudien', nameDe: 'Saudi-Riyal', nameEs: 'Riyal saudí', symbol: '﷼', country: '沙特阿拉伯', countryEn: 'Saudi Arabia', rateToUsd: 3.75 },
];

// 按 code 查找货币信息
export function findCurrencyByCode(code: string): CurrencyInfo | undefined {
  return CURRENCIES.find((c) => c.code === code);
}

// 按语言解析货币显示名（纯 TS，语言由视图层传入具体语言 key；未覆盖语言回退英文）
export function currencyDisplay(c: CurrencyInfo, lang: string): string {
  switch (lang) {
    case 'zh':
      return c.nameZh;
    case 'ja':
      return c.nameJa;
    case 'ko':
      return c.nameKo;
    case 'fr':
      return c.nameFr;
    case 'de':
      return c.nameDe;
    case 'es':
      return c.nameEs;
    default:
      return c.nameEn;
  }
}

// 获取货币显示标签（含货币代码，按语言解析）
export function getCurrencyLabel(currency: CurrencyInfo, lang: string): string {
  return `${currencyDisplay(currency, lang)} (${currency.code})`;
}
