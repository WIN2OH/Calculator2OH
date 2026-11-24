/**
 * 分析器共用的数值工具：根匹配容差、去重、排序。
 *
 * 有理函数分析（RationalAnalysis）与数值兜底增强（FallbackEnrichment）都需要
 * 「两个根是否是同一个点」的容差判断；放在这里避免两处各写一份。
 */

export const ROOT_MATCH_TOLERANCE: number = 1e-6;

/** 根列表中是否包含与 value 相同的点（相对容差） */
export function containsRoot(roots: number[], value: number): boolean {
  for (let i = 0; i < roots.length; i++) {
    const tolerance: number = ROOT_MATCH_TOLERANCE * Math.max(1, Math.abs(value));
    if (Math.abs(roots[i] - value) <= tolerance) {
      return true;
    }
  }
  return false;
}

/** 升序副本（不改动入参） */
export function sortRoots(roots: number[]): number[] {
  const sorted: number[] = roots.slice();
  sorted.sort((left: number, right: number) => left - right);
  return sorted;
}

/** 追加去重后的数值；0 归一化为 +0，避免 -0 与 0 被当成两个点 */
export function pushUniqueValue(values: number[], value: number): void {
  const normalized: number = value === 0 ? 0 : value;
  const tolerance: number = ROOT_MATCH_TOLERANCE * Math.max(1, Math.abs(normalized));
  for (let i = 0; i < values.length; i++) {
    if (Math.abs(values[i] - normalized) <= tolerance) {
      return;
    }
  }
  values.push(normalized);
}
