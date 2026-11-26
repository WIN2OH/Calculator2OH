import { TIPS_NO_ARROW } from '../utils/Tips';
import { groupDecimalDigits, groupRadixDigits } from '../model/NumberDisplay';
import { resStr } from '../utils/ResourceText';
import { HistorySheetContent } from './HistoryPanel';
import { HistoryEntry } from '../model/HistoryEntry';
import { MEMORY_ACCESSIBILITY, programmerKeyAccessibilityLabel } from './A11yLabels';

@Component
export struct ProgrammerView {
  @Prop progDisplay: string = '0';
  @Prop progExpression: string = '';
  @Prop progRadix: number = 10;
  @Prop progBitWidth: number = 64;
  @Prop progHexEnabled: boolean = false;
  @Prop progBits: number[] = [];
  @Prop progHexValue: string = '0';
  @Prop progDecValue: string = '0';
  @Prop progOctValue: string = '0';
  @Prop progBinValue: string = '0';
  @Prop progHistory: HistoryEntry[] = [];
  @Prop progMemoryStack: string[] = [];
  @Prop hasMemory: boolean = false;
  @Prop isDocked: boolean = false;
  @Prop accentColor: Resource = $r('app.color.accent_color');
  @Link isHistorySheetOpen: boolean;
  @Link sidePaneTab: string;
  onKey: (label: string, kind: string) => void = (_label: string, _kind: string) => {};
  onSetRadix: (radix: number) => void = (_radix: number) => {};
  onSetBitWidth: (width: number) => void = (_width: number) => {};
  onToggleBit: (bitPos: number) => void = (_bitPos: number) => {};
  onMemoryClear: () => void = () => {};
  onMemoryRecall: () => void = () => {};
  onMemoryAdd: () => void = () => {};
  onMemorySubtract: () => void = () => {};
  onMemoryStore: () => void = () => {};
  onOpenMemoryPanel: () => void = () => {};
  onRestoreHistory: (index: number) => void = (_index: number) => {};
  onClearHistory: () => void = () => {};
  onClearMemory: () => void = () => {};
  @State showBitGrid: boolean = false;
  @State showBitwiseFlyout: boolean = false;
  @State showShiftFlyout: boolean = false;
  // 位位移模式（对齐 Windows 选择器）：arithmetic 算术移位 / logical 逻辑移位 / rotate 旋转循环移位 / rotateCarry 带进位旋转循环移位
  @State shiftMode: string = 'arithmetic';
  @State WORDChangeOnHover: boolean = false;

  private bitWidthLabel(): string {
    if (this.progBitWidth === 64) return 'QWORD';
    if (this.progBitWidth === 32) return 'DWORD';
    if (this.progBitWidth === 16) return 'WORD';
    return 'BYTE';
  }

  private baseValue(label: string): string {
    if (label === 'HEX') return groupRadixDigits(this.progHexValue, 4, ' ');
    if (label === 'DEC') return groupDecimalDigits(this.progDecValue);
    if (label === 'OCT') return groupRadixDigits(this.progOctValue, 3, ' ');
    return groupRadixDigits(this.progBinValue, 4, ' ');
  }

  /** 主显示按当前进制分组：DEC 逗号每 3 位，HEX/BIN 空格每 4 位，OCT 空格每 3 位 */
  private formattedMainDisplay(): string {
    if (this.progRadix === 10) return groupDecimalDigits(this.progDisplay);
    if (this.progRadix === 16) return groupRadixDigits(this.progDisplay, 4, ' ');
    if (this.progRadix === 8) return groupRadixDigits(this.progDisplay, 3, ' ');
    if (this.progRadix === 2) return groupRadixDigits(this.progDisplay, 4, ' ');
    return this.progDisplay;
  }

