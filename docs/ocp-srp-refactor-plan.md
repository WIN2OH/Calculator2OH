# OCP / SRP 评估与改良计划

> 评估对象：`HomoCalc/entry/src/main/ets`（HarmonyOS 端，共 66 个 ArkTS 文件）。
> 评估方法：静态阅读 + 规模度量 + 最近提交的改动面统计。
> 判定标准：
> - **OCP（开闭原则）** 用「新增一个需求要改几处」度量——理想情况是新文件 + 一张登记表；
> - **SRP（单一职责）** 用「这个单元有几个变更理由」度量——理想情况是一个单元对一类需求负责。
>
> 本计划只做**结构改良**，不改行为。所有阶段以 `entry/src/test/` 现有 33 个套件 / 380 个用例为回归基线。

---

## 1. 结论摘要

| 维度 | 评分 | 判断 |
|------|------|------|
| OCP（引擎/数据层） | 7/10 | 运算注册表、单位/货币数据表是教科书式实现 |
| OCP（功能扩展轴） | 3/10 | 「加一种函数分析」「加一种模式」都要改中央 switchboard |
| SRP（页面层） | 3/10 | `Index.ets`、`GraphingView.ets` 是典型上帝组件 |
| SRP（模型层） | 6/10 | 引擎纯净、可 Node 测试；但 `SymbolicAnalysisProvider` 职责混杂 |
| 可验证性（重构前提） | 6/10 | 380 个引擎用例很强，但页面层零自动化、无 CI |

**一句话结论**：这个项目的底层抽象（运算表、单位表、Provider 接口、AnalysisPresenter）已经具备良好的可扩展骨架，问题集中在**两个中央派发点**——`SymbolicAnalysisProvider.analyze()` 的 9 段线性 if 链，和 `Index.ets` 的 8 个模式分支。这两处正是最近 5 次提交反复修改的地方，属于典型的「散弹式修改」（shotgun surgery），应优先治理。

**最近 5 次提交的改动面**（`git log -5 --oneline`）：

```
1585de2 feat: 函数分析支持 π 吸收斜率与分配律嵌套参数…
0d0d1c8 feat: 函数分析支持 ln/log/exp 复合 ±c 精确平移…
1d5beea feat: e/√n 斜率支持弧度相位混合，复合 ln/exp 支持内层相位平移
64fa7d2 feat: 三角斜率支持 e 与 √n 无理数单位…
ecc2ee0 feat: 六个三角函数支持 π 吸收斜率…
```

5 次提交全部是「给分析器增加一族可分析形态」，每次都同时改 `Types` 判据、`TrigAnalysis`/`CompositeLogExpAnalysis`、`SymbolicAnalysisProvider` 的编排逻辑和对应测试。这说明当前的分析器扩展方式是**修改既有代码**，而不是**新增代码**。

---

## 2. 现状度量

| 文件 | 行数 | 主要职责 | 变更热度 |
|------|------|----------|----------|
| `pages/GraphingView.ets` | 2897 | 方程列表 UI、画布渲染、平移/缩放/追踪、菜单、分析面板、设置面板、分享图 | 高 |
| `pages/Index.ets` | 1558 | 8 个模式的全部状态、导航、快捷键、主题/语言持久化、历史/内存面板 | 高 |
| `model/cas/TrigAnalysis.ets` | 1440 | 三角参数形态识别 + 族计算 + 文本排版 | 高 |
| `model/CalculatorEngine.ets` | 1014 | 标准/科学输入状态机、表达式模式、F-E 输入、格式化、历史、内存 | 低（稳定） |
| `model/cas/CompositeLogExpAnalysis.ets` | 714 | ln/log/exp 复合形态分析 | 高 |
| `model/cas/SymbolicAnalysisProvider.ets` | 488 | 前置校验 + 预算 + 分派 + 有理函数分析 + 兜底补全 | 高 |
| `pages/AnalysisPresenter.ets` | 455 | 分析结果 → 面板条目（职责单一，样板） | 中 |

`Index.ets` 另外还有：**84 个 `@State`**、**81 处 `MODE_*` 常量引用**、约 30 个 `handle*/sync*/dispatch*` 方法。

---

## 3. OCP 评估

### 3.1 做得对的地方（应保留并复制）

