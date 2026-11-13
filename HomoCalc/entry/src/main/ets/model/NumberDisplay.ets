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
