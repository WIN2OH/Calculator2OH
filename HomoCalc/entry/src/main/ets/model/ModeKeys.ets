/**
 * 模式 key 常量：纯数据，供 model/ 下的控制器与快捷键路由使用，
 * 也被 pages/shell/ModeCatalog 复用。
 *
 * 单独成文件的原因：model/ 必须能在 Node 测试环境直接加载，
 * 而 ModeCatalog 持有 ArkUI 资源（$r），不能进 model 层。
 */
export const MODE_STANDARD: string = 'standard';
export const MODE_SCIENTIFIC: string = 'scientific';
export const MODE_GRAPHING: string = 'graphing';
export const MODE_PROGRAMMER: string = 'programmer';
export const MODE_DATE: string = 'date';
export const MODE_CONVERTER: string = 'converter';
export const MODE_CURRENCY: string = 'currency';
export const MODE_SETTINGS: string = 'settings';