| 位置 | 模式 | 为什么好 |
|------|------|----------|
| `model/CalculatorEngine.ets:100-134` `registerOperations()` | 运算注册表（`unaryOps` / `binaryOps` Map） | 新增一元/二元运算只登记一行，按键派发与表达式求值自动支持；文件头注释已明确这一契约 |
| `model/UnitConverterEngine.ets`、`model/CurrencyData.ets` | 数据表驱动 | 新增单位/币种是表项，无分支 |
| `model/cas/AnalysisProvider.ets:10-15` | 接口隔离 | UI 只依赖 `FunctionAnalysisProvider`，符号/数值实现可替换 |
| `pages/AnalysisPresenter.ets` | 展示与语义分离 | Provider 只输出区间/点/代码，文案与排版集中在一处 |
| `pages/EngineText.ets`、`model/cas/Types.ets` 的错误常量 | 稳定令牌 | 模型层不依赖 `$r`，可在 Node 下测试 |
| `model/HistoryMemoryCapable.ets` | 能力接口 | 标准/科学与程序员模式共用历史/内存语义 |
| `pages/ConverterShared.ets`、`model/InputBuffer.ets` | 公共管道 | 单位/货币两个转换器共享键盘与输入编辑 |

### 3.2 违反点（按影响排序）

#### A. `SymbolicAnalysisProvider.analyze()` 的线性派发链（高）

`HomoCalc/entry/src/main/ets/model/cas/SymbolicAnalysisProvider.ets:217-253`：

```ts
if (node !== null && options.trigUnit === 'rad') {
  const trig = analyzeSimpleTrig(node);
  if (trig !== null) return trig;
}
if (node !== null) {
  const elementary = analyzeElementary(node);
  if (elementary !== null) return elementary;
  const inverse = analyzeInverse(node);            // …共 9 个硬编码调用
  ...
}
```

问题：

1. **新增一族可分析形态必须改 provider**：新增文件 + `import` + 在链中插入 + 决定插入位置，共 5–6 处编辑，且没有编译期约束提醒你漏了哪一步。
2. **顺序是隐式契约**：`analyzeElementary` 先于有理函数路径执行，意味着「哪一族先命中」决定了最终文本形态。当前顺序只存在于代码行序里，没有测试锁定；重排一次就可能悄悄改变 12 个面板条目。
3. **职责混杂**：这个方法同时做前置校验（不等式字符、非 x 变量、预算）、化简、常数特判、9 族分派、数值兜底、兜底后的二次补全（定义域/零点/奇偶/渐近线/周期/极值）。是 8 个变更理由压在一个方法里。
4. **有理函数是唯一没有外置的族**：`applySymbolic` / `applyAsymptotes` / `domainExcluding` / `polynomialParity`（`SymbolicAnalysisProvider.ets:92-152`、`333-487`）都留在 provider 内，而三角、根式、对数却各有独立文件——同一抽象层次的处理方式不一致。

#### B. 模式路由（高）

`pages/Index.ets` 中新增一个模式（例如「矩阵」或「BMI」）需要改：

1. `import` 新视图；
2. 新增一组 `@State`（当前共 84 个，全部平铺在 Index）；
3. 新增 `handleXxxKey` / `syncXxxState`；
4. `build()` 的 `if/else if` 视图链（`:701-921`）；
5. `dispatchShortcut()` 的 `switch`（`:355-374`）；
6. `activeEngine()` / `activeHistoryEngine()`（`:172-183`）；
7. `restoreLastPage()` / `persistUiState()`（`:265-320`）；
8. `MODE_DESCRIPTORS` 表项（这一处是数据驱动，属于做得对的部分）。

即约 9 处编辑，且全是「加分支」而非「加文件」。`MODE_DESCRIPTORS` 只解决了侧边栏**展示**的开放性问题，没有解决**行为**的开放性问题。

#### C. 图形方程类型派发（中）

`pages/GraphingView.ets:2466-2482`：

```ts
if (item.isInequality) { this.drawInequalityRegion(...) }
else if (item.isEquality) { this.drawEqualityCurve(...) }
else if (!isNaN(item.verticalX)) { this.drawVerticalLine(...) }
else if (!isNaN(item.horizontalY)) { this.drawHorizontalLine(...) }
else { this.drawCurve(...) }
```

方程「种类」用隐式的哨兵字段（`verticalX`/`horizontalY` 是否为 NaN）表达，而不是显式枚举，既违反 OCP 也违反「让非法状态不可表示」。新增极坐标/参数方程/散点图必须同时改解析（`reparseEquation`）、渲染派发、追踪采样三处。AGENTS.md 已知差距里的「parametric equations」「point tracing」正好落在这里。

#### D. 文本/错误令牌映射（低，但容易扩散）

- `pages/EngineText.ets:9-18`：`switch` 三个错误令牌；
- `pages/AnalysisPresenter.ets:55-69`：四个错误码的 if 链；
- `pages/AnalysisPresenter.ets:72-...`：13 个特性位的 `if ((bits & FEATURE_X) !== 0)` 链。

新增一个错误类型或特性位要改 2–3 个文件 + 两份资源。建议合并成「令牌 → 资源」的单一表。

#### E. 引擎选择与历史选择（低）

