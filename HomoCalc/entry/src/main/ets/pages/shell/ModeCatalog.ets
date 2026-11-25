import {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_DATE,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_SETTINGS
} from '../../model/ModeKeys';

// 页面层继续从目录取模式 key，避免各处再引一个 import 路径；定义在 model/ModeKeys.ets。
export {
  MODE_STANDARD,
  MODE_SCIENTIFIC,
  MODE_GRAPHING,
  MODE_PROGRAMMER,
  MODE_DATE,
  MODE_CONVERTER,
  MODE_CURRENCY,
  MODE_SETTINGS
};

/**
 * 模式目录：侧边栏导航的数据源。
 *
 * 新增一个模式只需要在这里加一条 ModeDescriptor，并在 Index 的
 * build() 里挂上对应视图组件；标题、图标、无障碍标签、是否带历史/记忆面板
 * 都由目录字段承载，不要再在 Index 里写按模式的标签 if 链。
 *
 * 本文件含 ArkUI 资源（$r），因此属于 pages 层，不能放进 model/ 单测目录；
 * 模式 key 常量在 model/ModeKeys.ets，控制器与快捷键路由直接引用。
 */

export interface ModeDescriptor {
  key: string;
  label: ResourceStr;
  a11yLabel: Resource;
  icon: Resource;
  /** 侧栏面板里的「历史记录」页签；对齐原版：程序员模式只有记忆，没有历史 */
  hasHistoryPane: boolean;
  /** 侧栏面板里的「记忆」页签 */
  hasMemoryPane: boolean;
}

/** 侧边栏「计算器」分组的可导航模式（不含转换器/货币/设置） */
export const MODE_DESCRIPTORS: ModeDescriptor[] = [
  { key: MODE_STANDARD, label: $r('app.string.mode_standard'), a11yLabel: $r('app.string.a11y_mode_standard'), icon: $r('sys.symbol.calculator'), hasHistoryPane: true, hasMemoryPane: true },
  { key: MODE_SCIENTIFIC, label: $r('app.string.mode_scientific'), a11yLabel: $r('app.string.a11y_mode_scientific'), icon: $r('sys.symbol.code_lab'), hasHistoryPane: true, hasMemoryPane: true },
  { key: MODE_GRAPHING, label: $r('app.string.mode_graphing'), a11yLabel: $r('app.string.a11y_mode_graphing'), icon: $r('sys.symbol.twist_transformation'), hasHistoryPane: false, hasMemoryPane: false },
  { key: MODE_PROGRAMMER, label: $r('app.string.mode_programmer'), a11yLabel: $r('app.string.a11y_mode_programmer'), icon: $r('sys.symbol.code_square'), hasHistoryPane: false, hasMemoryPane: true },
  { key: MODE_DATE, label: $r('app.string.mode_date'), a11yLabel: $r('app.string.a11y_mode_date'), icon: $r('sys.symbol.calendar'), hasHistoryPane: false, hasMemoryPane: false }
];

export const CURRENCY_DESCRIPTOR: ModeDescriptor = {
  key: MODE_CURRENCY,
  label: $r('app.string.mode_currency'),
  a11yLabel: $r('app.string.a11y_mode_currency'),
  icon: $r('sys.symbol.yuansign_arrow_2_circlepath'),
  hasHistoryPane: false,
  hasMemoryPane: false
};

export const SETTINGS_DESCRIPTOR: ModeDescriptor = {
  key: MODE_SETTINGS,
  label: $r('app.string.settings_title'),
  a11yLabel: $r('app.string.a11y_mode_settings'),
  icon: $r('sys.symbol.gearshape'),
  hasHistoryPane: false,
  hasMemoryPane: false
};

/** 启动恢复允许的页面：五个主模式 + 转换器 + 货币（设置页是临时覆盖层，不恢复） */
export function isRestorableMode(key: string): boolean {
  return MODE_DESCRIPTORS.some((mode: ModeDescriptor): boolean => mode.key === key)
    || key === MODE_CONVERTER || key === MODE_CURRENCY;
}

export function supportsHistoryPane(key: string): boolean {
  const mode: ModeDescriptor | undefined = MODE_DESCRIPTORS.find((item: ModeDescriptor): boolean => item.key === key);
  return mode !== undefined && mode.hasHistoryPane;
}

/** 该模式是否需要右侧停靠面板（历史或记忆任一存在） */
export function supportsSidePane(key: string): boolean {
  const mode: ModeDescriptor | undefined = MODE_DESCRIPTORS.find((item: ModeDescriptor): boolean => item.key === key);
  return mode !== undefined && (mode.hasHistoryPane || mode.hasMemoryPane);
}

/** 标题栏模式名：转换器按类别名显示（类别标签由调用方拼接），货币/设置用独立描述符 */
export function modeTitle(key: string): ResourceStr {
  if (key === MODE_CURRENCY) return CURRENCY_DESCRIPTOR.label;
  if (key === MODE_CONVERTER) return $r('app.string.mode_converter');
  const mode: ModeDescriptor | undefined = MODE_DESCRIPTORS.find((item: ModeDescriptor): boolean => item.key === key);
  return mode === undefined ? MODE_DESCRIPTORS[0].label : mode.label;
}
