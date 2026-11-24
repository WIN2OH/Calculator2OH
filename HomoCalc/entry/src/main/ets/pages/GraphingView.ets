import { TIPS_NO_ARROW } from '../utils/Tips';
import { FunctionPlotterEngine, Token } from '../model/FunctionPlotterEngine';
import { resStr } from '../utils/ResourceText';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { KeyCode } from '@kit.InputKit';
import { systemShare } from '@kit.ShareKit';
import { AnalysisItem, AnalysisGridRow, AnalysisOptions, ANALYSIS_ERROR_TOO_COMPLEX } from '../model/cas/Types';
import { FunctionAnalysisProvider } from '../model/cas/AnalysisProvider';
import { SymbolicAnalysisProvider } from '../model/cas/SymbolicAnalysisProvider';
import { presentAnalysis, presentAnalysisError, presentTooComplexNotice } from './AnalysisPresenter';
import { initializeInputMode, markTouchInput, shouldPersistRowActions } from '../utils/InputMode';
import { EQUATION_COLORS, EquationItem, MAX_EQUATIONS } from './graph/EquationModel';
import { EquationRow } from './graph/EquationRow';
import { EquationKind } from '../model/graph/PlottableEquation';
import { Viewport } from '../model/graph/Viewport';
import { GraphRenderInput, GraphRenderer } from '../model/graph/GraphRenderer';
import {
  screenToWorldX as transformScreenToWorldX,
  screenToWorldY as transformScreenToWorldY,
  worldToScreenX as transformWorldToScreenX,
  worldToScreenY as transformWorldToScreenY,
} from '../model/graph/ViewportTransform';

/**
 * 函数绘图页 - 按原版 Windows Calculator「绘图」模式重构
 *
 * 支持多条函数曲线同时绘制（Windows EquationInputArea 的多行方程列表）。
 * 每条方程拥有独立颜色、可见性开关、删除按钮。
 *
 * 窄屏：顶部标题栏 + 视图模式切换（图形 / f_x）+ Canvas 或 表达式键盘
 * 宽屏（isDocked）：左侧 Canvas（55%）+ 右侧 表达式输入 + 键盘（45%）
 */

@Component
export struct GraphingView {
  @Prop isDocked: boolean = false;
  @Prop viewMode: string = 'graph'; // 'graph' | 'expression'
  onToggleViewMode: (mode: string) => void = (_mode: string) => {};
  /** 缩放命令通道：Index 生成唯一请求串（'in-序号'/'out-序号'），@Watch 触发画布缩放 */
  @Prop @Watch('onZoomRequest') zoomRequest: string = '';
  @State equations: EquationItem[] = [];
  @State activeEquationId: number = 0;
  @State analysisEquationId: number = -1;
  @State analysisItems: AnalysisItem[] = [];
  @State analysisError: string = '';
  /** 方程行操作按钮是否常驻（无鼠标，或本次会话已使用触摸） */
  @State persistentRowActions: boolean = true;
  /** 触摸画布时递增，驱动方程行退出编辑态 */
  @State exitEditingToken: number = 0;
  /** 分析引擎：有理函数走符号路径，其余表达式回退数值采样 */
  private analysisProvider: FunctionAnalysisProvider = new SymbolicAnalysisProvider();
  @State secondActive: boolean = false; // 2nd 功能键（预留）
  @State showTrigMenu: boolean = false;
  @State showIneqMenu: boolean = false;
  @State showFuncMenu: boolean = false;
  @State trigShift: boolean = false;
  @State trigHyp: boolean = false;
  @State viewport: Viewport = new Viewport(-10, 10, -10, 10);
  // ===== 绘图选项设置 =====
  @Prop appTheme: string = 'system';
  @State showGraphSettings: boolean = false;
  @State setXMin: string = '-10';
  @State setXMax: string = '10';
  @State setYMin: string = '-10';
  @State setYMax: string = '10';
  @State setXMinError: boolean = false;
  @State setXMaxError: boolean = false;
  @State setYMinError: boolean = false;
  @State setYMaxError: boolean = false;
  /** 1=弧度 2=角度 3=百分度 */
  @State trigUnit: number = 1;
  @State lineWidth: number = 2;
  /** 线条粗细下拉菜单展开状态 */
  @State showLineWidthMenu: boolean = false;
  /** 下拉按钮实测宽度：菜单与其同宽 */
  @State lineWidthButtonWidth: number = 0;
  /** true=跟随应用主题，false=始终浅色 */
  @State matchAppTheme: boolean = false;
  private nextId: number = 1;
  private engine: FunctionPlotterEngine = new FunctionPlotterEngine();
  private graphRenderer: GraphRenderer = new GraphRenderer(this.engine);
  private canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private panStartViewport: Viewport = new Viewport(-10, 10, -10, 10);
  private pinchStartViewport: Viewport = new Viewport(-10, 10, -10, 10);
  /** 分享图像进行中标记，防止重复触发 */
  private isSharingGraph: boolean = false;
  /** 追踪模式（分析工具）：开启后指针由鼠标/方向键/拖动控制，点击画布退出 */
  @State traceMode: boolean = false;
  /** 最近点标记：屏幕坐标 + 坐标文本，null 时不显示 */
  @State traceMarker: TraceMarker | null = null;
  /** 当前聚焦的范围输入框（-1 表示无），驱动焦点高亮 */
  @State focusedRangeField: number = -1;
  /** 指针数学坐标（追踪模式与 hover 共用） */
  private tracePointerX: number = 0;
  private tracePointerY: number = 0;
  private hasTracePointer: boolean = false;
  /** y=f(x) 曲线采样缓存（数学坐标），随 drawGraph 重建 */
  private curveSamples: number[][] = [];
  /** 隐式曲线（marching squares）线段缓存（屏幕像素 x1,y1,x2,y2），随 drawGraph 重建 */
  private traceSegments: number[][] = [];
  private panLastOffsetX: number = 0;
  private panLastOffsetY: number = 0;

  aboutToAppear(): void {
    // 初始一行：供输入
    this.addEquation('');
    this.activeEquationId = this.equations[0].id;
    // 先按安全策略常驻，查询到鼠标后（且未发生过触摸）再恢复 hover
    this.persistentRowActions = shouldPersistRowActions();
    initializeInputMode().then(() => {
      this.persistentRowActions = shouldPersistRowActions();
    });
  }

  aboutToDisappear(): void {
    // 清理高精度重绘定时器，避免组件销毁后回调访问失效的画布
    if (this.idleRedrawTimer >= 0) {
      clearTimeout(this.idleRedrawTimer);
      this.idleRedrawTimer = -1;
    }
  }

  // ============ 方程列表管理 ============

  private addEquation(text: string = ''): void {
    if (this.equations.length >= MAX_EQUATIONS) return;
    const colorIndex = (this.equations.length) % EQUATION_COLORS.length;
    const item = new EquationItem(this.nextId++, text, colorIndex, this.equations.length + 1);
    this.equations.push(item);
    this.reparseEquation(item);
  }

  /**
   * 回车确认：焦点与高亮转移到下一项；
   * 若已是最后一项且有内容，则追加空白行并转移过去。
   */
  private advanceToNextEquation(): void {
    const idx = this.equations.findIndex((e: EquationItem) => e.id === this.activeEquationId);
    if (idx < 0) return;
    const nextIdx = idx + 1;
    if (nextIdx < this.equations.length) {
      // 下一项已存在，直接转移
      this.activeEquationId = this.equations[nextIdx].id;
      this.requestFocusTo(this.equations[nextIdx].id);
    } else if (nextIdx >= MAX_EQUATIONS) {
      // 已达上限，不再追加
    } else {
      // 最后一项，追加空白行并转移
      this.addEquation('');
      const last = this.equations[this.equations.length - 1];
      this.activeEquationId = last.id;
      this.requestFocusTo(last.id);
    }
  }

  private requestFocusTo(id: number): void {
    try {
      focusControl.requestFocus('equationInput' + id.toString());
    } catch (_e) {
      // 忽略：组件可能尚未挂载
    }
  }

  private getEquation(id: number): EquationItem | undefined {
    return this.equations.find((e: EquationItem) => e.id === id);
  }

  private getActiveEquation(): EquationItem | undefined {
    return this.getEquation(this.activeEquationId);
  }