`Index.ets:172-183` 用 `currentMode === MODE_SCIENTIFIC ? … : …` 选择引擎实例。属于 B 的从属问题，随 B 一起解决。

---

## 4. SRP 评估

### 4.1 做得好的地方

- `model/` 下所有引擎无 ArkUI 依赖，可在 Node 下直接跑；`getSnapshot()` 风格返回值让状态可断言。
- `AnalysisPresenter` 把「数学文本 + 资源标题 + 条目顺序」从 Provider 中剥离，是页面层唯一职责清晰的模块。
- `FunctionPlotterEngine`、`DateCalcEngine`、`UnitConverterEngine` 各自只做数学/换算，UI 通过 `@Prop` 拿预格式化结果（如货币汇率行由 `Index` 传入，视图不持有引擎）。
- `ConverterShared` / `InputBuffer` 把两个转换器的重复键盘逻辑收敛成一处。

### 4.2 违反点

#### A. `Index.ets` —— 上帝组件（高）

1558 行、84 个 `@State`、8 个模式的业务状态与视图状态混在一起。变更理由至少有 6 个：

1. 某个计算器的业务逻辑变化（如历史语义）；
2. 导航/侧边栏布局变化；
3. 主题/语言持久化变化；
4. 键盘快捷键变化；
5. 窗口适配（`isDocked`/`isUltraWide`/置顶）变化；
6. 新增一个模式。

后果：任何一处小改动都要在 1500 行的文件里定位；页面层没有单元测试，只能靠设备点击验证；`@State` 数量让 ArkUI 的刷新范围难以推理（任一状态变化都可能触发大范围重建）。

#### B. `GraphingView.ets` —— 渲染 + 交互 + 面板（高）

2897 行，一个 struct 内至少 6 个职责：

| 职责 | 代表成员 | 规模 |
|------|----------|------|
| 画布渲染 | `drawGraphInternal:2452`、`drawGrid:2628`、`drawEqualityCurve:2519`、`strokeFunctionCurve:2738` | ~500 行 |
| 坐标/视口数学 | `worldToScreenX/Y`、`calculateStep`、`scaleRange` | ~80 行 |
| 手势/输入 | `handleGraphMouse`、`handleGraphTouch`、`handleGraphAxis`、`handlePinch`/`handlePan` | ~150 行 |
| 追踪 | `traceMode`、`updateTraceMarker:975`、`findNearestCurvePoint:992`、`formatTraceLabel` | ~120 行 |
| 方程列表 UI | 同文件第一个 struct（`:113-465`，`EquationItem` 行、样式弹窗） | ~350 行 |
| 面板/菜单 | `analysisPanel:1819`、`graphSettingsPanel`、三个键盘菜单 builder | ~700 行 |
| 分享 | `shareGraphImage:842` | ~50 行 |

AGENTS.md「推荐下一步」第 1 条已经点名要拆 `drawGraph`，本计划把它升级为「渲染 + 追踪 + 面板」三拆。

#### C. `SymbolicAnalysisProvider` —— 编排 + 策略 + 实现（中高）

除 3.2.A 的分派问题外，它还承担：预算策略（`nodeCount`、`maxNodes`、`maxMillis` 在 4 处重复检查）、兜底增强策略（`fallback` 分支里又串了 6 个可选分析）、以及有理函数的全部实现。理想形态是 <150 行的编排器，只做「门禁 → 管道 → 兜底」。

#### D. `TrigAnalysis.ets` —— 形态识别 + 族数学 + 文本（中）

1440 行里混了三类关注点：AST 形态识别（`linearSlope`、`phaseCoefficient`、π 吸收/分配律变体）、周期族计算、原版逐字对齐的文本拼接。每次「支持新斜率/新相位形式」都要同时改这三层。可拆为 `TrigArgument`（形态 → 参数对象）+ `TrigFamilyText`（参数 → 文本），族计算留在中间层。

#### E. `onAnalyzeEquation` 重复预算策略（低）

`GraphingView.ets:1785-1795` 在 UI 侧又做了一次 `Date.now() - startedAt > options.maxMillis` 判断，注释写明是「兜底」——策略归属不清，Provider 内部已有同类检查。预算应由 Provider 唯一负责，UI 只处理返回的 `ANALYSIS_ERROR_TOO_COMPLEX`。

#### F. `CalculatorEngine` —— 可接受的债务（暂不动）

1014 行、承担输入状态机/表达式模式/F-E 输入/格式化/历史/内存。但：运算表已解耦、`ExprEvaluator` 已独立成类、现有 380 个用例覆盖它、历史语义是用户指定的产品行为。**结论：本轮不动**，P1 正确性优先，避免在无页面级测试时动核心引擎。等阶段 3 的页面拆分完成后，再评估把历史/内存抽成 `CalculationHistory` 协作者。

---

## 5. 改良计划

