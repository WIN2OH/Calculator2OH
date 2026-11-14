import { groupDecimalDigits } from '../model/NumberDisplay';

@Component
export struct ProgrammerView {
  @Prop progDisplay: string = '0';
  @Prop progExpression: string = '';
  @Prop progRadix: number = 10;
  @Prop progBitWidth: number = 64;
  @Prop progHexEnabled: boolean = false;
  @Prop progBits: number[] = [];
  @Prop accentColor: Resource = $r('app.color.accent_color');
  onKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetRadix: (radix: number) => void = (_radix: number) => {};
  onSetBitWidth: (width: number) => void = (_width: number) => {};
  onToggleBit: (bitPos: number) => void = (_bitPos: number) => {};

  @Builder
  radixButton(label: string, radix: number) {
    Button(label)
      .fontSize(13)
      .fontColor(this.progRadix === radix ? '#FFFFFF' : '#333333')
      .fontWeight(this.progRadix === radix ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(this.progRadix === radix ? this.accentColor : $r('app.color.key_background'))
      .borderRadius(6)
      .layoutWeight(1)
      .height(34)
      .onClick(() => this.onSetRadix(radix))
      .accessibilityText('切换到' + label + '进制');
  }

  @Builder
  bitWidthButton(label: string, width: number) {
    Button(label)
      .fontSize(12)
      .fontColor(this.progBitWidth === width ? '#FFFFFF' : '#555555')
      .fontWeight(this.progBitWidth === width ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(this.progBitWidth === width ? this.accentColor : $r('app.color.function_background'))
      .borderRadius(6)
      .layoutWeight(1)
      .height(30)
      .onClick(() => this.onSetBitWidth(width))
      .accessibilityText('位宽' + width + '位');
  }

  @Builder
  bitFlipPanel() {
    Column({ space: 3 }) {
      ForEach(this.getBitFlipRows(), (row: number[], rowIndex: number) => {
        Row({ space: 2 }) {
          ForEach(row, (bitArrayIndex: number) => {
            Text(this.progBits[bitArrayIndex] === 1 ? '1' : '0')
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.progBits[bitArrayIndex] === 1 ? '#FFFFFF' : '#999999')
              .textAlign(TextAlign.Center)
              .width(26)
              .height(22)
              .borderRadius(3)
              .backgroundColor(this.progBits[bitArrayIndex] === 1 ? this.accentColor : '#EEEEEE')
              .onClick(() => {
                const bitPos: number = this.progBitWidth - 1 - bitArrayIndex;
                this.onToggleBit(bitPos);
              })
              .accessibilityText('第' + (this.progBitWidth - bitArrayIndex) + '位，当前' + (this.progBits[bitArrayIndex] === 1 ? '1' : '0'));
          }, (bitArrayIndex: number) => 'bit' + bitArrayIndex.toString());
        }
        .width('100%')
        .justifyContent(FlexAlign.Center);
      }, (row: number[], rowIndex: number) => 'bitrow' + rowIndex.toString());
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 2, bottom: 2 });
  }

  private getBitFlipRows(): number[][] {
    const rows: number[][] = [];
    const rowCount: number = this.progBitWidth / 8;
    for (let r = 0; r < rowCount; r++) {
      const row: number[] = [];
      const start: number = r * 8;
      for (let i = start; i < start + 8; i++) {
        row.push(i);
      }
      rows.push(row);
    }
    return rows;
  }

