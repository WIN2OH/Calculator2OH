/**
 * ResourceManager 字符串解析助手。
 *
 * 【坑】`getStringSync($r(...))`（Resource 对象路径）在本 SDK 上不按应用偏好语言
 * 匹配 qualifier，恒返回 base 资源（探针实测：cfg locale 已是 en_Latn_US 仍返回中文）；
 * 数字 id 路径 `getStringSync($r(...).id, ...args)` 才会按当前语言解析并格式化。
 * 所有需要"字符串"（拼接、引擎本地化、a11y 模板）的地方必须走本助手；
 * 直接渲染的 Text($r(...)) / accessibilityText($r(...)) 不受影响，无需包装。
 */

import resourceManager from '@ohos.resourceManager';

type ResArg = string | number;

export function resStr(mgr: resourceManager.ResourceManager, res: Resource,
  a1?: ResArg, a2?: ResArg, a3?: ResArg): string {
  if (a3 !== undefined) {
    return mgr.getStringSync(res.id, a1, a2, a3);
  }
  if (a2 !== undefined) {
    return mgr.getStringSync(res.id, a1, a2);
  }
  if (a1 !== undefined) {
    return mgr.getStringSync(res.id, a1);
  }
  return mgr.getStringSync(res.id);
}
