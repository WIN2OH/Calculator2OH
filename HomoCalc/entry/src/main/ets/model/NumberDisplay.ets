// Formats only a complete decimal number for presentation; the engine retains the original text.
export function groupDecimalDigits(value: string): string {
  const decimalNumber: RegExp = /^([+-]?)(\d+)(\.\d*)?([eE][+-]?\d+)?$/;
  const match: RegExpMatchArray | null = value.match(decimalNumber);
  if (match === null) return value;

  const digits: string = match[2];
  let grouped: string = '';
  for (let index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 === 0) grouped += ',';
    grouped += digits.charAt(index);
  }
  return match[1] + grouped + (match[3] || '') + (match[4] || '');
}

// 按固定宽度从右向左为整数字符串插入分隔符：程序员模式 HEX/BIN 每 4 位、OCT 每 3 位用空格
export function groupRadixDigits(value: string, size: number, separator: string): string {
  const radixNumber: RegExp = /^([+-]?)([0-9A-Za-z]+)$/;
  const match: RegExpMatchArray | null = value.match(radixNumber);
  if (match === null) return value;

  const digits: string = match[2];
  let grouped: string = '';
  for (let index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % size === 0) grouped += separator;
    grouped += digits.charAt(index);
  }
  return match[1] + grouped;
}