### 总原则

1. **行为不变**：每阶段结束跑 `node HomoCalc/tools/run-tests.mjs`、`devecocli check lint`、`devecocli build`，UI 改动另做设备验证。
2. **测试先行**：改结构之前先写「锁定现状」的测试（characterization test），尤其是分派顺序这种隐式契约。
3. **按「变更热点 × 风险」排序**：先 CAS（纯 TS、可 Node 测试、最近改动最频繁），再图形渲染（可截图验证），最后 Shell（ArkUI 状态最敏感）。
4. **一次一个模式/一族**：不接受「顺手把 8 个模式一起迁」的提交。
5. **不引入新依赖、不做 DI 容器、不做动态插件加载**（ArkTS 静态限制）。

### 阶段 0 —— 基线与护栏（0.5–1 人日）

| 任务 | 产出 | 验收 |
|------|------|------|
| 记录基线度量 | 本文件第 2 节表格 + `@State`/`MODE_*` 计数 | 数据可复现（命令见附录 B） |
| 写分派顺序测试 | `entry/src/test/CasDispatchOrder.test.ets`：对 12 个代表性表达式断言命中的族（可通过返回文本的族特征区分，如周期族含 `n₁`） | 新增用例全绿 |
| 写「族 → 样例表达式」表驱动测试 | 每个 `analyzeXxx` 一个必中样例与一个必不中样例 | 覆盖 9 个族 |
| 建 CI/预推送脚本 | 把 lint + build + `run-tests.mjs` 串成一个脚本（AGENTS.md 已知差距 #6） | 一条命令跑完三件事 |

> 阶段 0 是后续所有重构的安全网。**没有它就不要开始阶段 1。**

**阶段 0 状态（2026-11-24 完成）**

| 任务 | 产出 | 状态 |
|------|------|------|
| 分派顺序 + 族覆盖测试 | `HomoCalc/entry/src/test/CasDispatchOrder.test.ets`（6 个用例：27 条表达式的唯一命中、7 条面板文本锁定、初等/根式/对数边界、rational 兜底、角度制守卫、错误门禁） | ✅ |
| 一站式验证脚本 | `HomoCalc/tools/verify.mjs`（`--tests` / `--skip-lint` / `--skip-build`） | ✅ |
| 回归基线 | 380 → **386** 用例全绿；lint 0 error（4 个既有 warning）；build 成功 | ✅ |
| 文档契约 | AGENTS.md 增补 verify 用法与分派契约说明；测试计数同步为 34 套件 / 386 用例 | ✅ |

> 阶段 1 的验收直接复用这套护栏：规则表改造后 `CasDispatchOrder` 必须保持全绿，且
> `matchingFamilies()` 的唯一命中语义不允许退化为「多族同时命中」。

### 阶段 1 —— CAS 管道化（2–3 人日，收益最高）

目标：把「9 段 if 链」变成「有序规则表」，Provider 从 488 行降到 ~150 行（实际 166 行，含注释）。

新增 `model/cas/AnalysisRule.ets`：

```ts
export class AnalysisRule {
  readonly name: string;
  private readonly runner: (node: ExprNode, options: AnalysisOptions) => GraphAnalysisData | null;
  constructor(name: string, runner: AnalysisRunner);
  analyze(node: ExprNode, options: AnalysisOptions): GraphAnalysisData | null;
}
```

单方法契约（命中返回结果、否则 null）直接复用了原有 `analyzeXxx` 的语义，不需要 `matches` + `analyze` 两段调用，也避免同一表达式被计算两次。

新增 `model/cas/AnalysisPipeline.ets`：

- `run(node, options)` 按注册顺序执行，全部不命中返回 null；
- `ruleNames()` 返回顺序快照，供测试断言；
- `createDefaultAnalysisPipeline()` 是唯一注册表，数组顺序逐字复制原 if 链。

实际落地与计划草案的差异：

- 规则用「名字 + 执行体函数」的通用类，而不是 9 个 `XxxRule` 类——分析器文件与现有测试零改动；
- 有理函数不是规则（需要表达式原文与数值底稿），抽成 `RationalAnalysis.ets` 的 `analyzeRationalExpression()`，在管道之后调用；
- 数值兜底的符号增强抽成 `FallbackEnrichment.ets`，根容差工具抽成 `AnalysisMath.ets`；
- 预算检查收敛为 `budgetError()`，分析与化简后各调一次。

验收（已完成）：

- Provider 内不再调用任何族分析器（`grep "analyze(SimpleTrig|Elementary|…)"` 为 0），只调用管道、有理函数与兜底增强；
- 阶段 0 的顺序测试通过，并新增 `CasAnalysisPipeline.test.ets` 锁定规则名与注册顺序；
- 389 个用例全绿；lint 0 error；build 成功；
- 新增一族的成本 = 1 个新文件 + 1 行登记（外加测试表一行）。

