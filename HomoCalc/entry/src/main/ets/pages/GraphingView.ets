import { FunctionPlotterEngine } from '../model/FunctionPlotterEngine';

/**
 * 函数绘图页 - 按原版 Windows Calculator「绘图」模式重构
 *
 * 窄屏：顶部标题栏 + 视图模式切换（图形 / f_x）+ Canvas 或 表达式键盘
 * 宽屏（isDocked）：左侧 Canvas（55%）+ 右侧 表达式输入 + 键盘（45%）
 */
@Component
export struct GraphingView {
  @Prop isDocked: boolean = false;
  @Prop viewMode: string = 'graph'; // 'graph' | 'expression'
  onToggleViewMode: (mode: string) => void = (_mode: string) => {};
  @State expression: string = 'x^2';
  @State isValid: boolean = true;
  @State secondActive: boolean = false; // 2nd 功能键（预留）
  @State showTrigMenu: boolean = false;
  @State showIneqMenu: boolean = false;
  @State showFuncMenu: boolean = false;
  @State trigShift: boolean = false;
  @State trigHyp: boolean = false;
  @State viewport: Viewport = new Viewport(-10, 10, -10, 10);
  @State caretPos: number = 0;
  @State InputOnFocus: boolean = false;
  private programmaticEdit: boolean = false;
  private textInputController: TextInputController = new TextInputController();
  private panStartViewport: Viewport = new Viewport(-10, 10, -10, 10);
  private pinchStartViewport: Viewport = new Viewport(-10, 10, -10, 10);
  private engine: FunctionPlotterEngine = new FunctionPlotterEngine();
  private canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;

  aboutToAppear(): void {
    this.expression = 'x^2';
    this.caretPos = this.expression.length;
    this.isValid = this.engine.parseExpression(this.expression);
  }

  // ============ 工具方法 ============

  /** 曲线颜色：accent_color 的 Canvas 可用色值（Canvas 不接受 $r 资源） */
  private curveColor(): string {
    return '#0063B1';
  }

  // ============ 键盘处理 ============

  private appendToExpression(token: string): void {
    // 通过控制器在光标处插入，显式指定 offset，避免依赖聚焦后的光标位置
    const pos = Math.max(0, Math.min(this.caretPos, this.expression.length));
    this.beginProgrammaticEdit();
    const options: TextContentControllerOptions = { offset: pos };
    const newPos = this.textInputController.addText(token, options);
    this.caretPos = (typeof newPos === 'number' && newPos >= 0) ? newPos : pos + token.length;
    this.endProgrammaticEdit();
  }

  private clearExpression(): void {
    this.expression = '';
    this.caretPos = 0;
    this.isValid = false;
  }

  private backspace(): void {
    if (this.expression.length === 0) return;
    const pos = Math.max(0, Math.min(this.caretPos, this.expression.length));
    if (pos === 0) return;
    this.beginProgrammaticEdit();
    const range: TextRange = { start: pos - 1, end: pos };
    this.textInputController.deleteText(range);
    this.caretPos = pos - 1;
    this.endProgrammaticEdit();
  }

  /** 开始程序化编辑：期间忽略组件回传的光标变化，避免光标被重置到末尾 */
  private beginProgrammaticEdit(): void {
    this.programmaticEdit = true;
  }

  private endProgrammaticEdit(): void {
    const target = this.caretPos;
    this.textInputController.caretPosition(target);
    setTimeout(() => {
      this.programmaticEdit = false;
    }, 80);
  }

  /** 文本变化后统一刷新解析状态与绘图 */
  private onExpressionEdited(value: string): void {
    this.expression = value;
    if (this.caretPos > value.length) {
      this.caretPos = value.length;
    }
    const isIneq = this.engine.detectInequality(value);
    if (isIneq) {
      this.isValid = true;
    } else {
      this.isValid = this.engine.parseExpression(value);
    }
    if (this.isDocked) {
      this.drawGraph();
    }
  }