  private deleteEquation(id: number): void {
    if (this.equations.length <= 1) {
      // 至少保留一行，清空内容而非删除
      const only = this.getEquation(id);
      if (only) {
        only.text = '';
        only.caret = 0;
        only.valid = false;
        only.tokens = [];
        this.reparseEquation(only);
      }
      this.drawGraph();
      return;
    }
    this.equations = this.equations.filter((e: EquationItem) => e.id !== id);
    if (this.activeEquationId === id && this.equations.length > 0) {
      this.activeEquationId = this.equations[this.equations.length - 1].id;
    }
    this.drawGraph();
  }

  /** 解析单条方程：优先不等式 → 等式（含 y）→ x/y=常数 → 普通函数 */
  private reparseEquation(item: EquationItem): void {
    const isIneq = this.engine.detectInequality(item.text);
    if (isIneq) {
      item.kind = EquationKind.Inequality;
      item.isInequality = true;
      item.isEquality = false;
      item.inequalityOp = this.engine.getInequalityOperator();
      item.valid = true;
      item.tokens = [];
      item.leftTokens = this.engine.getLeftTokens();
      item.rightTokens = this.engine.getRightTokens();
      item.eqLeftTokens = [];
      item.eqRightTokens = [];
      item.verticalX = NaN;
      item.horizontalY = NaN;
      return;
    }
    item.isInequality = false;
    item.inequalityOp = '';
    item.leftTokens = [];
    item.rightTokens = [];

    const isEquality = this.engine.detectEquality(item.text);
    if (isEquality) {
      item.kind = EquationKind.Equality;
      item.isEquality = true;
      item.valid = this.engine.parseEquality(item.text);
      item.tokens = [];
      item.eqLeftTokens = this.engine.getEqLeftTokens();
      item.eqRightTokens = this.engine.getEqRightTokens();
      item.verticalX = NaN;
      item.horizontalY = NaN;
      return;
    }

    item.isEquality = false;
    item.eqLeftTokens = [];
    item.eqRightTokens = [];

    // x = 常数（垂直线）
    const vx = this.engine.detectVerticalLine(item.text);
    if (!isNaN(vx)) {
      item.kind = EquationKind.VerticalLine;
      item.valid = true;
      item.verticalX = vx;
      item.horizontalY = NaN;
      return;
    }

    // y = 常数（水平线）
    const hy = this.engine.detectHorizontalLine(item.text);
    if (!isNaN(hy)) {
      item.kind = EquationKind.HorizontalLine;
      item.valid = true;
      item.verticalX = NaN;
      item.horizontalY = hy;
      return;
    }

    // 普通函数
    item.kind = EquationKind.Curve;
    item.verticalX = NaN;
    item.horizontalY = NaN;
    item.tokens = this.engine.parseToTokens(item.text);
    item.valid = this.engine.validateTokens(item.tokens);
  }

  // ============ 回调：方程行编辑 ============

  private onEquationEdited(id: number): void {
    const item = this.getEquation(id);
    if (!item) return;
    this.reparseEquation(item);
    this.drawGraph();
  }

  private onEquationCaret(id: number, caret: number): void {
    const item = this.getEquation(id);
    if (item) item.caret = caret;
  }

  private onEquationFocus(id: number): void {
    this.activeEquationId = id;
  }

  private onEquationBlur(_id: number): void {
    // 失焦时不需要转移焦点；仅靠回车键驱动
  }

  private onEquationToggleVisible(id: number): void {
    const item = this.getEquation(id);
    if (!item) return;
    item.visible = !item.visible;
    this.drawGraph();
  }

  private onEquationDelete(id: number): void {
    this.deleteEquation(id);
  }

  // ============ 键盘处理（作用于当前活跃方程） ============

  /** 程序化修改 item.text 后恢复输入框光标：框架会把光标重置到末尾，
   *  且选中事件会将 item.caret 覆盖为末尾。重渲染与光标重置的时序不确定，
   *  故分多帧重试 caretPosition，期间 pendingCaret 保持锁定，稳定后解除。 */
  private restoreCaretAfterEdit(item: EquationItem): void {
    const target = item.pendingCaret;
    const tryRestore = (retries: number): void => {
      if (item.pendingCaret < 0) return;
      item.controller.caretPosition(target);
      if (retries > 0) {
        setTimeout(() => { tryRestore(retries - 1); }, 50);
      } else {
        item.pendingCaret = -1;
      }
    };
    setTimeout(() => { tryRestore(4); }, 0);
  }

  /** 在活跃方程的 caret 处插入 token；
   *  左括号类 token（sqrt(、log( 等以及 ( 键）一律自动补全右括号并把光标留在括号内，
   *  连续按 log 即得到 log(log(log()))；')' 始终直接插入 */
  private appendToActive(token: string): void {
    if (token === '') return;
    const item = this.getActiveEquation();
    if (!item) return;
    const pos = Math.max(0, Math.min(item.caret, item.text.length));
    const closesBracket = token.endsWith('(');
    const before = item.text.substring(0, pos);
    const after = item.text.substring(pos);
    item.text = before + token + (closesBracket ? ')' : '') + after;
    item.caret = pos + token.length;
    item.pendingCaret = item.caret;
    this.reparseEquation(item);
    this.drawGraph();
    this.restoreCaretAfterEdit(item);
  }

  private clearActive(): void {
    const item = this.getActiveEquation();
    if (!item) return;
    item.text = '';
    item.caret = 0;
    item.pendingCaret = 0;
    item.valid = false;
    item.tokens = [];
    this.drawGraph();
    this.restoreCaretAfterEdit(item);
  }

  private backspaceActive(): void {
    const item = this.getActiveEquation();
    if (!item || item.text.length === 0) return;
    const pos = Math.max(0, Math.min(item.caret, item.text.length));
    if (pos === 0) return;
    item.text = item.text.substring(0, pos - 1) + item.text.substring(pos);
    item.caret = pos - 1;
    item.pendingCaret = item.caret;
    this.reparseEquation(item);
    this.drawGraph();
    this.restoreCaretAfterEdit(item);
  }