行为保持的额外验证：把 `HEAD` 的旧 provider 与新实现放在同一份模型树上，对 60 组表达式/选项做逐字段投影对比，结果完全一致（`IDENTICAL: 60 runs`）。

风险与对策：分派顺序重排会改变文本。对策：`AnalysisPipeline` 的数组顺序**逐字复制**当前 if 链顺序，并在注释里写明「顺序即优先级」；`CasDispatchOrder` + `CasAnalysisPipeline` 两套测试锁定。


### 阶段 2 —— 图形渲染与面板拆分（3–4 人日）

目标：`GraphingView.ets` 从 2897 行降到 <1000 行，渲染逻辑可脱离 ArkUI 单测。

| 新模块 | 内容 | 依赖 |
|--------|------|------|
| `model/graph/GraphRenderer.ets` | `drawGrid`/`drawCurve`/`drawEqualityCurve`/`drawInequalityRegion`/`drawVerticalLine`/`drawHorizontalLine`/`strokeFunctionCurve`/`formatTick`/`calculateStep`，入参 `(ctx, viewport, equations, theme, lineWidth)` | 仅 `CanvasRenderingContext2D` 类型 + 现有 token/engine |
| `model/graph/ViewportTransform.ets` | `worldToScreenX/Y`、`screenToWorldX/Y`、`scaleRange` | 无 |
| `pages/graph/EquationRow.ets` | 现 `:113-465` 的方程行 struct | `EquationItem` |
| `pages/graph/GraphMenus.ets` | 三角/不等式/函数键盘菜单 builder | 现 `trigLabel`/`ineqLabel`/`funcLabel` |
| `pages/graph/GraphSettingsPanel.ets` | 范围/线宽/主题设置 | `Viewport` |
| `pages/graph/TraceController.ets` | 追踪状态机 + 最近点 + 标签格式化 | 采样缓存 |
| `pages/graph/AnalysisPanel.ets` | 现 `analysisPanel` + `onAnalyzeEquation` | `FunctionAnalysisProvider`、`AnalysisPresenter` |

同时把 3.2.C 的隐式种类改成显式枚举：

```ts
export enum EquationKind { Curve, VerticalLine, HorizontalLine, Equality, Inequality }
```

`EquationItem` 增加 `kind: EquationKind`（解析时确定），渲染派发从「哨兵字段判断」变成 `switch (item.kind)`；再进一步可升级为 `Map<EquationKind, EquationDrawer>` 注册表，为极坐标/参数方程留口。

验收：

- `GraphingView.ets` 只保留：`@State`、生命周期、手势入口、组装；
- 设备回归清单：绘图、平移、双指缩放、坐标轴拖动、追踪、分享图、不等式着色、设置面板、分析面板、表达式↔图形视图切换；
- 与 Windows 参考截图对比无视觉回归（`devecocli ui screenshot`）。

风险：ArkUI `@Builder` 不能跨 struct 自由复用；拆出的面板必须是独立 `@Component` + 回调 props。`GraphRenderer` 必须是普通类（不能用 `@Builder`），否则无法在 Node 下测试。先做 `GraphRenderer`，它是纯函数式收益最大的一块。

**阶段 2 进度（第 1 批完成，2026-11-24）**

| 模块 | 产出 | 状态 |
|------|------|------|
| `model/graph/GraphRenderer.ets` | 网格/坐标轴/曲线/隐式等式/不等式绘制，输入 `GraphRenderInput`，输出追踪缓存 | ✅ |
| `model/graph/ViewportTransform.ets` | 世界↔屏幕变换、1-2-5 网格步长、刻度文本 | ✅ |
| `model/graph/Viewport.ets`、`PlottableEquation.ets` | 视口与渲染视图接口；`EquationKind` 显式种类常量 | ✅ |
| `pages/graph/EquationModel.ets`、`EquationRow.ets` | 方程数据类 + 输入行组件（从页面迁出） | ✅ |
| `GraphingView.ets` | 2897 → **2109** 行；渲染改为调用 renderer，方程种类改用 `kind` 派发 | ✅ |

**第 2 批完成（同日，2026-11-24）**

| 模块 | 产出 | 状态 |
|------|------|------|
| `model/graph/TraceLocator.ets` | 最近曲线点定位 + 坐标文本（纯函数，5 个用例） | ✅ |
| `model/graph/GraphKeyboardModel.ets` | 三角/不等式/函数菜单标签、2ⁿᵈ 显示与 token 映射（4 个用例） | ✅ |
| `pages/graph/AnalysisPanel.ets` | 分析面板组件（@Prop + onClose，展示与计算分离） | ✅ |
| `pages/graph/GraphCategoryMenu.ets` | 三角/不等式/函数浮层组件（@Prop 状态 + 回调） | ✅ |
| `GraphingView.ets` | 2109 → **1793** 行 | ✅ |
| 绘图设置面板 | 范围输入用 `$$` 双向绑定，随 @State/焦点流一起拆出为 `GraphSettingsPanel.ets` | ✅（第 3 批） |