  private confirmExpression(): void {
    const isIneq = this.engine.detectInequality(this.expression);
    if (isIneq) {
      this.isValid = true;
    } else {
      this.isValid = this.engine.parseExpression(this.expression);
    }
    this.viewMode = 'graph';
    this.drawGraph();
  }

  /** 键盘显示标签 → 追加到表达式的引擎 token */
  private tokenFor(label: string): string {
    switch (label) {
      case 'x²': return '^2';
      case '1/x': return '1/';
      case '|x|': return 'abs(';
      case '√': return 'sqrt(';
      case 'xʸ': return '^';
      case '10ˣ': return '10^';
      case 'log': return 'log(';
      case 'ln': return 'ln(';
      case '(−)': return '-';
      case '=': return '';
      case '×': return '*';
      case '÷': return '/';
      case '−': return '-';
      default: return label;
    }
  }

  private handleKey(label: string, kind: string): void {
    if (kind === 'enter') {
      this.confirmExpression();
      return;
    }
    if (kind === 'clear') {
      this.clearExpression();
      return;
    }
    if (kind === 'backspace') {
      this.backspace();
      return;
    }
    if (kind === 'second') {
      this.secondActive = !this.secondActive;
      return;
    }
    this.appendToExpression(this.keyboardTokenFor(label));
  }

  // ============ 视图控制 ============

  private resetView(): void {
    this.viewport = new Viewport(-10, 10, -10, 10);
    this.drawGraph();
  }

  private zoomIn(): void {
    const vp = this.viewport;
    const centerX = (vp.xMin + vp.xMax) / 2;
    const centerY = (vp.yMin + vp.yMax) / 2;
    const xRange = (vp.xMax - vp.xMin) / 2;
    const yRange = (vp.yMax - vp.yMin) / 2;
    this.viewport = new Viewport(
      centerX - xRange / 2, centerX + xRange / 2,
      centerY - yRange / 2, centerY + yRange / 2
    );
    this.drawGraph();
  }

  private zoomOut(): void {
    const vp = this.viewport;
    const centerX = (vp.xMin + vp.xMax) / 2;
    const centerY = (vp.yMin + vp.yMax) / 2;
    const xRange = (vp.xMax - vp.xMin) * 2;
    const yRange = (vp.yMax - vp.yMin) * 2;
    this.viewport = new Viewport(
      centerX - xRange / 2, centerX + xRange / 2,
      centerY - yRange / 2, centerY + yRange / 2
    );
    this.drawGraph();
  }

  // ============ Canvas 绘图区 ============

  @Builder
  graphCanvas() {
    Stack() {
      Canvas(this.canvasContext)
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.card_background'))
        .onReady(() => {
          this.canvasWidth = this.canvasContext.width;
          this.canvasHeight = this.canvasContext.height;
          this.drawGraph();
        })
        .onAreaChange((_old: Area, newArea: Area) => {
          this.canvasWidth = newArea.width as number;
          this.canvasHeight = newArea.height as number;
          this.drawGraph();
        })
        .gesture(
          PinchGesture({ fingers: 2 })
            .onActionStart((_event: PinchGestureEvent) => { this.pinchStartViewport = new Viewport(this.viewport.xMin, this.viewport.xMax, this.viewport.yMin, this.viewport.yMax); })
            .onActionUpdate((event: PinchGestureEvent) => { this.handlePinch(event.scale); })
        )
        .parallelGesture(
          PanGesture()
            .onActionStart((_event: PanGestureEvent) => { this.panStartViewport = new Viewport(this.viewport.xMin, this.viewport.xMax, this.viewport.yMin, this.viewport.yMax); })
            .onActionUpdate((event: PanGestureEvent) => { this.handlePan(event.offsetX, event.offsetY); })
        );

      // 右上角工具按钮
      Row({ space: 4 }) {
        this.canvasToolButton('sys.symbol.chevron_forward', '选择');
        this.canvasToolButton('sys.symbol.arrow_counterclockwise', '重置视图');
        this.canvasToolButton('sys.symbol.gearshape', '设置');
      }
      .padding(6)
      .borderRadius(8)
      .backgroundColor($r('app.color.function_background'))
      .position({ x: '100%', y: 8 })
      .markAnchor({ x: '100%', y: 0 })
      .translate({ x: -8 });

      // 右下角缩放控制
      Column() {
        this.zoomButton('sys.symbol.plus', '放大');
        Divider().color($r('app.color.divider_color')).margin({ left: 6, right: 6 });
        this.zoomButton('sys.symbol.minus', '缩小');
        Divider().color($r('app.color.divider_color')).margin({ left: 6, right: 6 });
        this.zoomButton('sys.symbol.dot_circle', '重置视图');
      }
      .width(44)
      .borderRadius(8)
      .backgroundColor($r('app.color.function_background'))
      .position({ x: '100%', y: '100%' })
      .markAnchor({ x: '100%', y: '100%' })
      .translate({ x: -8, y: -8 });
    }
    .layoutWeight(1)
    .width('100%');
  }