  private confirmExpression(): void {
    this.equations.forEach((e: EquationItem) => this.reparseEquation(e));
    // 回车：焦点与高亮自动转移到下一项（原版行为）
    this.advanceToNextEquation();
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
      case '=': return '=';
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
      this.clearActive();
      return;
    }
    if (kind === 'backspace') {
      this.backspaceActive();
      return;
    }
    if (kind === 'second') {
      this.secondActive = !this.secondActive;
      return;
    }
    this.appendToActive(this.keyboardTokenFor(label));
  }

  // ============ 视图控制 ============

  private resetView(): void {
    this.viewport = new Viewport(-10, 10, -10, 10);
    this.drawGraph();
  }

  /**
   * 分享当前函数图像：画布截图 → PNG → 写入缓存目录 → 系统分享面板。
   * 图像为当前画布所见内容（含网格、坐标轴与全部可见函数曲线）。
   */
  private async shareGraphImage(): Promise<void> {
    if (this.isSharingGraph) return;
    this.isSharingGraph = true;
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const resMgr = getContext(this).resourceManager;
      const pixelMap: image.PixelMap =
        this.canvasContext.getPixelMap(0, 0, this.canvasContext.width, this.canvasContext.height);
      const packer: image.ImagePacker = image.createImagePacker();
      const pngData: ArrayBuffer = await packer.packToData(pixelMap, { format: 'image/png', quality: 100 });
      packer.release();
      pixelMap.release();

      // 覆盖写入缓存文件，分享面板将该文件交给接收方
      const filePath: string = ctx.cacheDir + '/graph_share.png';
      const file: fileIo.File =
        fileIo.openSync(filePath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, pngData);
      fileIo.closeSync(file);

      // 用 fileUri 生成应用文件 URI（裸沙箱路径会被分享面板拦截），UTD 按扩展名精确推导
      const utdTypeId: string =
        utd.getUniformDataTypeByFilenameExtension('.png', utd.UniformDataType.IMAGE);
      const record: systemShare.SharedRecord = {
        utd: utdTypeId,
        uri: fileUri.getUriFromPath(filePath),
        title: resStr(resMgr, $r('app.string.graph_share_image_title'))
      };
      const controller: systemShare.ShareController = new systemShare.ShareController(
        new systemShare.SharedData(record));
      await controller.show(ctx, {});
    } catch (err) {
      console.error(`Failed to share graph image: ${JSON.stringify(err)}`);
      try {
        this.getUIContext().getPromptAction().showToast({
          message: resStr(getContext(this).resourceManager, $r('app.string.graph_share_image_failed'))
        });
      } catch (_toastErr) {
        // 提示不可用时静默
      }
    } finally {
      this.isSharingGraph = false;
    }
  }

  // ============ 最近点追踪（移植 Windows 计算器分析工具） ============

  /** 切换追踪模式：开启时指针置于视口中心，焦点移到画布以接收方向键 */
  private toggleTraceMode(): void {
    this.traceMode = !this.traceMode;
    if (this.traceMode) {
      this.tracePointerX = (this.viewport.xMin + this.viewport.xMax) / 2;
      this.tracePointerY = (this.viewport.yMin + this.viewport.yMax) / 2;
      this.hasTracePointer = true;
      this.updateTraceMarker();
      this.getUIContext().getFocusController().requestFocus('graphCanvasArea');
    } else {
      this.traceMarker = null;
    }
  }

  /** 退出追踪模式并清除标记 */
  private exitTraceMode(): void {
    if (!this.traceMode) return;
    this.traceMode = false;
    this.traceMarker = null;
  }

  /** 鼠标事件：hover/移动更新指针；追踪模式下点击画布退出 */
  private handleGraphMouse(event: MouseEvent): void {
    if (event.action === MouseAction.Move || event.action === MouseAction.Hover) {
      this.tracePointerX = this.screenToWorldX(event.x);
      this.tracePointerY = this.screenToWorldY(event.y);
      this.hasTracePointer = true;
      this.updateTraceMarker();
    } else if (event.action === MouseAction.Press && this.traceMode) {
      this.exitTraceMode();
    } else if (event.action === MouseAction.LEAVE_WINDOW && !this.traceMode) {
      this.hasTracePointer = false;
      this.traceMarker = null;
    }
  }

  /** 触摸事件：按下/移动显示最近点；追踪模式下移动指针而非视角 */
  private handleGraphTouch(event: TouchEvent): void {
    if (event.touches.length === 0) return;
    const touch = event.touches[0];
    if (event.type === TouchType.Down) {
      // 触摸画布表示结束输入：收起软键盘并让方程行退出编辑态，操作按钮恢复常驻
      this.getUIContext().getFocusController().clearFocus();
      this.exitEditingToken += 1;
      this.tracePointerX = this.screenToWorldX(touch.x);
      this.tracePointerY = this.screenToWorldY(touch.y);
      this.hasTracePointer = true;
      this.updateTraceMarker();
    } else if (event.type === TouchType.Move) {
      this.tracePointerX = this.screenToWorldX(touch.x);
      this.tracePointerY = this.screenToWorldY(touch.y);
      this.updateTraceMarker();
    } else if ((event.type === TouchType.Up || event.type === TouchType.Cancel) && !this.traceMode) {
      this.hasTracePointer = false;
      this.traceMarker = null;
    }
  }

  /** 方向键移动追踪指针，Esc 退出追踪模式 */
  private handleGraphKeyEvent(event: KeyEvent): void {
    if (event.type !== KeyType.Down || !this.traceMode) return;
    const stepX = (this.viewport.xMax - this.viewport.xMin) / 40;
    const stepY = (this.viewport.yMax - this.viewport.yMin) / 40;
    switch (event.keyCode) {
      case KeyCode.KEYCODE_DPAD_LEFT:
        this.tracePointerX -= stepX;
        break;
      case KeyCode.KEYCODE_DPAD_RIGHT:
        this.tracePointerX += stepX;
        break;
      case KeyCode.KEYCODE_DPAD_UP:
        this.tracePointerY += stepY;
        break;
      case KeyCode.KEYCODE_DPAD_DOWN:
        this.tracePointerY -= stepY;
        break;
      case KeyCode.KEYCODE_ESCAPE:
        this.exitTraceMode();
        return;
      default:
        return;
    }
    this.updateTraceMarker();
  }

  /** 由指针位置计算最近曲线点并更新标记（覆盖层） */
  private updateTraceMarker(): void {
    if (!this.hasTracePointer) return;
    const point = this.findNearestCurvePoint(this.tracePointerX, this.tracePointerY);
    if (point === null) {
      this.traceMarker = null;
      return;
    }
    const sx = this.worldToScreenX(point[0], this.canvasWidth);
    const sy = this.worldToScreenY(point[1], this.canvasHeight);
    this.traceMarker = new TraceMarker(sx, sy, this.formatTraceLabel(point[0], point[1]));
  }

  /**
   * 查找所有可见曲线上距指针最近的点（屏幕像素距离）。
   * 数据源为 drawGraph 时缓存的采样点/线段，直接扫描无需重新求值。
   * 返回 [x, y] 数学坐标，无可见曲线时返回 null。
   */
  private findNearestCurvePoint(mx: number, my: number): number[] | null {
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    const px = this.worldToScreenX(mx, w);
    const py = this.worldToScreenY(my, h);
    let bestDist = Number.MAX_VALUE;
    let bestX = NaN;
    let bestY = NaN;

    // y=f(x) 曲线采样点
    for (const s of this.curveSamples) {
      const dx = this.worldToScreenX(s[0], w) - px;
      const dy = this.worldToScreenY(s[1], h) - py;
      const dist = Math.sqrt(dx * dx + dy * dy);
      if (dist < bestDist) {
        bestDist = dist;
        bestX = s[0];
        bestY = s[1];
      }
    }

    // 隐式曲线线段：点到线段投影
    for (const seg of this.traceSegments) {
      const vx = seg[2] - seg[0];
      const vy = seg[3] - seg[1];
      const len2 = vx * vx + vy * vy;
      let t = len2 > 0 ? ((px - seg[0]) * vx + (py - seg[1]) * vy) / len2 : 0;
      t = Math.max(0, Math.min(1, t));
      const qx = seg[0] + t * vx;
      const qy = seg[1] + t * vy;
      const dx = qx - px;
      const dy = qy - py;
      const dist = Math.sqrt(dx * dx + dy * dy);
      if (dist < bestDist) {
        bestDist = dist;
        bestX = this.screenToWorldX(qx);
        bestY = this.screenToWorldY(qy);
      }
    }

    // x = 常数 / y = 常数 直线
    this.equations.forEach((item: EquationItem) => {
      if (!item.visible || !item.valid) return;
      if (item.kind === EquationKind.VerticalLine) {
        if (item.verticalX < this.viewport.xMin || item.verticalX > this.viewport.xMax) return;
        const dist = Math.abs(this.worldToScreenX(item.verticalX, w) - px);
        if (dist < bestDist) {
          bestDist = dist;
          bestX = item.verticalX;
          bestY = my;
        }
      } else if (item.kind === EquationKind.HorizontalLine) {
        if (item.horizontalY < this.viewport.yMin || item.horizontalY > this.viewport.yMax) return;
        const dist = Math.abs(this.worldToScreenY(item.horizontalY, h) - py);
        if (dist < bestDist) {
          bestDist = dist;
          bestX = mx;
          bestY = item.horizontalY;
        }
      }
    });

    if (bestDist === Number.MAX_VALUE) return null;
    return [bestX, bestY];
  }

  /** 坐标提示文本：x 保留 6 位有效数字，y 保留 15 位小数（对齐 Windows 版样式） */
  private formatTraceLabel(x: number, y: number): string {
    const fx = parseFloat(x.toPrecision(6)).toString();
    return '(' + fx + ', ' + y.toFixed(15) + ')';
  }

  private worldToScreenX(worldX: number, canvasWidth: number): number {
    return transformWorldToScreenX(this.viewport, worldX, canvasWidth);
  }

  private worldToScreenY(worldY: number, canvasHeight: number): number {
    return transformWorldToScreenY(this.viewport, worldY, canvasHeight);
  }

  private screenToWorldX(screenX: number): number {
    return transformScreenToWorldX(this.viewport, screenX, this.canvasWidth);
  }

  private screenToWorldY(screenY: number): number {
    return transformScreenToWorldY(this.viewport, screenY, this.canvasHeight);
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

  /** Ctrl+加/减号命令到达：按请求串中的方向执行画布缩放（@Watch 回调） */
  private onZoomRequest(): void {
    if (this.zoomRequest.startsWith('out')) {
      this.zoomOut();
    } else if (this.zoomRequest.startsWith('in')) {
      this.zoomIn();
    }
  }

  /**
   * 以世界坐标锚点缩放视口，锚点位置缩放前后保持不动（对应原版 Grapher::ScaleRange）。
   * scale > 1 视野范围缩小（放大画面），scale < 1 视野范围扩大（缩小画面）。
   */
  private scaleRange(anchorX: number, anchorY: number, scale: number): void {
    const vp = this.viewport;
    if (this.canvasWidth === 0 || this.canvasHeight === 0 || scale <= 0 || !isFinite(scale)) return;
    // 锚点在当前视口中的相对位置（横向从左起，纵向从下起）
    const fx = (anchorX - vp.xMin) / (vp.xMax - vp.xMin);
    const fy = (vp.yMax - anchorY) / (vp.yMax - vp.yMin);
    const xRange = (vp.xMax - vp.xMin) / scale;
    const yRange = (vp.yMax - vp.yMin) / scale;
    this.viewport = new Viewport(
      anchorX - fx * xRange, anchorX - fx * xRange + xRange,
      anchorY - fy * yRange, anchorY - fy * yRange + yRange
    );
    this.drawGraph();
  }

  /** 鼠标滚轮缩放：以指针位置为锚点，带阻尼（对齐原版 Grapher::OnPointerWheelChanged） */
  private handleGraphAxis(event: AxisEvent): void {
    const raw = event.getVerticalAxisValue();
    if (raw === 0) return;
    // 原版阻尼系数：scale = 1 + |delta|/120 × 0.15（delta 以 120 为一格）
    let scale = 1 + (Math.abs(raw) / 120) * 0.15;
    if (raw < 0) {
      // 滚轮向前（远离用户）→ 放大；ArkUI 纵向轴值向下滚动为正
      scale = 1 / scale;
    }
    const anchorX = this.screenToWorldX(event.x);
    const anchorY = this.screenToWorldY(event.y);
    this.scaleRange(anchorX, anchorY, scale);
  }

  // ============ 绘图选项设置逻辑 ============

  /** 是否使用深色图形配色（跟随应用主题且应用处于深色） */
  private isDarkGraph(): boolean {
    return this.matchAppTheme && this.appTheme === 'dark';
  }

  /** 打开设置面板：紧凑模式半模态，宽屏弹窗 */
  private openGraphSettings(): void {
    this.setXMin = this.formatSettingNumber(this.viewport.xMin);
    this.setXMax = this.formatSettingNumber(this.viewport.xMax);
    this.setYMin = this.formatSettingNumber(this.viewport.yMin);
    this.setYMax = this.formatSettingNumber(this.viewport.yMax);
    this.setXMinError = false;
    this.setXMaxError = false;
    this.setYMinError = false;
    this.setYMaxError = false;
    this.showGraphSettings = true;
  }

  private formatSettingNumber(v: number): string {
    if (Number.isInteger(v)) return v.toString();
    return parseFloat(v.toFixed(6)).toString();
  }

  /** 范围字段标签（0=Xmin 1=Xmax 2=Ymin 3=Ymax） */
  private rangeLabel(which: number): Resource {
    switch (which) {
      case 0: return $r('app.string.graph_x_min');
      case 1: return $r('app.string.graph_x_max');
      case 2: return $r('app.string.graph_y_min');
      default: return $r('app.string.graph_y_max');
    }
  }

  private rangeValue(which: number): string {
    switch (which) {
      case 0: return this.setXMin;
      case 1: return this.setXMax;
      case 2: return this.setYMin;
      default: return this.setYMax;
    }
  }

  /** 非编辑状态下把当前视口回填到四个范围输入框（并清除错误态） */
  private syncRangeFieldsFromViewport(): void {
    if (this.focusedRangeField !== -1) {
      return;
    }
    this.setXMin = this.formatSettingNumber(this.viewport.xMin);
    this.setXMax = this.formatSettingNumber(this.viewport.xMax);
    this.setYMin = this.formatSettingNumber(this.viewport.yMin);
    this.setYMax = this.formatSettingNumber(this.viewport.yMax);
    this.setXMinError = false;
    this.setXMaxError = false;
    this.setYMinError = false;
    this.setYMaxError = false;
  }

  private rangeError(which: number): boolean {
    switch (which) {
      case 0: return this.setXMinError;
      case 1: return this.setXMaxError;
      case 2: return this.setYMinError;
      default: return this.setYMaxError;
    }
  }

  private setRangeValue(which: number, v: string): void {
    switch (which) {
      case 0: this.setXMin = v; break;
      case 1: this.setXMax = v; break;
      case 2: this.setYMin = v; break;
      default: this.setYMax = v; break;
    }
    this.applyRangeSettings();
  }

  /** 应用网格范围：仅当四个值都合法且 min<max 时才更新视口 */
  private applyRangeSettings(): void {
    const xMin = this.parseSetting(this.setXMin);
    const xMax = this.parseSetting(this.setXMax);
    const yMin = this.parseSetting(this.setYMin);
    const yMax = this.parseSetting(this.setYMax);

    this.setXMinError = isNaN(xMin);
    this.setXMaxError = isNaN(xMax);
    this.setYMinError = isNaN(yMin);
    this.setYMaxError = isNaN(yMax);

    if (this.setXMinError || this.setXMaxError || this.setYMinError || this.setYMaxError) {
      return;
    }
    if (xMin >= xMax || yMin >= yMax) {
      // 范围非法：标记为错误（对应 Windows 的 XError/YError）
      if (xMin >= xMax) { this.setXMinError = true; this.setXMaxError = true; }
      if (yMin >= yMax) { this.setYMinError = true; this.setYMaxError = true; }
      return;
    }

    this.viewport = new Viewport(xMin, xMax, yMin, yMax);
    this.drawGraph();
  }

  private parseSetting(text: string): number {
    const trimmed = text.trim();
    if (trimmed.length === 0) return NaN;
    const v = Number(trimmed);
    return (isFinite(v) && !isNaN(v)) ? v : NaN;
  }

  /** 重置视图（同时刷新设置面板中的四个数值） */
  private resetViewAndSettings(): void {
    this.resetView();
    this.setXMin = '-10';
    this.setXMax = '10';
    this.setYMin = '-10';
    this.setYMax = '10';
    this.setXMinError = false;
    this.setXMaxError = false;
    this.setYMinError = false;
    this.setYMaxError = false;
  }

  private setTrigUnitAndRedraw(unit: number): void {
    this.trigUnit = unit;
    this.engine.setTrigUnitMode(unit);
    this.drawGraph();
  }

  private setLineWidthAndRedraw(width: number): void {
    this.lineWidth = width;
    this.drawGraph();
  }

  /** 线条粗细下拉菜单：整行线样 + 数值 + 当前项强调描边（对齐 Windows 原版菜单形式），宽度与下拉按钮一致 */
  @Builder
  lineWidthMenu() {
    Column({ space: 2 }) {
      ForEach([1, 2, 3, 4], (w: number) => {
        Stack({alignContent:Alignment.Start}) {
          Divider()
            .strokeWidth(w)
            .color(this.lineWidth === w ? $r('app.color.accent_color') : $r('app.color.primary_text'))
            .layoutWeight(1);
          if (this.lineWidth === w) {
            Rect()
              .width(3)
              .height(18)
              .borderRadius(2)
              .fill($r('app.color.accent_color'))
              .clip(true)
              .margin({left:-11})
          }
        }
        .width('100%')
        .height(36)
        .padding({ left: 12, right: 12 })
        .borderRadius(6)
        .backgroundColor(this.lineWidth === w ? $r('app.color.active_bar_item_background') : Color.Transparent)
        .borderWidth(0)
        .onClick(() => {
          this.setLineWidthAndRedraw(w);
          this.showLineWidthMenu = false;
        })
        .accessibilityText($r('app.string.graph_a11y_line_width', w));
      }, (w: number) => 'lw' + w.toString());
    }
    .width(this.lineWidthButtonWidth > 0 ? this.lineWidthButtonWidth : 220)
    .padding(6);
  }

  private setMatchAppThemeAndRedraw(match: boolean): void {
    this.matchAppTheme = match;
    this.drawGraph();
  }

  // ============ Canvas 绘图区 ============

  @Builder
  graphCanvas() {
    Stack() {
      Canvas(this.canvasContext)
        .width('100%')
        .height('100%')
        .backgroundColor(this.isDarkGraph() ? '#1F1F1F' : '#FFFFFF')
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
        // 缩放与平移互斥竞争：双指捏合优先于单指/双指平移，避免捏合被平移判断干扰
        .gesture(
          GestureGroup(GestureMode.Exclusive,
            PinchGesture({ fingers: 2 })
              .onActionStart((_event: PinchGestureEvent) => {
                this.pinchStartViewport = new Viewport(this.viewport.xMin, this.viewport.xMax, this.viewport.yMin, this.viewport.yMax);
              })
              .onActionUpdate((event: PinchGestureEvent) => { this.handlePinch(event.scale, event.pinchCenterX, event.pinchCenterY); }),
            PanGesture()
              .onActionStart((_event: PanGestureEvent) => {
                this.panStartViewport = new Viewport(this.viewport.xMin, this.viewport.xMax, this.viewport.yMin, this.viewport.yMax);
                this.panLastOffsetX = 0;
                this.panLastOffsetY = 0;
              })
              .onActionUpdate((event: PanGestureEvent) => { this.handlePan(event.offsetX, event.offsetY); })
          )
        )
        // 追踪：鼠标 hover/移动控制指针；追踪模式下点击画布退出
        .onMouse((event: MouseEvent) => this.handleGraphMouse(event))
        .onAxisEvent((event: AxisEvent) => this.handleGraphAxis(event))
        // 追踪：触摸按下/移动显示最近点；追踪模式下移动指针
        .onTouch((event: TouchEvent) => this.handleGraphTouch(event))
        .onHover((isHover: boolean) => {
          // 鼠标离开画布时清除非追踪模式的最近点显示
          if (!isHover && !this.traceMode) {
            this.hasTracePointer = false;
            this.traceMarker = null;
          }
        });

      // 最近点标记与坐标提示（覆盖层，不拦截画布手势）
      if (this.traceMarker !== null) {
        Text(this.traceMarker.label)
          .fontSize(13)
          .fontColor($r('app.color.primary_text'))
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .backgroundColor($r('app.color.card_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor($r('app.color.button_outline'))
          .shadow({ radius: 8, color: '#33000000', offsetX: 0, offsetY: 2 })
          .position({ x: this.traceMarker.sx, y: this.traceMarker.sy })
          .markAnchor({ x: '50%', y: '100%' })
          .translate({ y: -20 })
          .hitTestBehavior(HitTestMode.None);

        Circle({ width: 12, height: 12 })
          .fill($r('app.color.accent_color'))
          .stroke(Color.White)
          .strokeWidth(2)
          .position({ x: this.traceMarker.sx, y: this.traceMarker.sy })
          .markAnchor({ x: '50%', y: '50%' })
          .hitTestBehavior(HitTestMode.None);
      }

      // 右上角工具按钮
      Row({ space: 4 }) {
        this.canvasToolButton('sys.symbol.location_north_up_left', 'select');
        this.canvasToolButton('sys.symbol.share', 'share');
        this.graphSettingsButton();
      }
      .padding(6)
      .borderRadius(8)
      .backgroundColor($r('app.color.divider_color'))
      .position({ x: '100%', y: 8 })
      .markAnchor({ x: '100%', y: 0 })
      .translate({ x: -8 });

      // 右下角缩放控制
      Column() {
        this.zoomButton('sys.symbol.plus', 'zoom-in');
        Divider().color($r('app.color.divider_color')).margin({ left: 6, right: 6 });
        this.zoomButton('sys.symbol.minus', 'zoom-out');
        Divider().color($r('app.color.divider_color')).margin({ left: 6, right: 6 });
        this.zoomButton('sys.symbol.dot_circle', 'reset');
      }
      .width(44)
      .borderRadius(8)
      .backgroundColor($r('app.color.function_background'))
      .position({ x: '100%', y: '100%' })
      .markAnchor({ x: '100%', y: '100%' })
      .translate({ x: -8, y: -8 });
    }
    .layoutWeight(1)
    .width('100%')
    // 追踪模式：画布区域持有焦点以接收方向键（进入追踪时 requestFocus）
    .id('graphCanvasArea')
    .focusable(true)
    .onKeyEvent((event: KeyEvent) => this.handleGraphKeyEvent(event));
  }

  /** 设置按钮：点击打开绘图选项面板（紧凑=半模态，宽屏=锚定弹窗） */
  @Builder
  graphSettingsButton() {
    Row() {
      SymbolGlyph($r('sys.symbol.gearshape'))
        .fontSize(18)
        .fontColor([this.showGraphSettings ? $r('app.color.accent_color') : $r('app.color.secondary_text')]);
    }
    .width(34)
    .height(34)
    .borderRadius(6)
    .backgroundColor(this.showGraphSettings ? $r('app.color.key_background') : Color.Transparent)
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.openGraphSettings(); })
    .bindTips($r('app.string.tooltip_graph_settings'), TIPS_NO_ARROW)
    .accessibilityText($r('app.string.graph_a11y_settings'));
  }

  /** 画布工具按钮 a11y 文本：按稳定 key 解析（数字 id 路径按当前语言解析）。 */
  private canvasToolA11y(toolKey: string): string {
    try {
      const mgr = getContext(this).resourceManager;
      if (toolKey === 'select') return resStr(mgr, $r('app.string.graph_a11y_select'));
      if (toolKey === 'reset') return resStr(mgr, $r('app.string.graph_a11y_reset_view'));
      if (toolKey === 'share') return resStr(mgr, $r('app.string.graph_a11y_share_image'));
    } catch (err) {
      // 资源管理器不可用时回退
    }
    return toolKey;
  }

  /** 缩放按钮 a11y 文本：按稳定 key 解析（数字 id 路径按当前语言解析）。 */
  private zoomA11y(toolKey: string): string {
    try {
      const mgr = getContext(this).resourceManager;
      if (toolKey === 'zoom-in') return resStr(mgr, $r('app.string.graph_a11y_zoom_in'));
      if (toolKey === 'zoom-out') return resStr(mgr, $r('app.string.graph_a11y_zoom_out'));
      if (toolKey === 'reset') return resStr(mgr, $r('app.string.graph_a11y_reset_view'));
    } catch (err) {
      // 资源管理器不可用时回退
    }
    return toolKey;
  }

  @Builder
  canvasToolButton(symbol: string, toolKey: string) {
    Row() {
      SymbolGlyph($r(symbol))
        .fontSize(18)
        .fontColor([(toolKey === 'select' && this.traceMode) ? Color.White : $r('app.color.secondary_text')]);
    }
    .width(34)
    .height(34)
    .borderRadius(6)
    .backgroundColor((toolKey === 'select' && this.traceMode) ? $r('app.color.accent_color') : Color.Transparent)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (toolKey === 'select') { this.toggleTraceMode(); }
      else if (toolKey === 'reset') { this.resetView(); }
      else if (toolKey === 'share') { this.shareGraphImage(); }
    })
    .bindTips(toolKey === 'share' ? $r('app.string.tooltip_share')
      : (this.traceMode ? $r('app.string.tooltip_stop_tracing') : $r('app.string.tooltip_start_tracing')), TIPS_NO_ARROW)
    .accessibilityText(this.canvasToolA11y(toolKey));
  }

  @Builder
  zoomButton(symbol: string, toolKey: string) {
    Row() {
      SymbolGlyph($r(symbol))
        .fontSize(18)
        .fontColor([$r('app.color.secondary_text')]);
    }
    .width(44)
    .height(40)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (toolKey === 'zoom-in') { this.zoomIn(); }
      else if (toolKey === 'zoom-out') { this.zoomOut(); }
      else { this.resetView(); }
    })
    // 重置按钮为移植新增控件（原版无对应按钮），提示沿用重置视图文案
    .bindTips(toolKey === 'reset' ? $r('app.string.graph_a11y_reset_view')
      : (toolKey === 'zoom-in' ? $r('app.string.tooltip_zoom_in') : $r('app.string.tooltip_zoom_out')), TIPS_NO_ARROW)
    .accessibilityText(this.zoomA11y(toolKey));
  }

  // ============ 绘图选项设置面板 ============

  @Builder
  graphSettingsPanel() {
    Scroll() {
      Column({ space: 4 }) {
        Text($r('app.string.graph_options'))
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary_text'))
          .width('100%')
          .margin({ bottom: 8 });

        // ---------- 网格 ----------
        Row() {
          Text($r('app.string.graph_grid'))
            .fontSize(12)
            .fontColor($r('app.color.secondary_text'));
          Blank();
          Row() {
            Text($r('app.string.graph_a11y_reset_view'))
              .fontSize(12)
              .fontColor($r('app.color.accent_color'));
          }
          .padding({ left: 6, right: 2, top: 2, bottom: 2 })
          .onClick(() => { this.resetViewAndSettings(); })
          .accessibilityText($r('app.string.graph_a11y_reset_view'));
        }
        .width('100%')
        .margin({ bottom: 6 });

        Row({ space: 10 }) {
          this.rangeField(0);
          this.rangeField(1);
        }
        .width('100%');

        Row({ space: 10 }) {
          this.rangeField(2);
          this.rangeField(3);
        }
        .width('100%')
        .margin({ top: 8 });

        // ---------- 单位 ----------
        Text($r('app.string.graph_units'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        Row({ space: 8 }) {
          this.unitOption(1, $r('app.string.graph_radians'));
          this.unitOption(2, $r('app.string.graph_degrees'));
          this.unitOption(3, $r('app.string.graph_grads'));
        }
        .width('100%');

        // ---------- 线条粗细 ----------
        Text($r('app.string.graph_line_width'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        // 下拉按钮：显示当前粗细线样，点击弹出菜单（对齐 Windows 原版形式）
        // bindPopup 渲染在独立浮层，锚定按钮下方，不受面板滚动裁剪与层叠顺序影响
        Row() {
          Divider()
            .strokeWidth(this.lineWidth)
            .color($r('app.color.primary_text'))
            .layoutWeight(1);
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(14)
            .fontColor([$r('app.color.secondary_text')])
            .margin({ left: 12 });
        }
        .width('100%')
        .height(36)
        .padding({ left: 12, right: 10 })
        .borderRadius(6)
        .borderWidth(1)
        .borderColor($r('app.color.button_outline'))
        .backgroundColor($r('app.color.function_background'))
        .onAreaChange((_old: Area, newArea: Area) => { this.lineWidthButtonWidth = newArea.width as number; })
        .onClick(() => { this.showLineWidthMenu = !this.showLineWidthMenu; })
        .bindPopup(this.showLineWidthMenu, {
          builder: this.lineWidthMenu(),
          placement: Placement.Bottom,
          popupColor: $r('app.color.card_background'),
          enableArrow: false,
          autoCancel: true,
          onStateChange: (e) => { this.showLineWidthMenu = e.isVisible; }
        })
        .accessibilityText($r('app.string.graph_a11y_line_width', this.lineWidth));

        // ---------- 图形主题 ----------
        Text($r('app.string.graph_theme'))
          .fontSize(12)
          .fontColor($r('app.color.secondary_text'))
          .width('100%')
          .margin({ top: 16, bottom: 6 });

        Column({ space: 8 }) {
          this.themeOption(false, $r('app.string.graph_always_light'));
          this.themeOption(true, $r('app.string.graph_match_app_theme'));
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start);
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 20 });
    }
    .width('100%')
    // 宽屏弹窗限宽，紧凑半模态占满宽度
    .constraintSize(this.isDocked ? { maxWidth: 460, maxHeight: 640 } : { maxHeight: 700 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring);
  }

  /** 网格范围输入字段：$$ 双向绑定必须内联在 TextInput 上（经 @Builder 参数传递会断开绑定） */
  @Builder
  rangeField(which: number) {
    Column({ space: 2 }) {
      Text(this.rangeLabel(which))
        .fontSize(12)
        .fontColor($r('app.color.secondary_text'))
        .width('100%');
      if (which === 0) {
        TextInput({ text: $$this.setXMin })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.accent_color') } : {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.muted_text') })
          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : {style:CancelButtonStyle.INVISIBLE})
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else if (which === 1) {
        TextInput({ text: $$this.setXMax })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.accent_color') } : {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.muted_text') })          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : {style:CancelButtonStyle.INVISIBLE})
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else if (which === 2) {
        TextInput({ text: $$this.setYMin })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.accent_color') } : {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.muted_text') })          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : {style:CancelButtonStyle.INVISIBLE})
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      } else {
        TextInput({ text: $$this.setYMax })
          .fontSize(15)
          .fontColor($r('app.color.primary_text'))
          .backgroundColor(this.rangeError(which) ? '#33EB5757' : this.focusedRangeField === which ? $r('app.color.key_background') : $r('app.color.function_background'))
          .borderRadius(6)
          .borderWidth(1)
          .borderColor(this.rangeError(which) ? Color.Red : this.focusedRangeField === which ? {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.accent_color') } : {top:$r('app.color.button_outline'),left:$r('app.color.button_outline'),right:$r('app.color.button_outline'),bottom:$r('app.color.muted_text') })          .height(40)
          .width('100%')
          .keyboardAppearance(KeyboardAppearance.IMMERSIVE)
          .cancelButton(this.focusedRangeField === which ? { style: CancelButtonStyle.INPUT } : {style:CancelButtonStyle.INVISIBLE})
          .onChange((v: string) => { this.setRangeValue(which, v); })
          .onFocus(() => { this.focusedRangeField = which; })
          .onBlur(() => { if (this.focusedRangeField === which) { this.focusedRangeField = -1; } })
          .accessibilityText(this.rangeLabel(which));
      }
    }
    .layoutWeight(1);
  }

  /** 角度单位选项：在 builder 内部直接读取 @State，保证选中态随状态刷新 */
  @Builder
  unitOption(unit: number, label: Resource) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor(this.trigUnit === unit ? Color.White : $r('app.color.primary_text'));
    }
    .height(38)
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .borderRadius(6)
    .borderWidth(this.trigUnit === unit ? 0 : 1)
    .borderColor($r('app.color.button_outline'))
    .backgroundColor(this.trigUnit === unit ? $r('app.color.accent_color') : $r('app.color.function_background'))
    .onClick(() => { this.setTrigUnitAndRedraw(unit); })
    .accessibilityText(label);
  }

  /** 图形主题选项：同样在 builder 内部读取 @State */
  @Builder
  themeOption(match: boolean, label: Resource) {
    Row({ space: 8 }) {
      Stack() {
        Circle({ width: 16, height: 16 })
          .fill(this.matchAppTheme === match ? $r('app.color.accent_color') : Color.Transparent)
          .stroke($r('app.color.button_outline'))
          .strokeWidth(1);
        if (this.matchAppTheme === match) {
          Circle({ width: 6, height: 6 })
            .fill(Color.White);
        }
      }
      .width(18)
      .height(18);

      Text(label)
        .fontSize(14)
        .fontColor($r('app.color.primary_text'));
    }
    .padding({ top: 4, bottom: 4 })
    .onClick(() => { this.setMatchAppThemeAndRedraw(match); })
    .accessibilityText(label);
  }

  // ============ 表达式列表区 ============

  /** 本地化字符串：必须走数字 id 路径才会按应用语言解析（见 utils/ResourceText.ets） */
  private res(res: Resource, a1?: string | number, a2?: string | number): string {
    try {
      return resStr(getContext(this).resourceManager, res, a1, a2);
    } catch (err) {
      return '';
    }
  }

  /** 分析面板返回按钮底色：与方程曲线颜色一致（对齐原版 KeyGraphFeaturesPanel） */
  private analysisLineColor(): string {
    const item = this.analysisItem();
    return item !== undefined ? item.color() : '#0063B1';
  }

  private onAnalyzeEquation(id: number): void {
    this.analysisEquationId = id;
    this.activeEquationId = id;
    this.analysisItems = [];
    this.analysisError = '';
    const item = this.getEquation(id);
    if (!item) {
      return;
    }
    try {
      const mgr = getContext(this).resourceManager;
      const options = new AnalysisOptions();
      const startedAt = Date.now();
      const data = this.analysisProvider.analyze(item.text, options);
      if (data.error.length > 0) {
        this.analysisError = presentAnalysisError(mgr, data.error);
        return;
      }
      // 兜底：符号路径内部只在入口检查预算，异常复杂的表达式可能事后才超时
      if (Date.now() - startedAt > options.maxMillis) {
        this.analysisError = presentAnalysisError(mgr, ANALYSIS_ERROR_TOO_COMPLEX);
        return;
      }
      this.analysisItems = presentAnalysis(mgr, data);
      const tooComplexNotice: string = presentTooComplexNotice(mgr, data.tooComplex);
      if (tooComplexNotice.length > 0) {
        this.analysisItems.push(new AnalysisItem(
          this.res($r('app.string.graph_analysis_too_complex_features')), [tooComplexNotice], []));
      }
    } catch (error) {
      this.analysisError = this.res($r('app.string.graph_analysis_error_could_not_perform'));
    }
  }

  private closeAnalysis(): void {
    this.analysisEquationId = -1;
  }

  private analysisItem(): EquationItem | undefined {
    return this.getEquation(this.analysisEquationId);
  }

  /**
   * 函数分析面板：结构对齐原版 KeyGraphFeaturesPanel.xaml
   * （顶部返回按钮 + 公式、20 号标题、12 号次要标题 + 14 号结果值的条目列表）。
   */
  @Builder
  analysisPanel() {
    Column() {
      Row() {
        Row() {
          SymbolGlyph($r('sys.symbol.arrow_left'))
            .fontSize(18)
            .fontColor([Color.White])
          Text('ƒ' + (this.analysisItem()?.index ?? 0).toString())
            .fontSize(16)
            .fontStyle(FontStyle.Italic)
            .fontColor(Color.White)
        }
        .height(40)
        .padding({ left: 8, right: 8 })
        .borderRadius(6)
        .backgroundColor(this.analysisLineColor())
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.closeAnalysis(); })
        .bindTips(this.res($r('app.string.graph_a11y_analysis_back')), TIPS_NO_ARROW)
        .accessibilityText(this.res($r('app.string.graph_a11y_analysis_back')))
        Text(this.analysisItem()?.text ?? '')
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ left: 10 })
          .accessibilityText(this.res($r('app.string.graph_analysis_equation_a11y')))
      }
      .width('100%')
      .padding({ left: 4, right: 10, top: 4, bottom: 4 })
      .backgroundColor($r('app.color.function_background'))
      .borderRadius(6)

      Text($r('app.string.graph_analysis_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.primary_text'))
        .width('100%')
        .padding({ left: 12, right: 10, top: 12 })

      if (this.analysisError.length > 0) {
        Text(this.analysisError)
          .fontSize(14)
          .fontColor($r('app.color.primary_text'))
          .width('100%')
          .padding({ left: 12, right: 10, top: 10 })
      } else {
        Scroll() {
          Column() {
            ForEach(this.analysisItems, (item: AnalysisItem) => {
              Column() {
                Text(item.title)
                  .fontSize(12)
                  .fontColor($r('app.color.secondary_text'))
                  .width('100%')
                if (item.gridRows.length > 0) {
                  ForEach(item.gridRows, (row: AnalysisGridRow) => {
                    Row() {
                      Text(row.interval)
                        .fontSize(14)
                        .fontColor($r('app.color.primary_text'))
                        .constraintSize({ minWidth: 64 })
                      Text(row.direction)
                        .fontSize(14)
                        .fontColor($r('app.color.primary_text'))
                        .margin({ left: 8 })
                    }
                    .width('100%')
                  }, (row: AnalysisGridRow) => row.interval + '|' + row.direction)
                } else {
                  ForEach(item.values, (value: string, index: number) => {
                    Text(value)
                      .fontSize(14)
                      .fontColor($r('app.color.primary_text'))
                      .width('100%')
                      .margin({ top: 2 })
                  }, (value: string, index: number) => value + '_' + index.toString())
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding({ top: 10, bottom: 10 })
              .accessibilityGroup(true)
            }, (item: AnalysisItem) => item.title)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 12, right: 10, top: 10, bottom: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .edgeEffect(EdgeEffect.Spring)
        .scrollBar(BarState.Auto)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  expressionInputArea() {
    if (this.analysisEquationId >= 0) {
      this.analysisPanel();
    } else {
      Column({ space: 8 }) {
      // 方程行列表
      ForEach(this.equations, (item: EquationItem) => {
        EquationRow({
          item: item,
          isActive: item.id === this.activeEquationId,
          isLast: this.equations.length > 0 && item.id === this.equations[this.equations.length - 1].id,
          persistentActions: this.persistentRowActions,
          exitEditingToken: this.exitEditingToken,
          onEdited: (id: number) => { this.onEquationEdited(id); },
          onCaretChange: (id: number, caret: number) => { this.onEquationCaret(id, caret); },
          onToggleVisible: (id: number) => { this.onEquationToggleVisible(id); },
          onAnalyze: (id: number) => { this.onAnalyzeEquation(id); },
          onStyleChanged: () => { this.drawGraph(); },
          onRowFocus: (id: number) => { this.onEquationFocus(id); },
          onRowBlur: (id: number) => { this.onEquationBlur(id); },
          onDelete: (id: number) => { this.onEquationDelete(id); }
        })
      }, (item: EquationItem) => item.id.toString());
    }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12, bottom: 4 });
    }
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
        Text($r('app.string.sci_trig'))
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showTrigMenu, {
        builder: () => { this.categoryMenuContent('trig'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.popup_background'),
        enableArrow: false,
        radius:8,
        systemMaterial:this.systemMaterial,
        borderLinearGradient: {direction:GradientDirection.Left,colors:[[$r('app.color.button_outline'),0]]},
        backgroundBlurStyle:BlurStyle.BACKGROUND_REGULAR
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
        Text($r('app.string.graph_category_inequality'))
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showIneqMenu, {
        builder: () => { this.categoryMenuContent('inequality'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.popup_background'),
        enableArrow: false,
        radius:8,
        systemMaterial:this.systemMaterial,
        borderLinearGradient: {direction:GradientDirection.Left,colors:[[$r('app.color.button_outline'),0]]},
        backgroundBlurStyle:BlurStyle.BACKGROUND_REGULAR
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
        Text($r('app.string.sci_func'))
          .fontSize(14)
          .fontColor($r('app.color.primary_text'));
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(12)
          .fontColor([$r('app.color.muted_text')]);
      }
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .borderRadius(6)
      .bindPopup(this.showFuncMenu, {
        builder: () => { this.categoryMenuContent('func'); },
        placement: Placement.Bottom,
        autoCancel: true,
        popupColor: $r('app.color.popup_background'),
        enableArrow: false,
        radius:8,
        systemMaterial:this.systemMaterial,
        borderLinearGradient: {direction:GradientDirection.Left,colors:[[$r('app.color.button_outline'),0]]},
        backgroundBlurStyle:BlurStyle.BACKGROUND_REGULAR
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
      case '√': return '^(1/3)';
      case 'xʸ': return '^(1/';
      case '10ˣ': return '2^';
      case 'log': return 'log(';
      case 'ln': return 'exp(';
      default: return this.tokenFor(label);
    }
  }

  @Builder
  categoryMenuContent(category: string) {
    if (category === 'trig') {
      // 三角学：左侧 2nd/hyp 切换列 + 右侧 3×2 函数网格
      Row({ space: 8 }) {
        Column({ space: 6 }) {
          Button(this.trigShift ? '2ⁿᵈ' : '⁻¹')
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor(this.trigShift ? $r('app.color.popup_highlight') : $r('app.color.popup_background'))
            .borderRadius(5)
            .borderColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .width('100%')
            .onClick(() => { this.trigShift = !this.trigShift; });
          Button('hyp')
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.popup_background'))
            .borderRadius(5)
            .borderColor(this.trigHyp ? $r('app.color.popup_highlight') : $r('app.color.button_outline'))
            .borderWidth(1)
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
              .borderColor($r('app.color.button_outline'))
              .borderWidth(1)
              .layoutWeight(1)
              .width('100%')
              .onClick(() => {
                this.appendToActive(this.trigLabel(col) + '(');
                this.showTrigMenu = false;
                this.trigShift = false;
                this.trigHyp = false;
              });
            Button(this.trigLabel(col + 3))
              .fontSize(14)
              .fontColor($r('app.color.primary_text'))
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(5)
              .borderColor($r('app.color.button_outline'))
              .borderWidth(1)
              .layoutWeight(1)
              .width('100%')
              .onClick(() => {
                this.appendToActive(this.trigLabel(col + 3) + '(');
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
    } else if (category === 'inequality') {
      Row({ space: 8 }) {
        ForEach([0, 1, 2, 3, 4], (i: number) => {
          Button(this.ineqLabel(i))
            .fontSize(16)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .height(44)
            .onClick(() => {
              this.appendToActive(this.ineqLabel(i));
              this.showIneqMenu = false;
            });
        }, (i: number) => 'ineq' + i.toString());
      }
      .padding(8)
      .width(280)
    } else {
      Row({ space: 8 }) {
        ForEach([0, 1, 2], (i: number) => {
          Button(this.funcLabel(i))
            .fontSize(14)
            .fontColor($r('app.color.primary_text'))
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(5)
            .borderColor($r('app.color.button_outline'))
            .borderWidth(1)
            .layoutWeight(1)
            .height(44)
            .onClick(() => {
              const label = this.funcLabel(i);
              if (label === '|x|') this.appendToActive('abs(');
              else if (label === '⌊x⌋') this.appendToActive('floor(');
              else if (label === '⌈x⌉') this.appendToActive('ceil(');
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
        .minFontSize(10)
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

  private handleTouchInput(event: TouchEvent): void {
    if (event.type === TouchType.Down && event.source === SourceType.TouchScreen) {
      markTouchInput();
      this.persistentRowActions = true;
      // 点击输入框外的触摸区域时退出编辑态；点击输入框会随后重新进入编辑
      this.exitEditingToken += 1;
    }
  }

  // ============ 主 build ============

  build() {
    Stack({
      alignContent: this.isDocked ? Alignment.TopEnd : Alignment.Bottom
    }) {
      Column() {
        if (this.isDocked) {
          // 宽屏：左右分栏
          Row() {
            Column() {
              this.graphCanvas();
            }
            .width('68%')
            .height('100%');

            Column() {
              Scroll(){
                this.expressionInputArea();
              }
              .align(Alignment.Top)
              .edgeEffect(EdgeEffect.Spring)
              .layoutWeight(1);
              if (this.analysisEquationId < 0) {
                Blank();
                this.categoryRow();
                this.scientificKeyboard();
              }
            }
            .width('32%')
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
              Scroll(){
                this.expressionInputArea();
              }
              .align(Alignment.Top)
              .edgeEffect(EdgeEffect.Spring)
              .layoutWeight(1);
              if (this.analysisEquationId < 0) {
                Blank();
                this.categoryRow();
                this.scientificKeyboard();
              }
            }
            .layoutWeight(1)
            .width('100%');
          }
        }
      }
      .width('100%')
      .height('100%')
      .expandSafeArea( [SafeAreaType.SYSTEM], this.isDocked ? undefined : [SafeAreaEdge.BOTTOM])
      .backgroundColor(Color.Transparent)
      .onAreaChange((_oldValue: Area, _newValue: Area) => {
        const widthBreakpoint = this.getUIContext().getWindowWidthBreakpoint();
        this.isDocked = widthBreakpoint === WidthBreakpoint.WIDTH_MD ||
          widthBreakpoint === WidthBreakpoint.WIDTH_LG ||
          widthBreakpoint === WidthBreakpoint.WIDTH_XL;
      });

      // ===== 绘图选项面板（页内浮层，随 @State 正常刷新） =====
      if (this.showGraphSettings) {
        // 半透明遮罩：点击关闭
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#30000000')
          .onClick(() => { this.showGraphSettings = false; });

        if (this.isDocked) {
          // 宽屏：右边缘对齐画布右缘（65%），顶部在工具按钮下方
          Column() {
            this.graphSettingsPanel();
          }
          .width(440)
          .position({ x: '65%', y: 96 })
          .markAnchor({ x: '100%', y: 0 })
          .translate({ x: -8 })
          .borderRadius(12)
          .backdropBlur(100)
          .backgroundColor($r('app.color.popup_background'))
          .shadow({ radius: 24, color: '#40000000', offsetX: 0, offsetY: 6 });
        } else {
          // 紧凑：底部半模态面板
          Column() {
            // 拖拽指示条
            Row()
              .width(36)
              .height(4)
              .borderRadius(2)
              .backgroundColor($r('app.color.divider_color'))
              .margin({ top: 8, bottom: 4 });

            this.graphSettingsPanel();
          }
          .width('100%')
          .height('60%')
          .borderRadius({ topLeft: 16, topRight: 16 })
          .backgroundColor($r('app.color.popup_background'))
          .backdropBlur(100)
          .clip(true)
          .shadow({ radius: 24, color: '#40000000', offsetX: 0, offsetY: -4 });
        }
      }
    }
    .width('100%')
    .height('100%')
    .onTouch((event: TouchEvent) => {
      this.handleTouchInput(event);
    });
  }

  // ============ 绘图逻辑 ============

  /** 视图停止变化后延迟触发高精度重绘的定时器 id（-1 表示未调度） */
  private idleRedrawTimer: number = -1;
  /** 高精度采样标记：交互绘制为 false（快速采样），视图静止后重绘为 true */
  private fineSampling: boolean = false;

  /** 交互触发的绘制入口：回到快速采样，绘制完成后调度高精度重绘 */
  private drawGraph(): void {
    this.fineSampling = false;
    this.drawGraphInternal();
    this.scheduleFineRedraw();
  }

  /** 视图停止变化一段时间后以高精度采样重绘一次 */
  private scheduleFineRedraw(): void {
    if (this.fineSampling) return;
    if (this.idleRedrawTimer >= 0) {
      clearTimeout(this.idleRedrawTimer);
    }
    this.idleRedrawTimer = setTimeout(() => {
      this.idleRedrawTimer = -1;
      this.fineSampling = true;
      this.drawGraphInternal();
    }, 300);
  }

  private drawGraphInternal(): void {
    const input = new GraphRenderInput(this.equations, this.viewport, this.lineWidth,
      this.fineSampling, this.isDarkGraph());
    const output = this.graphRenderer.render(this.canvasContext, this.canvasWidth, this.canvasHeight, input);
    // 画布尺寸为 0 时渲染器返回 null，保留上一帧的追踪缓存
    if (output !== null) {
      this.curveSamples = output.curveSamples;
      this.traceSegments = output.traceSegments;
    }

    // 视口变化后按当前指针刷新最近点标记；并把视口回填到范围输入框（非编辑时）
    this.updateTraceMarker();
    this.syncRangeFieldsFromViewport();
  }

  /** 双指缩放：以捏合中心为锚点缩放，保持中心下的世界坐标不动，缩放手感更自然 */
  private handlePinch(scale: number, centerX: number, centerY: number): void {
    const start = this.pinchStartViewport;
    const w = this.canvasWidth;
    const h = this.canvasHeight;
    if (w === 0 || h === 0 || scale <= 0 || isNaN(centerX) || isNaN(centerY)) return;
    // 捏合起始时中心点的世界坐标
    const anchorX = start.xMin + (centerX / w) * (start.xMax - start.xMin);
    const anchorY = start.yMax - (centerY / h) * (start.yMax - start.yMin);
    const xRange = (start.xMax - start.xMin) / scale;
    const yRange = (start.yMax - start.yMin) / scale;
    this.viewport = new Viewport(
      anchorX - (centerX / w) * xRange,
      anchorX - (centerX / w) * xRange + xRange,
      anchorY - ((h - centerY) / h) * yRange,
      anchorY - ((h - centerY) / h) * yRange + yRange
    );
    this.drawGraph();
  }

  private handlePan(offsetX: number, offsetY: number): void {
    // 追踪模式下拖动移动指针而非视角
    const dx = offsetX - this.panLastOffsetX;
    const dy = offsetY - this.panLastOffsetY;
    this.panLastOffsetX = offsetX;
    this.panLastOffsetY = offsetY;
    if (this.traceMode && this.hasTracePointer) {
      const vp = this.viewport;
      this.tracePointerX += (dx / this.canvasWidth) * (vp.xMax - vp.xMin);
      this.tracePointerY -= (dy / this.canvasHeight) * (vp.yMax - vp.yMin);
      this.updateTraceMarker();
      return;
    }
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
 * 最近点追踪标记：画布覆盖层使用的屏幕坐标与坐标文本
 */
export class TraceMarker {
  sx: number;
  sy: number;
  label: string;

  constructor(sx: number, sy: number, label: string) {
    this.sx = sx;
    this.sy = sy;
    this.label = label;
  }
}