**第 3 批完成（同日，2026-11-24）**

| 模块 | 产出 | 状态 |
|------|------|------|
| `pages/graph/GraphSettingsPanel.ets` | 范围输入（本地 `$$` 状态 + 焦点/错误态）、单位、线宽、主题；`@Prop @Watch(viewport)` 回填，校验后只回传新视口 | ✅ |
| `GraphingView.ets` | 1793 → **1413** 行；删除 9 个范围/菜单相关 `@State` 与全部范围校验逻辑 | ✅ |
| 自定义汇率源设置 | 按产品决定移除：`SettingsView` 的「汇率更新源」卡片、`Index` 的 `currencyRateSource` 与保存逻辑、`AppPreferences.saveRateSource`、7 种语言的 4 条文案 | ✅（产品变更） |

验证：413 个用例全绿；lint 0 error；build 成功；模拟器实测：设置面板随两次缩放回填 `-2.5/2.5`、输入 `2.55` 后父视口同步、角度制切换、线宽 4 生效、关闭面板后曲线变粗；设置页只剩外观/语言/关于；货币「更新汇率」在固定源下刷新成功（`更新于 2026/11/24 8:02`）。

验证：413 个用例全绿；lint 0 error（新增 2 条与既有同类 `@Builder` 性能提示）；build 成功；模拟器实测三角浮层 2ⁿᵈ 切换、不等式菜单插入、函数菜单插入、分析面板（`sin⁻¹(x)` 的 `x ∈ [-1, 1]` / `y ∈ [-π/2, π/2]`）均正常。

> 行为保持的关键点：`drawGraphInternal` 的坐标/采样逻辑原样迁入 renderer；方程种类从「NaN 哨兵 + else-if」改成显式常量，解析分支一一对应。踩坑记录：ArkUI 自定义组件必须写在 `@Builder` 内，直接写在 `bindPopup` 的箭头函数里会编译成普通函数调用，运行时崩溃 `class constructor cannot called without 'new'`（已修复并记入 AGENTS.md）。


### 阶段 3 —— Shell 拆分（4–5 人日）

目标：`Index.ets` 从 1558 行 / 84 `@State` 降到 <700 行 / <30 `@State`。

设计（需要在实现前做一个 0.5 人日的 ArkUI 观察机制 spike）：

1. `pages/shell/ModeController.ets` 定义接口：

```ts
export interface ModeController {
  readonly key: string;
  handleKey(label: string, kind: string): void;
  handleShortcut(action: string): boolean;
  persist(): ModePersistedState;      // 接 restoreLastPage/persistUiState
  restore(state: ModePersistedState): void;
  supportsHistoryPane(): boolean;
}
```

2. 每个模式一个 `model/modes/XxxMode.ets`：持有引擎 + 业务字符串（纯 TS，可 Node 测试），实现 `ModeController`；
3. 跨模式切换要保留输入状态（当前行为），所以会话对象必须由 Shell 持有、不能随分支销毁：`pages/shell/ModeSessionStore.ets` 用 `@Observed` 类包装 `model/modes/` 的控制器，子组件用 `@ObjectLink` 绑定；
4. `build()` 保留一个视图分支，但只做「按 key 取会话并挂子组件」；
5. 主题/语言/窗口/置顶/历史面板状态抽到 `pages/shell/AppChrome.ets`；`Preferences` 读写全部收进 `utils/UiStateStore.ets`；
6. 历史/内存面板的交互逻辑（`:1058-1091` 标准/科学，`:1152-1185` 程序员）语义相同、落点不同，收敛为一个 `HistoryPaneController`，两个模式各持一个实例。

验收：

- 新增一个空壳模式只需：新 `ModeController` 文件 + `MODE_DESCRIPTORS` 一行 + 会话 store 一行（≤3 处，且都是新增）；
- 8 个模式逐一切换、切换后状态保留、重启恢复上次模式/分类/币种对；
- `Index.ets` 无 `handleUnitKey`/`handleProgrammerKey` 之类的模式业务方法。

风险：ArkUI V1 的 `@Observed`/`@ObjectLink` 只能观察一层属性；嵌套对象需要逐层 `@Observed`。若 spike 证明会话对象方案在 `SideBarContainer` + 条件渲染下不稳定，退化方案是「每个模式一个独立 `@Component`，状态用 `AppStorage`/`LocalStorage` 持久化到页面级」，仍能达成 Index 瘦身目标。