  @Builder
  canvasToolButton(symbol: string, a11y: string) {
    Row() {
      SymbolGlyph($r(symbol))
        .fontSize(18)
        .fontColor([$r('app.color.secondary_text')]);
    }
    .width(34)
    .height(34)
    .borderRadius(6)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (a11y === '重置视图') { this.resetView(); }
    })
    .accessibilityText(a11y);
  }

  @Builder
  zoomButton(symbol: string, a11y: string) {
    Row() {
      SymbolGlyph($r(symbol))
        .fontSize(18)
        .fontColor([$r('app.color.secondary_text')]);
    }
    .width(44)
    .height(40)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (a11y === '放大') { this.zoomIn(); }
      else if (a11y === '缩小') { this.zoomOut(); }
      else { this.resetView(); }
    })
    .accessibilityText(a11y);
  }

  // ============ 表达式输入区 ============

  @Builder
  expressionInputArea() {
    Row({ space: 8 }) {
      // f 图标：正常=灰色，错误=红底
      Row() {
        Text('f')
          .fontSize(24)
          .fontStyle(FontStyle.Italic)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White);
      }
      .width(48)
      .height(48)
      .borderRadius(8)
      .backgroundColor(this.isValid ? $r('app.color.muted_text') : '#E81123')
      .justifyContent(FlexAlign.Center);

      // 表达式输入框：错误时浅红背景
      Stack({
        alignContent: Alignment.End
      }){
        TextInput({ text: this.expression, placeholder: '输入表达式', controller: this.textInputController })
          .id('graphingExpressionInput')
          .fontSize(16)
          .fontColor($r('app.color.primary_text'))
          .placeholderColor($r('app.color.muted_text'))
          .placeholderFont({ size: 16 })
          .backgroundColor(this.isValid ? this.InputOnFocus ? $r('app.color.key_background') : $r('app.color.function_background') : '#FFF0F0')
          .borderRadius(4)
          .height(48)
          .layoutWeight(1)
          .onTextSelectionChange((_selectionStart: number, selectionEnd: number) => {
            if (this.programmaticEdit) return;
            this.caretPos = selectionEnd;
          })
          .onChange((value: string) => {
            this.onExpressionEdited(value);
          })
          .onSubmit(() => { this.confirmExpression(); })
          .onBlur(() => { this.InputOnFocus = false; })
          .onFocus(() => { this.InputOnFocus = true; });

        // 错误状态下显示警告图标 + 删除按钮
        if (!this.isValid && this.expression.length > 0) {
          Row({space:4}){
            SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
              .fontSize(20)
              .fontColor(['#E81123'])
              .accessibilityText('表达式无效');

            SymbolGlyph($r('sys.symbol.trash'))
              .fontSize(20)
              .fontColor([$r('app.color.muted_text')])
              .onClick(() => {
                this.expression = '';
                this.isValid = false;
                this.drawGraph();
              })
              .accessibilityText('删除表达式');
          }
        }
      }
      .layoutWeight(1)

    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 12, bottom: 12 });
  }

  // ============ 函数分类行 ============

  @Builder
  categoryRow() {
    Row({ space: 20 }) {
      // 三角学按钮（内联渲染以响应 showTrigMenu @State）
      Row({ space: 4 }) {
        Text('△')
          .fontSize(15)
          .fontStyle(FontStyle.Italic)
          .fontColor($r('app.color.secondary_text'));
        Text('三角学')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showTrigMenu, {
        builder: () => { this.categoryMenuContent('三角学'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#FFFFFF'
      })
      .onClick(() => {
        this.showTrigMenu = !this.showTrigMenu;
        this.showIneqMenu = false;
        this.showFuncMenu = false;
      });

      // 不等式按钮
      Row({ space: 4 }) {
        Text('≤')
          .fontSize(15)
          .fontColor($r('app.color.secondary_text'));
        Text('不等式')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showIneqMenu, {
        builder: () => { this.categoryMenuContent('不等式'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#FFFFFF'
      })
      .onClick(() => {
        this.showIneqMenu = !this.showIneqMenu;
        this.showTrigMenu = false;
        this.showFuncMenu = false;
      });

      // 函数按钮
      Row({ space: 4 }) {
        Text('f')
          .fontSize(15)
          .fontStyle(FontStyle.Italic)
          .fontColor($r('app.color.secondary_text'));
        Text('函数')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showFuncMenu, {
        builder: () => { this.categoryMenuContent('函数'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: '#FFFFFF'
      })
      .onClick(() => {
        this.showFuncMenu = !this.showFuncMenu;
        this.showTrigMenu = false;
        this.showIneqMenu = false;
      });
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 6, bottom: 6 });
  }

  private trigLabel(index: number): string {
    const base: string[][] = [
      ['sin', 'cos', 'tan', 'sec', 'csc', 'cot'],
      ['sinh', 'cosh', 'tanh', 'sech', 'csch', 'coth'],
      ['sin⁻¹', 'cos⁻¹', 'tan⁻¹', 'sec⁻¹', 'csc⁻¹', 'cot⁻¹'],
      ['sinh⁻¹', 'cosh⁻¹', 'tanh⁻¹', 'sech⁻¹', 'csch⁻¹', 'coth⁻¹']
    ];
    let row = 0;
    if (this.trigHyp) row += 1;
    if (this.trigShift) row += 2;
    return base[row][index];
  }

  private ineqLabel(index: number): string {
    const labels: string[] = ['<', '≤', '=', '≥', '>'];
    return labels[index];
  }

  private funcLabel(index: number): string {
    const labels: string[] = ['|x|', '⌊x⌋', '⌈x⌉'];
    return labels[index];
  }

  private keyboardDisplayLabel(label: string): string {
    if (!this.secondActive) return label;
    switch (label) {
      case 'x²': return 'x³';
      case '√': return '³√';
      case 'xʸ': return 'ˣ√';
      case '10ˣ': return '2ˣ';
      case 'log': return 'logᵧx';
      case 'ln': return 'eˣ';
      default: return label;
    }
  }

  private keyboardTokenFor(label: string): string {
    if (!this.secondActive) return this.tokenFor(label);
    switch (label) {
      case 'x²': return '^3';
      case '√': return '^(1/3';
      case 'xʸ': return '^(1/';
      case '10ˣ': return '2^';
      case 'log': return 'log(';
      case 'ln': return 'exp(';
      default: return this.tokenFor(label);
    }
  }

  @Builder
  categoryMenuContent(category: string) {
    if (category === '三角学') {
      // 三角学：左侧 2nd/hyp 切换列 + 右侧 3×2 函数网格
      Row({ space: 8 }) {
        Column({ space: 6 }) {
          Button(this.trigShift ? '2ⁿᵈ' : '⁻¹')
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor(this.trigShift ? '#CFE8FF' : '#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => { this.trigShift = !this.trigShift; });
          Button('hyp')
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor(this.trigHyp ? '#CFE8FF' : '#FFFFFF')
            .borderRadius(5)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => { this.trigHyp = !this.trigHyp; });
        }
        .layoutWeight(1)
        .height('100%');

        ForEach([0, 1, 2], (col: number) => {
          Column({ space: 6 }) {
            Button(this.trigLabel(col))
              .fontSize(14)
              .fontColor($r('app.color.primary_text'))
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(5)
              .layoutWeight(1)
              .width('100%')
              .onClick(() => {
                this.appendToExpression(this.trigLabel(col) + '(');
                this.showTrigMenu = false;
                this.trigShift = false;
                this.trigHyp = false;
              });
            Button(this.trigLabel(col + 3))
              .fontSize(14)
              .fontColor($r('app.color.primary_text'))
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(5)
              .layoutWeight(1)
              .width('100%')
              .onClick(() => {
                this.appendToExpression(this.trigLabel(col + 3) + '(');
                this.showTrigMenu = false;
                this.trigShift = false;
                this.trigHyp = false;
              });
          }
          .layoutWeight(1)
          .height('100%');
        }, (col: number) => 'trigcol' + col.toString());
      }
      .padding(8)
      .width(300)
      .height(96);
    } else if (category === '不等式') {
      Row({ space: 8 }) {
        ForEach([0, 1, 2, 3, 4], (i: number) => {
          Button(this.ineqLabel(i))
            .fontSize(16)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .layoutWeight(1)
            .height(44)
            .onClick(() => {
              this.appendToExpression(this.ineqLabel(i));
              this.showIneqMenu = false;
            });
        }, (i: number) => 'ineq' + i.toString());
      }
      .padding(8)
      .width(240)
    } else {
      Row({ space: 8 }) {
        ForEach([0, 1, 2], (i: number) => {
          Button(this.funcLabel(i))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .layoutWeight(1)
            .height(44)
            .onClick(() => {
              const label = this.funcLabel(i);
              if (label === '|x|') this.appendToExpression('abs(');
              else if (label === '⌊x⌋') this.appendToExpression('floor(');
              else if (label === '⌈x⌉') this.appendToExpression('ceil(');
              this.showFuncMenu = false;
            });
        }, (i: number) => 'func' + i.toString());
      }
      .padding(8)
      .width(200)
    }
  }

  // ============ 科学键盘 ============

  @Builder
  scientificKeyboard() {
    Column({ space: 4 }) {
      this.keyboardRow(
        [['2ⁿᵈ', 'second'], ['π', 'number'], ['e', 'number'], ['C', 'clear'], ['⌫', 'backspace']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['x²', 'scientific'], ['1/x', 'scientific'], ['|x|', 'scientific'], ['x', 'variable'], ['y', 'variable']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['√', 'scientific'], ['(', 'scientific'], [')', 'scientific'], ['=', 'scientific'], ['÷', 'operator']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['xʸ', 'scientific'], ['7', 'number'], ['8', 'number'], ['9', 'number'], ['×', 'operator']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['10ˣ', 'scientific'], ['4', 'number'], ['5', 'number'], ['6', 'number'], ['−', 'operator']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['log', 'scientific'], ['1', 'number'], ['2', 'number'], ['3', 'number'], ['+', 'operator']],
        [50, 50, 50, 50, 50]
      );
      this.keyboardRow(
        [['ln', 'scientific'], ['(−)', 'scientific'], ['0', 'number'], ['.', 'number'], ['↵', 'enter']],
        [50, 50, 50, 50, 50]
      );
    }
    .width('100%')
    .padding({ left: 6, right: 6, top: 4, bottom: 8 });
  }

  @Builder
  keyboardRow(keys: string[][], _weights: number[]) {
    Row({ space: 4 }) {
      ForEach(keys, (item: string[]) => {
        this.keyboardKey(item[0], item[1]);
      }, (item: string[]) => item[0] + '_' + item[1]);
    }
    .width('100%');
  }

  @Builder
  keyboardKey(label: string, kind: string) {
    Row() {
      Text(kind === 'scientific' ? this.keyboardDisplayLabel(label) : label)
        .fontSize(kind === 'enter' ? 20 : 16)
        .padding(kind === 'enter' ? 0 : { left: 8, right: 8, top: 10, bottom: 10 })
        .minFontSize(16)
        .maxFontSize(24)
        .fontWeight(kind === 'number' ? FontWeight.Normal : FontWeight.Medium)
        .fontColor(kind === 'enter' ? Color.White : (kind === 'second' && this.secondActive ? Color.White : $r('app.color.primary_text')));
    }
    .height(42)
    .layoutWeight(1)
    .borderRadius(6)
    .borderWidth(1)
    .borderColor($r('app.color.button_outline'))
    .justifyContent(FlexAlign.Center)
    .backgroundColor(
      kind === 'enter' ? $r('app.color.accent_color') :
      (kind === 'second' && this.secondActive) ? $r('app.color.accent_color') :
        kind === 'number' ? $r('app.color.key_background') :
      $r('app.color.function_background')
    )
    .onClick(() => { this.handleKey(label, kind); })
    .accessibilityText(label);
  }

  // ============ 主 build ============

  build() {
    Column() {
      if (this.isDocked) {
        // 宽屏：左右分栏
        Row() {
          Column() {
            this.graphCanvas();
          }
          .width('65%')
          .height('100%');

          Column() {
            this.expressionInputArea();
            Blank();
            this.categoryRow();
            this.scientificKeyboard();
          }
          .width('35%')
          .height('100%')
          .backgroundColor(Color.Transparent)
        }
        .layoutWeight(1)
        .width('100%');
      } else {
        // 窄屏：根据 viewMode 切换
        if (this.viewMode === 'graph') {
          this.graphCanvas();
        } else {
          Column() {
            this.expressionInputArea();
            Blank();
            this.categoryRow();
            this.scientificKeyboard();
          }
          .layoutWeight(1)
          .width('100%');
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .onAreaChange((_oldValue: Area, _newValue: Area) => {
      const widthBreakpoint = this.getUIContext().getWindowWidthBreakpoint();
      this.isDocked = widthBreakpoint === WidthBreakpoint.WIDTH_MD ||
        widthBreakpoint === WidthBreakpoint.WIDTH_LG ||
        widthBreakpoint === WidthBreakpoint.WIDTH_XL;
    });
  }

  // ============ 绘图逻辑 ============

  private drawGraph(): void {
    const ctx = this.canvasContext;
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w === 0 || h === 0) return;

    ctx.clearRect(0, 0, w, h);
    this.drawGrid(ctx, w, h);

    if (!this.isValid) return;

    // 检测是否为不等式
    const isIneq = this.engine.detectInequality(this.expression);
    if (isIneq) {
      this.drawInequalityRegion(ctx, w, h);
    } else {
      this.drawCurve(ctx, w, h);
    }
  }

  /**
   * 绘制不等式区域（网格点填充）
   */
  private drawInequalityRegion(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const vp = this.viewport;
    const dotSpacing = 8; // 每 8 像素一个采样点
    const dotSize = 2;

    ctx.fillStyle = '#0063B1';

    for (let px = 0; px < w; px += dotSpacing) {
      for (let py = 0; py < h; py += dotSpacing) {
        // 屏幕坐标转世界坐标
        const worldX = vp.xMin + (px / w) * (vp.xMax - vp.xMin);
        const worldY = vp.yMax - (py / h) * (vp.yMax - vp.yMin);

        // 判断是否满足不等式
        if (this.engine.evaluateInequalityAt(worldX, worldY)) {
          ctx.fillRect(px, py, dotSize, dotSize);
        }
      }
    }

    // 绘制边界线
    const op = this.engine.getInequalityOperator();
    if (op === '<=' || op === '>=') {
      // 实线
      ctx.setLineDash([]);
    } else {
      // 虚线
      ctx.setLineDash([5, 5]);
    }
    ctx.strokeStyle = '#0063B1';
    ctx.lineWidth = 2;
    ctx.beginPath();

    // 绘制边界曲线（将不等式改为等式）
    for (let px = 0; px <= w; px += 2) {
      const x = vp.xMin + (px / w) * (vp.xMax - vp.xMin);
      const y = this.engine.evaluateAt(x);
      if (!isNaN(y) && isFinite(y)) {
        const sy = this.worldToScreenY(y, h);
        if (px === 0) {
          ctx.moveTo(px, sy);
        } else {
          ctx.lineTo(px, sy);
        }
      }
    }
    ctx.stroke();
    ctx.setLineDash([]);
  }

  private drawGrid(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const vp = this.viewport;
    const xStep = this.calculateStep(vp.xMax - vp.xMin);
    const yStep = this.calculateStep(vp.yMax - vp.yMin);

    // 次网格线
    ctx.strokeStyle = '#E5E5E5';
    ctx.lineWidth = 1;

    const xStart = Math.ceil(vp.xMin / xStep) * xStep;
    ctx.font = '12px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'top';

    // 垂直网格线 + x 轴标签
    for (let x = xStart; x <= vp.xMax; x += xStep) {
      const sx = this.worldToScreenX(x, w);
      ctx.beginPath();
      ctx.moveTo(sx, 0);
      ctx.lineTo(sx, h);
      ctx.stroke();

      const label = this.formatTick(x);
      if (x !== 0 && label !== '') {
        const axisY = (vp.yMin <= 0 && vp.yMax >= 0)
          ? Math.min(Math.max(this.worldToScreenY(0, h) + 4, 2), h - 16)
          : 2;
        ctx.fillStyle = '#858585';
        ctx.fillText(label, sx, axisY);
      }
    }

    // 水平网格线 + y 轴标签
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    const yStart = Math.ceil(vp.yMin / yStep) * yStep;
    for (let y = yStart; y <= vp.yMax; y += yStep) {
      const sy = this.worldToScreenY(y, h);
      ctx.beginPath();
      ctx.moveTo(0, sy);
      ctx.lineTo(w, sy);
      ctx.stroke();

      const label = this.formatTick(y);
      if (y !== 0 && label !== '') {
        const axisX = (vp.xMin <= 0 && vp.xMax >= 0)
          ? Math.min(Math.max(this.worldToScreenX(0, w) - 6, 22), w - 2)
          : w - 2;
        ctx.fillStyle = '#858585';
        ctx.fillText(label, axisX, sy);
      }
    }

    // 坐标轴
    ctx.strokeStyle = '#666666';
    ctx.lineWidth = 1.5;

    if (vp.yMin <= 0 && vp.yMax >= 0) {
      const yZero = this.worldToScreenY(0, h);
      ctx.beginPath();
      ctx.moveTo(0, yZero);
      ctx.lineTo(w, yZero);
      ctx.stroke();
    }

    if (vp.xMin <= 0 && vp.xMax >= 0) {
      const xZero = this.worldToScreenX(0, w);
      ctx.beginPath();
      ctx.moveTo(xZero, 0);
      ctx.lineTo(xZero, h);
      ctx.stroke();
    }

    // 原点标 0
    if (vp.xMin <= 0 && vp.xMax >= 0 && vp.yMin <= 0 && vp.yMax >= 0) {
      ctx.fillStyle = '#666666';
      ctx.textAlign = 'right';
      ctx.textBaseline = 'top';
      ctx.fillText('0', this.worldToScreenX(0, w) - 4, this.worldToScreenY(0, h) + 4);
    }

    // x / y 轴名
    ctx.fillStyle = '#333333';
    ctx.font = 'italic 14px sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'bottom';
    ctx.fillText('x', w - 4, (vp.yMin <= 0 && vp.yMax >= 0) ? this.worldToScreenY(0, h) - 6 : h - 4);
    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    ctx.fillText('y', (vp.xMin <= 0 && vp.xMax >= 0) ? this.worldToScreenX(0, w) + 6 : 4, 4);
  }

  private formatTick(value: number): string {
    if (Math.abs(value) < 1e-9) return '';
    if (Number.isInteger(value)) return value.toString();
    return parseFloat(value.toFixed(4)).toString();
  }

  private drawCurve(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    const vp = this.viewport;
    const samples = Math.floor(w / 2);
    const xStep = (vp.xMax - vp.xMin) / samples;

    ctx.strokeStyle = this.curveColor();
    ctx.lineWidth = 2;
    ctx.beginPath();

    let penDown = false;

    for (let i = 0; i <= samples; i++) {
      const x = vp.xMin + i * xStep;
      const y = this.engine.evaluateAt(x);

      if (isNaN(y) || !isFinite(y) || y < vp.yMin - 100 || y > vp.yMax + 100) {
        penDown = false;
        continue;
      }

      const sx = this.worldToScreenX(x, w);
      const sy = this.worldToScreenY(y, h);

      if (!penDown) {
        ctx.moveTo(sx, sy);
        penDown = true;
      } else {
        ctx.lineTo(sx, sy);
      }
    }

    ctx.stroke();
  }

  private worldToScreenX(worldX: number, canvasWidth: number): number {
    const vp = this.viewport;
    return ((worldX - vp.xMin) / (vp.xMax - vp.xMin)) * canvasWidth;
  }

  private worldToScreenY(worldY: number, canvasHeight: number): number {
    const vp = this.viewport;
    return canvasHeight - ((worldY - vp.yMin) / (vp.yMax - vp.yMin)) * canvasHeight;
  }

  private calculateStep(range: number): number {
    const rawStep = range / 10;
    const magnitude = Math.pow(10, Math.floor(Math.log10(rawStep)));
    const normalized = rawStep / magnitude;
    let step: number;
    if (normalized < 1.5) {
      step = 1;
    } else if (normalized < 3) {
      step = 2;
    } else if (normalized < 7) {
      step = 5;
    } else {
      step = 10;
    }
    return step * magnitude;
  }

  private handlePinch(scale: number): void {
    const vp = this.pinchStartViewport;
    const centerX = (vp.xMin + vp.xMax) / 2;
    const centerY = (vp.yMin + vp.yMax) / 2;
    const xRange = (vp.xMax - vp.xMin) / scale;
    const yRange = (vp.yMax - vp.yMin) / scale;

    this.viewport = new Viewport(
      centerX - xRange / 2, centerX + xRange / 2,
      centerY - yRange / 2, centerY + yRange / 2
    );
    this.drawGraph();
  }

  private handlePan(offsetX: number, offsetY: number): void {
    const vp = this.panStartViewport;
    const xShift = -(offsetX / this.canvasWidth) * (vp.xMax - vp.xMin);
    const yShift = (offsetY / this.canvasHeight) * (vp.yMax - vp.yMin);

    this.viewport = new Viewport(
      vp.xMin + xShift, vp.xMax + xShift,
      vp.yMin + yShift, vp.yMax + yShift
    );
    this.drawGraph();
  }
}

/**
 * 视口类：定义绘图区域的世界坐标范围
 */
export class Viewport {
  xMin: number;
  xMax: number;
  yMin: number;
  yMax: number;

  constructor(xMin: number, xMax: number, yMin: number, yMax: number) {
    this.xMin = xMin;
    this.xMax = xMax;
    this.yMin = yMin;
    this.yMax = yMax;
  }
}