  /** 值在 builder 内部读取（this.progXxxValue），避免 @Builder 按值传参导致不刷新 */
  @Builder
  baseRow(label: string, radix: number) {
    Row({ space: 10 }) {
      Column()
        .width(3)
        .height(18)
        .borderRadius(2)
        .backgroundColor(this.progRadix === radix ? this.accentColor : Color.Transparent);
      Text(label)
        .fontSize(13)
        .fontColor($r('app.color.muted_text'))
        .width(46);
      Text(this.baseValue(label))
        .fontSize(15)
        .fontColor($r('app.color.primary_text'))
        .layoutWeight(1)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis });
    }
    .width('100%')
    .padding({ left: 14, right: 14 })
    .onClick(() => this.onSetRadix(radix))
    .accessibilityText($r('app.string.prog_a11y_base', label, this.baseValue(label)));
  }

  @Builder
  viewToggleIcon(icon: Resource, label: Resource, isGridIcon: boolean, tooltip: Resource, onSelect: () => void) {
    Column({ space: 3 }) {
      SymbolGlyph(icon)
        .fontSize(18)
        .fontColor([(isGridIcon === this.showBitGrid) ? $r('app.color.primary_text') : $r('app.color.muted_text')]);
      Divider()
        .color((isGridIcon === this.showBitGrid) ? this.accentColor : Color.Transparent)
        .strokeWidth(2)
        .width(16);
    }
    .width(40)
    .onClick(() => onSelect())
    .bindTips(tooltip, TIPS_NO_ARROW)
    .accessibilityText(label);
  }

  /** 弹层标题稳定 key → 本地化标签：'bitwise' 按位 / 'shift' 位移位 */
  private flyoutTitleLabel(title: string): ResourceStr {
    return title === 'bitwise' ? $r('app.string.prog_flyout_bitwise') : $r('app.string.prog_flyout_shift');
  }

  @Builder
  flyoutHeader(title: string, builder: () => void) {
    Row({ space: 6 }) {
      Text(this.flyoutTitleLabel(title))
        .fontSize(15)
        .fontColor($r('app.color.secondary_text'));
      SymbolGlyph($r('sys.symbol.chevron_down'))
        .fontSize(12)
        .fontColor([$r('app.color.muted_text')]);
    }
    .onClick(() => {
      if (title === 'bitwise') {
        this.showBitwiseFlyout = !this.showBitwiseFlyout;
        this.showShiftFlyout = false;
      } else {
        this.showShiftFlyout = !this.showShiftFlyout;
        this.showBitwiseFlyout = false;
      }
    })
    .bindPopup(title === 'bitwise' ? this.showBitwiseFlyout : this.showShiftFlyout, {
      builder: builder,
      placement: Placement.Bottom,
      autoCancel: true,
      popupColor: $r('app.color.popup_background'),
      enableArrow: false,
      radius: 8,
      backgroundBlurStyle: BlurStyle.BACKGROUND_REGULAR
    });
  }

  @Builder
  bitwiseFlyoutContent() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        this.flyoutKey('And', 'bitwise');
        this.flyoutKey('Or', 'bitwise');
        this.flyoutKey('Xor', 'bitwise');
      }
      .layoutWeight(1)
      .width('100%');
      Row({ space: 6 }) {
        this.flyoutKey('Not', 'bitwise');
        this.flyoutKey('Nand', 'bitwise');
        this.flyoutKey('Nor', 'bitwise');
      }
      .layoutWeight(1)
      .width('100%');
    }
    .padding(8)
    .width(240)
    .height(96);
  }

  @Builder
  shiftFlyoutContent() {
    Column({ space: 2 }) {
      this.shiftModeItem('arithmetic');
      this.shiftModeItem('logical');
      this.shiftModeItem('rotate');
      this.shiftModeItem('rotateCarry');
    }
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .width(204)
  }

  /** 位位移模式稳定 key → 本地化显示标签 */
  private shiftModeLabel(mode: string): Resource {
    if (mode === 'logical') return $r('app.string.prog_shift_logical');
    if (mode === 'rotate') return $r('app.string.prog_shift_rotate');
    if (mode === 'rotateCarry') return $r('app.string.prog_shift_rotate_carry');
    return $r('app.string.prog_shift_arithmetic');
  }

  /** 位位移模式项 a11y 文案：显示标签按当前语言解析，选中时追加 prog_a11y_selected 后缀 */
  private shiftModeA11y(mode: string): string {
    const resourceMgr = getContext(this).resourceManager;
    const label: string = resStr(resourceMgr, this.shiftModeLabel(mode));
    return this.shiftMode === mode ?
      label + resStr(resourceMgr, $r('app.string.prog_a11y_selected')) : label;
  }

  /** 位位移模式项：Radio 圆点指示选中态，选择后关闭弹层并切换键盘移位键 */
  @Builder
  shiftModeItem(mode: string) {
    Row({ space: 10 }) {
      Radio({ value: mode, group: 'progShiftMode', indicatorType: RadioIndicatorType.DOT })
        .checked(this.shiftMode === mode)
        .onChange((isChecked: boolean) => {
          if (isChecked) {
            this.shiftMode = mode;
            this.showShiftFlyout = false;
          }
        })
      Text(this.shiftModeLabel(mode))
        .fontSize(14)
        .fontColor($r('app.color.primary_text'))
        .maxLines(1);
    }
    .width('100%')
    .height(36)
    .onClick(() => {
      this.shiftMode = mode;
      this.showShiftFlyout = false;
    })
    .accessibilityText(this.shiftModeA11y(mode));
  }

  @Builder
  flyoutKey(label: string, kind: string) {
    Button(label)
      .fontSize(14)
      .fontColor($r('app.color.primary_text'))
      .backgroundColor($r('app.color.card_background'))
      .borderRadius(5)
      .borderColor($r('app.color.button_outline'))
      .borderWidth(1)
      .layoutWeight(1)
      .height('100%')
      .onClick(() => {
        this.showBitwiseFlyout = false;
        this.showShiftFlyout = false;
        this.onKey(label, kind);
      })
      .accessibilityText(programmerKeyAccessibilityLabel(label, label));
  }

  /** 键盘按键：display 为显示文本，send 为上报引擎的标签 */
  @Builder
  programmerKey(display: string, send: string, kind: string) {
    Button(display)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 24 : (kind === 'bitwise' ? 18 : 20))
      .labelStyle({
        maxLines: 1,
        minFontSize: 11,
        maxFontSize: kind === 'equals' ? 24 : (kind === 'bitwise' ? 20 : 22),
        overflow: TextOverflow.Clip
      })
      .fontColor(
        !this.isKeyEnabled(display, send, kind) ? $r('app.color.muted_text') :
        kind === 'equals' ? '#FFFFFF' : $r('app.color.primary_text')
      )
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(
        !this.isKeyEnabled(display, send, kind) ? $r('app.color.disabled_key_background') :
          kind === 'equals' ? this.accentColor :
            kind === 'operator' ? $r('app.color.function_background') :
              kind === 'bitwise' ? $r('app.color.function_background') :
                $r('app.color.key_background')
      )
      .borderWidth(1)
      .borderColor(kind === 'equals' ? this.accentColor : $r('app.color.button_outline'))
      .borderRadius(5)
      .height('100%')
      .enabled(this.isKeyEnabled(display, send, kind))
      .onClick(() => this.onKey(send, kind))
      .accessibilityText(programmerKeyAccessibilityLabel(send, display))
      // 键盘快捷键：点击不抢占焦点，避免 Enter 重复触发焦点键与快捷键
      .focusOnTouch(false);
  }

  /** 移位键按位位移模式切换发送的操作：算术/逻辑/循环/带进位循环 */
  @Builder
  shiftLeftKey() {
    if (this.shiftMode === 'arithmetic') {
      this.programmerKey('󰛂', 'Lsh', 'bitwise');
    } else if (this.shiftMode === 'logical') {
      this.programmerKey('󰛂', 'LshL', 'bitwise');
    } else if (this.shiftMode === 'rotate') {
      this.programmerKey('󰛂', 'Rol', 'bitwise');
    } else {
      this.programmerKey('󰛂', 'RolC', 'bitwise');
    }
  }

  @Builder
  shiftRightKey() {
    if (this.shiftMode === 'arithmetic') {
      this.programmerKey('󰭊', 'Rsh', 'bitwise');
    } else if (this.shiftMode === 'logical') {
      this.programmerKey('󰭊', 'RshL', 'bitwise');
    } else if (this.shiftMode === 'rotate') {
      this.programmerKey('󰭊', 'Ror', 'bitwise');
    } else {
      this.programmerKey('󰭊', 'RorC', 'bitwise');
    }
  }

  /** 小数点键在程序员模式永远禁用（灰色） */
  @Builder
  dotKey() {
    Button('.')
      .layoutWeight(1)
      .fontSize(18)
      .fontColor($r('app.color.muted_text'))
      .backgroundColor($r('app.color.disabled_key_background'))
      .borderRadius(5)
      .height('100%')
      .enabled(false)
      .accessibilityText($r('app.string.prog_a11y_dot_disabled'));
  }

  /** 数字键按当前进制禁用（如 DEC 下 8/9、BIN 下 2-9）；其余键恒可用 */
  private isKeyEnabled(display: string, send: string, kind: string): boolean {
    if (kind !== 'number') return true;
    const value: number = parseInt(send, 16);
    if (isNaN(value)) return true;
    return value < this.progRadix;
  }

  /** 位网格：固定 64 位 4×4 组布局，超出当前位宽的位渲染为禁用态 */
  @Builder
  bitGridPanel() {
    Scroll() {
      Column({ space: 8 }) {
        ForEach(this.bitGridRows(), (row: number[][], rowIndex: number) => {
          Row({ space: 10 }) {
            ForEach(row, (group: number[]) => {
              Column({ space: 2 }) {
                Row({ space: 2 }) {
                  ForEach(group, (arrayIndex: number, index:number) => {
                    Column(){
                      Text(this.bitCellText(arrayIndex))
                        .fontSize(13)
                        .minFontSize(12)
                        .maxFontSize(28)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.bitCellEnabled(arrayIndex) ?
                          (this.bitCellValue(arrayIndex) === 1 ? this.accentColor : $r('app.color.primary_text')) :
                          $r('app.color.muted_text'))
                        .textAlign(TextAlign.Center)
                        .onClick(() => {
                          if (!this.bitCellEnabled(arrayIndex)) return;
                          const bitPos: number = 64 - 1 - arrayIndex;
                          this.onToggleBit(bitPos);
                        })
                        .accessibilityText(this.bitCellA11y(arrayIndex));
                      Text(this.groupLabel(group))
                        .fontSize(11)
                        .fontColor(index == 3 ? this.bitCellEnabled(group[3]) ? $r('app.color.primary_text') : $r('app.color.muted_text') : Color.Transparent)
                        .textAlign(TextAlign.End)
                    }
                  }, (arrayIndex: number) => 'gridbit' + arrayIndex.toString());
                }
                .width('100%')
                .align(Alignment.Center)
                .justifyContent(FlexAlign.SpaceEvenly)

              }
              .layoutWeight(1)
            }, (group: number[]) => 'gridgroup' + group[0].toString());
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center);
        }, (row: number[][], rowIndex: number) => 'gridrow' + rowIndex.toString());
      }
      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
      .width('100%');
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top);
  }

  /** 数组下标 0 为第 64 位；超出当前位宽的位格不可用 */
  private bitCellEnabled(arrayIndex: number): boolean {
    return 64 - 1 - arrayIndex < this.progBitWidth;
  }

  /** progBits 只含当前位宽的位（下标 0 为该位宽最高位），需按位宽偏移换算 */
  private bitCellValue(arrayIndex: number): number {
    if (!this.bitCellEnabled(arrayIndex)) return 0;
    return this.progBits[arrayIndex - (64 - this.progBitWidth)];
  }

  private bitCellText(arrayIndex: number): string {
    return this.bitCellValue(arrayIndex) === 1 ? '1' : '0';
  }

  private bitCellA11y(arrayIndex: number): Resource {
    const bitNo: number = 64 - arrayIndex;
    if (!this.bitCellEnabled(arrayIndex)) {
      return $r('app.string.prog_a11y_bit_out_of_range', bitNo);
    }
    return $r('app.string.prog_a11y_bit', bitNo, this.bitCellValue(arrayIndex) === 1 ? 1 : 0);
  }

  private bitGridRows(): number[][][] {
    const rows: number[][][] = [];
    let arrayIndex: number = 0;
    for (let r = 0; r < 4; r++) {
      const row: number[][] = [];
      for (let g = 0; g < 4; g++) {
        const group: number[] = [];
        for (let b = 0; b < 4; b++) {
          group.push(arrayIndex);
          arrayIndex++;
        }
        row.push(group);
      }
      rows.push(row);
    }
    return rows;
  }

  private groupLabel(group: number[]): string {
    const highBit: number = 64 - 1 - group[0];
    return (Math.floor(highBit / 4) * 4).toString();
  }

  build() {
    Column({ space: 4 }) {
      Column() {
        Text(this.progExpression)
          .fontSize(14)
          .fontColor($r('app.color.muted_text'))
          .textAlign(TextAlign.End)
          .width('100%')
          .height(20);
        Text(this.formattedMainDisplay())
          .fontSize(34)
          .minFontSize(12)
          .maxFontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.primary_text'))
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .draggable(true)
          .copyOption(CopyOptions.LocalDevice)
          .width('100%')
          .height('13%');
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 2, bottom: 2 });

      Column({ space: 2 }) {
        this.baseRow('HEX', 16);
        this.baseRow('DEC', 10);
        this.baseRow('OCT', 8);
        this.baseRow('BIN', 2);
      }
      .justifyContent(FlexAlign.SpaceEvenly)
      .height('25%')
      .width('100%');

      Row({ space: 12 }) {
        this.viewToggleIcon($r('sys.symbol.keyboard'), $r('app.string.prog_view_keyboard'), false, $r('app.string.tooltip_full_keypad'), () => {
          this.showBitGrid = false;
        });
        this.viewToggleIcon($r('sys.symbol.dot_grid_2x2'), $r('app.string.prog_view_bits'), true, $r('app.string.tooltip_bitflip'), () => {
          this.showBitGrid = true;
        });
        Blank();
        Text(this.bitWidthLabel())
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .borderRadius(6)
          .backgroundColor(this.WORDChangeOnHover ? $r('app.color.function_background') : Color.Transparent)
          .onClick(() => {
            const widths: number[] = [64, 32, 16, 8];
            const next: number = widths[(widths.indexOf(this.progBitWidth) + 1) % widths.length];
            this.onSetBitWidth(next);
          })
          .onHover((isHovered: boolean) => {
            this.WORDChangeOnHover = isHovered;
          })
          .accessibilityText($r('app.string.prog_a11y_bitwidth', this.bitWidthLabel()));
        Blank();
        Text('MS')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => this.onMemoryStore())
          .bindTips($r('app.string.tooltip_mem_store'), TIPS_NO_ARROW)
          .accessibilityText(MEMORY_ACCESSIBILITY.store);
        if (!this.isDocked) {
          Text('M󰃛')
            .fontSize(14)
            .fontColor(this.hasMemory ? $r('app.color.primary_text') : $r('app.color.muted_text'))
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .onClick(() => { if (this.hasMemory) this.onOpenMemoryPanel(); })
            .bindTips($r('app.string.tooltip_mem_open'), TIPS_NO_ARROW)
            .accessibilityText(this.hasMemory ? MEMORY_ACCESSIBILITY.openPanel : MEMORY_ACCESSIBILITY.empty);
        }
      }
      .height(36)
      .width('100%')
      .padding({ left: 14, right: 14 });

      Divider()

      if (!this.showBitGrid) {
        Row({ space: 18 }) {
          this.flyoutHeader('bitwise', (): void => { this.bitwiseFlyoutContent(); });
          this.flyoutHeader('shift', (): void => { this.shiftFlyoutContent(); });
          Blank();
        }
        .height(28)
        .width('100%')
        .padding({ left: 14, right: 14 });
      }

      if (this.showBitGrid) {
        this.bitGridPanel();
      } else {
        Column({ space: 4 }) {
          Row({ space: 4 }) {
            this.programmerKey('A', 'A', 'number');
            this.shiftLeftKey();
            this.shiftRightKey();
            this.programmerKey('C', 'C', 'operator');
            this.programmerKey('⌫', '⌫', 'operator');
          }
          .layoutWeight(1)
          .width('100%');

          Row({ space: 4 }) {
            this.programmerKey('B', 'B', 'number');
            this.programmerKey('(', '(', 'operator');
            this.programmerKey(')', ')', 'operator');
            this.programmerKey('%', 'mod', 'operator');
            this.programmerKey('÷', '÷', 'operator');
          }
          .layoutWeight(1)
          .width('100%');

          Row({ space: 4 }) {
            this.programmerKey('C', 'C', 'number');
            this.programmerKey('7', '7', 'number');
            this.programmerKey('8', '8', 'number');
            this.programmerKey('9', '9', 'number');
            this.programmerKey('×', '×', 'operator');
          }
          .layoutWeight(1)
          .width('100%');

          Row({ space: 4 }) {
            this.programmerKey('D', 'D', 'number');
            this.programmerKey('4', '4', 'number');
            this.programmerKey('5', '5', 'number');
            this.programmerKey('6', '6', 'number');
            this.programmerKey('−', '−', 'operator');
          }
          .layoutWeight(1)
          .width('100%');

          Row({ space: 4 }) {
            this.programmerKey('E', 'E', 'number');
            this.programmerKey('1', '1', 'number');
            this.programmerKey('2', '2', 'number');
            this.programmerKey('3', '3', 'number');
            this.programmerKey('+', '+', 'operator');
          }
          .layoutWeight(1)
          .width('100%');

          Row({ space: 4 }) {
            this.programmerKey('F', 'F', 'number');
            this.programmerKey('±', '±', 'operator');
            this.programmerKey('0', '0', 'number');
            this.dotKey();
            this.programmerKey('=', '=', 'equals');
          }
          .layoutWeight(1)
          .width('100%');
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 8 });
      }
    }
    .width('100%')
    .layoutWeight(1)
    .clip(true)
    .bindSheet($$this.isHistorySheetOpen, this.historySheet(), {
      height: 420, dragBar: true, preferType: SheetType.BOTTOM, backgroundColor: $r('app.color.card_background'), blurStyle: BlurStyle.BACKGROUND_THICK
    });
  }

  @Builder
  historySheet() {
    HistorySheetContent({
      sidePaneTab: this.sidePaneTab,
      // 对齐原版：程序员模式只有记忆面板，没有历史记录页签
      showHistoryTab: false,
      history: this.progHistory,
      memoryStack: this.progMemoryStack,
      accentColor: this.accentColor,
      onRestoreHistory: (index: number) => this.onRestoreHistory(index),
      onClearHistory: () => this.onClearHistory(),
      onClearMemory: () => this.onClearMemory()
    })
  }
}