**进展（2026-11-24）**

| 批次 | 内容 | 结果 |
|------|------|------|
| 3A 控制器层 | `model/modes/` 新增 `CalculatorModeController`、`ProgrammerModeController`、`UnitModeController`、`DateModeController`、`CurrencyModeController`；`pages/shell/ModeCatalog.ets` 收口模式常量/描述符/标题/可恢复判断 | ✅ |
| Index 去引擎 | Index 不再直接持有 5 个引擎；历史/记忆经 `HistoryMemoryCapable` 统一到 `activeHistoryTarget()`，删除 8 个 `prog*` 重复方法；删除 5 个从未被读取的 `@State`（`memory`/`pendingOperator`/`storedValue`/`waitingForOperand`/`showModeMenu`） | ✅ |
| 3B 页面框架 | `pages/shell/AppSideBar.ets`（目录渲染 + 选中态 + 分类条目）与 `pages/shell/AppHeader.ets`（品牌行/返回/标题/置顶/绘图视图/历史按钮）从 `Index.build()` 抽出，动作全部回调上行 | ✅ |
| 3C-1 Shell 管线 | `model/ModeKeys.ets`（模式 key 数据化，脱离带 `$r` 的目录）；`model/modes/ShortcutRouter.ets`（`ShortcutTargets` 落点表 + 按模式路由，纯 TS 可单测）；`pages/shell/UiStateStore.ets`（主题/恢复/持久化/汇率缓存的 Preferences 编排，恢复期抑制写回） | ✅ |
| 3C-2 模式面板 | `pages/modes/UnitPane.ets`、`DatePane.ets`、`CurrencyPane.ets`：各自持有渲染镜像与交互状态，挂载时从控制器快照恢复（切模式不丢输入）；外部输入经 `syncTick` 计数触发重同步；货币在线刷新与缓存写入随面板下沉 | ✅ |
| 3C-3 计算器/程序员面板 | `pages/modes/CalculatorPane.ets`（标准/科学共用，按 `mode` 选控制器）、`ProgrammerPane.ets`：渲染镜像与快捷键外的交互状态下沉；会话数据经 `onSessionChanged` 上抛给停靠 `HistoryPanel`，快捷键改动经 `syncTick` 重同步；`CalculatorModeController.getAngleMode()` 补足重挂载所需快照 | ✅ |
| 门禁 | 新增 `ModeControllers.test.ets` 12 例、`ShortcutRouter.test.ets` 10 例（分派落点/非法键/设置页阻断/进制门禁），总数 434；lint 0 error、build 成功；模拟器回归标准/科学/程序员/转换器/日期/货币/设置 + 冷启动恢复 + 面板状态保持 + 程序员记忆经 sheet「记忆」tab 回读 + 模式往返后输入保持 | ✅ |

Index 行数：1543 → 1312（3A）→ **1150**（3B）→ **990**（3C-1）→ **744**（3C-2）→ **516**（3C-3），`@State` 41 → **20**，`MODE_*` 引用 23 处（剩余为每模式一条路由分支，属数据化目录的边界）。目标「Index < 700 行」已达成。

### 阶段 4 —— 收口与防回归（1–2 人日）

1. **令牌表化**：`EngineText` 与 `AnalysisPresenter` 的错误码/特性位改成 `Map<string, Resource>` 与位掩码数组表，新增项只加一行；
2. **方程式绘制注册表**：`Map<EquationKind, EquationDrawer>`，为极坐标/参数方程预留；
3. **AGENTS.md 补「新增模式 / 新增分析族」检查单**（模板文件 + 必改点清单），把 OCP 契约写进文档；
4. **架构不变量测试**：
   - 规则表非空且顺序与预期一致；
   - 每个注册的 `AnalysisRule` 对「必中样例」返回非 null；
   - 每条模式控制器对「必响应按键」有断言。
5. **度量对比**：把第 2 节表格填上「改后」列，作为本计划完成标志。

---

## 6. 排期与依赖

```
阶段 0 (0.5–1d)  ──►  阶段 1 (2–3d)  ──►  阶段 4 部分（令牌表，可并行）
        │
        └──────────►  阶段 2 (3–4d)  ──►  阶段 3 (4–5d)  ──►  阶段 4 收口
```

- 阶段 1 与阶段 2 无代码依赖，可由两人并行（CAS 与图形渲染互不触碰）。
- 阶段 3 依赖阶段 2 完成（否则在 2897 行文件里改状态会互相冲突）。
- 总计约 **10–15 人日**；若只做阶段 0+1（收益/成本比最高），约 **3–4 人日**，即可让「新增一族分析」从 6 处编辑降到 2 处。

### 每阶段交付物

