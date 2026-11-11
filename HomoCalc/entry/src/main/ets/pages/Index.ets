@Entry
@Component
struct Index {
  @State display: string = '0';
  @State expression: string = '';
  @State history: string[] = [];
  @State memory: number = 0;
  @State hasMemory: boolean = false;
  @State pendingOperator: string = '';
  @State storedValue: number = 0;
  @State waitingForOperand: boolean = true;

  private readonly blue: string = '#0067C0';
  private readonly pageBackground: string = '#F7F7F7';
  private readonly keyBackground: string = '#FFFFFF';
  private readonly functionBackground: string = '#E9E9E9';

  @Builder
  calculatorKey(label: string, kind: string = 'number') {
    Button(label)
      .layoutWeight(1)
      .fontSize(kind === 'equals' ? 24 : 20)
      .fontColor(kind === 'equals' ? '#FFFFFF' : '#1A1A1A')
      .fontWeight(kind === 'number' ? FontWeight.Medium : FontWeight.Regular)
      .backgroundColor(kind === 'equals' ? this.blue : (kind === 'operator' ? this.functionBackground : this.keyBackground))
      .borderRadius(8)
      .height('100%')
      .onClick(() => this.handleKey(label));
  }

  @Builder
  keyRow(labels: string[], kinds: string[]) {
    Row({ space: 8 }) {
      ForEach(labels, (label: string, index: number) => {
        this.calculatorKey(label, kinds[index]);
      }, (label: string) => label);
    }
    .layoutWeight(1)
    .width('100%');
  }

  build() {
    Column() {
      Row() {
        Text('☰')
          .fontSize(24)
          .fontColor('#333333')
          .width(36)
          .textAlign(TextAlign.Center);
        Text('标准')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .margin({ left: 8 });
        Blank();
        Text('▱')
          .fontSize(23)
          .fontColor('#555555')
          .width(40)
          .textAlign(TextAlign.Center)
          .onClick(() => this.showHistory());
      }
      .height(54)
      .width('100%')
      .padding({ left: 12, right: 8 });

      Column() {
        Text(this.expression)
          .fontSize(16)
          .fontColor('#666666')
          .textAlign(TextAlign.End)
          .width('100%')
          .height(26);
        Text(this.display)
          .fontSize(42)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
          .textAlign(TextAlign.End)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .height(60);
      }
      .justifyContent(FlexAlign.End)
      .alignItems(HorizontalAlign.End)
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .layoutWeight(1.2)
      .width('100%');

      Row({ space: 4 }) {
        Text('MC').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memory = 0);
        Text('MR').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.recallMemory());
        Text('M+').fontSize(14).fontColor('#333333').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memoryAdd());
        Text('M−').fontSize(14).fontColor('#333333').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.memorySubtract());
        Text('M▾').fontSize(14).fontColor(this.hasMemory ? '#333333' : '#A9A9A9').layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.showHistory());
      }
      .height(34)
      .width('100%')
      .padding({ left: 14, right: 14 });

      Column({ space: 8 }) {
        this.keyRow(['%', 'CE', 'C', '⌫'], ['operator', 'operator', 'operator', 'operator']);
        this.keyRow(['1/x', 'x²', '√x', '÷'], ['operator', 'operator', 'operator', 'operator']);
        this.keyRow(['7', '8', '9', '×'], ['number', 'number', 'number', 'operator']);
        this.keyRow(['4', '5', '6', '−'], ['number', 'number', 'number', 'operator']);
        this.keyRow(['1', '2', '3', '+'], ['number', 'number', 'number', 'operator']);
        this.keyRow(['±', '0', '.', '='], ['operator', 'number', 'number', 'equals']);
      }
      .padding({ left: 12, right: 12, top: 8, bottom: 14 })
      .layoutWeight(4)
      .width('100%');
    }
    .backgroundColor(this.pageBackground)
    .width('100%')
    .height('100%')
    .padding({ top: 8 });
  }

  private handleKey(label: string): void {
    if (label >= '0' && label <= '9') {
      if (this.waitingForOperand || this.display === '0') {
        this.display = label;
      } else {
        this.display += label;
      }
      this.waitingForOperand = false;
      return;
    }
    if (label === '.') {
      if (this.waitingForOperand) {
        this.display = '0.';
        this.waitingForOperand = false;
      } else if (!this.display.includes('.')) {
        this.display += '.';
      }
      return;
    }
    if (label === 'C') {
      this.display = '0';
      this.expression = '';
      this.pendingOperator = '';
      this.storedValue = 0;
      this.waitingForOperand = true;
      return;
    }
    if (label === 'CE') {
      this.display = '0';
      this.waitingForOperand = true;
      return;
    }
    if (label === '⌫') {
      if (!this.waitingForOperand && this.display.length > 1) this.display = this.display.substring(0, this.display.length - 1);
      else this.display = '0';
      return;
    }
    if (label === '±') {
      if (this.display !== '0') this.display = this.display.startsWith('-') ? this.display.substring(1) : '-' + this.display;
      return;
    }
    if (label === '%') {
      this.display = this.format(Number(this.display) / 100);
      this.waitingForOperand = true;
      return;
    }
    if (label === '1/x' || label === 'x²' || label === '√x') {
      const value: number = Number(this.display);
      if (label === '1/x') this.display = value === 0 ? '无法除以零' : this.format(1 / value);
      if (label === 'x²') this.display = this.format(value * value);
      if (label === '√x') this.display = value < 0 ? '无效输入' : this.format(Math.sqrt(value));
      this.waitingForOperand = true;
      return;
    }
    if (label === '=') {
      this.calculate();
      return;
    }
    if (label === '÷' || label === '×' || label === '−' || label === '+') {
      if (this.pendingOperator !== '' && !this.waitingForOperand) this.calculate();
      this.storedValue = Number(this.display);
      this.pendingOperator = label;
      this.expression = this.display + ' ' + label;
      this.waitingForOperand = true;
    }
  }

  private calculate(): void {
    if (this.pendingOperator === '') return;
    const right: number = Number(this.display);
    let result: number = this.storedValue;
    if (this.pendingOperator === '+') result = this.storedValue + right;
    if (this.pendingOperator === '−') result = this.storedValue - right;
    if (this.pendingOperator === '×') result = this.storedValue * right;
    if (this.pendingOperator === '÷') result = right === 0 ? NaN : this.storedValue / right;
    if (isNaN(result)) this.display = '无法除以零';
    else this.display = this.format(result);
    this.history = [this.expression + ' ' + this.format(right) + ' = ' + this.display, ...this.history].slice(0, 20);
    this.expression = '';
    this.pendingOperator = '';
    this.waitingForOperand = true;
  }

  private format(value: number): string {
    return Number.isInteger(value) ? value.toString() : value.toFixed(10).replace(/0+$/, '').replace(/\.$/, '');
  }

  private memoryAdd(): void { this.memory += Number(this.display); this.hasMemory = true; }
  private memorySubtract(): void { this.memory -= Number(this.display); this.hasMemory = true; }
  private recallMemory(): void { if (this.hasMemory) { this.display = this.format(this.memory); this.waitingForOperand = true; } }
  private showHistory(): void { if (this.history.length > 0) this.expression = this.history[0]; }
}