  @Builder
  programmerKey(label: string, kind: string) {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 22 : (kind === 'bitwise' ? 13 : 18))
      .labelStyle({
        maxLines: 1,
        minFontSize: 11,
        maxFontSize: kind === 'equals' ? 22 : (kind === 'bitwise' ? 13 : 18),
        overflow: TextOverflow.Clip
      })
      .fontColor(
        (kind === 'number' && !this.isHexDigitEnabled(label)) ? '#BBBBBB' :
        kind === 'equals' ? '#FFFFFF' : '#1A1A1A'
      )
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(
        (kind === 'number' && !this.isHexDigitEnabled(label)) ? '#F0F0F0' :
        kind === 'equals' ? this.accentColor :
        kind === 'operator' ? $r('app.color.function_background') :
        kind === 'bitwise' ? '#D6E8FA' : $r('app.color.key_background')
      )
      .borderRadius(5)
      .height('100%')
      .enabled(this.isHexDigitEnabled(label))
      .onClick(() => this.onKey(label, kind))
      .accessibilityText(label);
  }

  private isHexDigitEnabled(label: string): boolean {
    if (label === 'A' || label === 'B' || label === 'C' || label === 'D' || label === 'E' || label === 'F') {
      return this.progHexEnabled;
    }
    return true;
  }

  build() {
    Column({ space: 6 }) {
      Row({ space: 4 }) {
        this.radixButton('HEX', 16);
        this.radixButton('DEC', 10);
        this.radixButton('OCT', 8);
        this.radixButton('BIN', 2);
      }
      .width('100%')
      .padding({ left: 12, right: 12 });

      Row({ space: 4 }) {
        this.bitWidthButton('QWORD', 64);
        this.bitWidthButton('DWORD', 32);
        this.bitWidthButton('WORD', 16);
        this.bitWidthButton('BYTE', 8);
      }
      .width('100%')
      .padding({ left: 12, right: 12 });

      Column() {
        Text(this.progExpression)
          .fontSize(14)
          .fontColor($r('app.color.muted_text'))
          .textAlign(TextAlign.End)
          .width('100%')
          .height(20);
        Text(this.progRadix === 10 ? groupDecimalDigits(this.progDisplay) : this.progDisplay)
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .height(48);
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 2, bottom: 2 });

      this.bitFlipPanel();

      Column({ space: 4 }) {
        Row({ space: 4 }) {
          this.programmerKey('And', 'bitwise');
          this.programmerKey('Or', 'bitwise');
          this.programmerKey('Xor', 'bitwise');
          this.programmerKey('Not', 'bitwise');
          this.programmerKey('Nand', 'bitwise');
          this.programmerKey('Nor', 'bitwise');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('Rol', 'bitwise');
          this.programmerKey('Ror', 'bitwise');
          this.programmerKey('Lsh', 'bitwise');
          this.programmerKey('Rsh', 'bitwise');
          this.programmerKey('CE', 'operator');
          this.programmerKey('C', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('A', 'number');
          this.programmerKey('B', 'number');
          this.programmerKey('(', 'operator');
          this.programmerKey(')', 'operator');
          this.programmerKey('mod', 'operator');
          this.programmerKey('⌫', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('C', 'number');
          this.programmerKey('D', 'number');
          this.programmerKey('7', 'number');
          this.programmerKey('8', 'number');
          this.programmerKey('9', 'number');
          this.programmerKey('÷', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('E', 'number');
          this.programmerKey('F', 'number');
          this.programmerKey('4', 'number');
          this.programmerKey('5', 'number');
          this.programmerKey('6', 'number');
          this.programmerKey('×', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          this.programmerKey('1', 'number');
          this.programmerKey('2', 'number');
          this.programmerKey('3', 'number');
          this.programmerKey('±', 'operator');
          this.programmerKey('.', 'operator');
          this.programmerKey('−', 'operator');
        }
        .layoutWeight(1)
        .width('100%');

        Row({ space: 4 }) {
          Button('0')
            .fontSize(20)
            .fontColor($r('app.color.primary_text'))
            .fontWeight(FontWeight.Medium)
            .backgroundColor($r('app.color.key_background'))
            .borderRadius(5)
            .layoutWeight(2)
            .height('100%')
            .onClick(() => this.onKey('0', 'number'));
          this.programmerKey('+', 'operator');
          this.programmerKey('=', 'equals');
        }
        .layoutWeight(1)
        .width('100%');
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 8 });
    }
    .width('100%')
    .layoutWeight(1);
  }
}