| 阶段 | 提交粒度 | 必附内容 |
|------|----------|----------|
| 0 | `test: 锁定分析器分派顺序与族覆盖` | 基线度量、CI 脚本 |
| 1 | `refactor: 分析器改为有序规则管道` | 前后行数、顺序测试、一族试点 |
| 2 | `refactor: 拆出图形渲染/追踪/面板模块` | 设备回归清单、截图对比 |
| 3 | `refactor: 模式状态与 Shell 解耦` | 8 模式切换/恢复录像或截图、新增模式成本演示 |
| 4 | `docs: 扩展检查单与架构不变量` | 度量对比表 |

---

## 7. 度量与跟踪

| 指标 | 现状 | 目标 | 阶段 1 后 | 阶段 3 后 |
|------|------|------|-----------|-----------|
| `Index.ets` 行数 | 1558 | < 700 | 1558 | **516** |
| `Index.ets` `@State` 数 | 84 | < 30 | 84 | **20** |
| `Index.ets` `MODE_*` 引用 | 81 | < 20（其余进描述符/控制器） | 81 | **23** |
| `GraphingView.ets` 行数 | 2897 | < 1000 | **1413**（阶段 2 三批后） |
| `SymbolicAnalysisProvider.ets` 行数 | 488 | < 200 | **166** |
| 新增一族分析的分析器编辑点 | 5–6 处 | 2 处（新文件 + 登记） | **2 处** |
| 新增一个模式的编辑点 | ~9 处 | ≤ 3 处 | ~9 处 |
| 页面层自动化测试 | 0 | 渲染纯函数 + 模式控制器可 Node 测试 | 0 |

---

## 8. 明确不做的事

1. **不动 `CalculatorEngine` 的内部结构**（见 4.2.F）——除非阶段 0 的 CI 已稳定运行且有页面级回归手段。
2. **不引入依赖注入容器/装饰器框架**：ArkTS + ArkUI V1 下收益不抵复杂度，接口 + 构造参数足够。
3. **不把 `MODE_DESCRIPTORS` 改成「数据表自动生成组件」**：ArkUI 无法从数据表返回任意组件，强行做只会得到一个更难读的工厂；目标是「Shell 里一个分支 + 控制器解耦」，不是「零分支」。
4. **不做分析器动态插件加载**：ArkTS 无动态 import，规则表必须是显式静态数组。
5. **不为重构而重命名公共类型**（`GraphAnalysisData`/`AnalysisItem`/`CalculatorSnapshot`）——它们是 UI 契约，改名只会制造无意义 diff。

---

## 附录 A：目标结构草图

```
model/
  cas/
    AnalysisProvider.ets        # 接口（不变）
    AnalysisRule.ets            # 已落地：单方法规则契约（name + runner）
    AnalysisPipeline.ets        # 已落地：有序规则表 + run() + 唯一注册表
    SymbolicAnalysisProvider.ets# 已落地：门禁 + 管道 + 有理函数 + 兜底（166 行）
    RationalAnalysis.ets        # 已落地：从 provider 迁出的有理函数分析
    FallbackEnrichment.ets      # 已落地：数值兜底的符号增强
    AnalysisMath.ets            # 已落地：根容差/排序/去重
    TrigAnalysis.ets            # 可选：拆 TrigArgument / TrigFamilyText
    …
  graph/
    GraphRenderer.ets           # 新增：纯绘制
    ViewportTransform.ets       # 新增：坐标变换
  modes/
    StandardMode.ets            # 新增：标准/科学控制器
    ProgrammerMode.ets          # 新增
    ConverterMode.ets           # 新增
    …
pages/
  Index.ets                     # Shell（导航 + 组装 + 主题/语言）
  shell/
    ModeController.ets          # 新增：控制器接口
    ModeSessionStore.ets        # 新增：跨模式会话保留
    AppChrome.ets               # 新增：标题栏/侧边栏/置顶
  graph/
    EquationRow.ets             # 新增
    GraphMenus.ets              # 新增
    GraphSettingsPanel.ets      # 新增
    TraceController.ets         # 新增
    AnalysisPanel.ets           # 新增
```

## 附录 B：基线与验证命令

```bash
# 度量（仓库根）
for f in HomoCalc/entry/src/main/ets/pages/Index.ets \
         HomoCalc/entry/src/main/ets/pages/GraphingView.ets \
         HomoCalc/entry/src/main/ets/model/cas/SymbolicAnalysisProvider.ets; do
  echo "$f $(wc -l < "$f")"
done
grep -c '@State' HomoCalc/entry/src/main/ets/pages/Index.ets
grep -o 'MODE_[A-Z]*' HomoCalc/entry/src/main/ets/pages/Index.ets | wc -l

# 回归
node HomoCalc/tools/run-tests.mjs
cd HomoCalc && devecocli check lint entry/src/main/ets && devecocli build
```
