/**
 * 数值文本规则（M0-7）。
 *
 * 统一复用 `Decimal` 的显示策略：按有效数字半进位舍入、去掉尾随零，
 * 量级 [-6, 15) 用定点、其余用科学计数法（阈值在 `Decimal.toDisplayString`）。
 *
 * 两种精度：
 *   - 精确值（计算器显示、未来的符号结果）用 15 位有效数字，与 CalculatorEngine 一致；
 *   - 采样/数值近似用 6 位有效数字，避免把 double 噪声当成精确值展示。
 */

import { Decimal } from '../Decimal';

/** 精确值的显示精度：与计算器主显示一致的 15 位有效数字 */
export const EXACT_SIGNIFICANT_DIGITS: number = 15;

/** 采样/数值近似的显示精度：6 位有效数字 */
export const APPROXIMATE_SIGNIFICANT_DIGITS: number = 6;

function formatDecimalValue(value: Decimal, significantDigits: number, scientific: boolean): string {
  if (value.isZero()) return '0';
  if (scientific) {
    return Decimal.roundTo(value, significantDigits).toExponentialString();
  }
  return value.toDisplayString(significantDigits);
}

/** 精确十进制 → 显示文本；scientific 为 true 时强制科学计数法（F-E 模式） */
export function formatExact(value: Decimal, scientific: boolean = false): string {
  return formatDecimalValue(value, EXACT_SIGNIFICANT_DIGITS, scientific);
}

/** 指定有效数字的数值格式化；NaN/±∞ 返回空串，由调用方决定占位文案 */
export function formatNumber(value: number, significantDigits: number): string {
  if (!isFinite(value)) return '';
  const exact: Decimal | null = Decimal.fromNumber(value);
  if (exact === null) return '';
  return formatDecimalValue(exact, significantDigits, false);
}

/** 采样/近似值 → 6 位有效数字文本；NaN/±∞ 返回空串 */
export function formatApproximate(value: number): string {
  return formatNumber(value, APPROXIMATE_SIGNIFICANT_DIGITS);
}
