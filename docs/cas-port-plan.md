# 函数分析 CAS 能力移植计划

> 目标：把「函数分析」面板从数值采样升级为符号计算（CAS）驱动，使 12 个条目 — 定义域、值域、截距、极值、拐点、三类渐近线、奇偶性、单调性（以及原版的周期性 / 过于复杂提示）— 与 Windows Calculator 的 `KeyGraphFeatures` 行为对齐。
>
> 重要前提：Windows Calculator 的图形/CAS 引擎是 Microsoft 专有组件，**不在开源仓库中**（`calculator/README.md` Graphing Mode 一节明确说明），仓库只包含 UI、`src/GraphingInterfaces/` 接口和 `src/GraphingImpl/Mocks/` 模拟实现。因此这里的「移植」指**按上游接口与行为规格重建等价能力**，不是搬运源码。

主要参考文件：

- `calculator/src/GraphingInterfaces/IMathSolver.h` — `IGraphFunctionAnalysisData` 数据结构
- `calculator/src/GraphingInterfaces/IGraphAnalyzer.h`、`GraphingEnums.h` — 分析类型、奇偶性/单调性/渐近线/周期性枚举
- `calculator/src/Calculator.ViewModels/GraphingCalculator/EquationViewModel.cs` — 面板条目组装与错误文案
- `calculator/src/Calculator.ViewModels/GraphingCalculatorEnums.cs` — `KeyGraphFeaturesFlag`、`AnalysisErrorType`
- `calculator/src/Calculator/Views/GraphingCalculator/KeyGraphFeaturesPanel.xaml` — 面板版式（已对齐）
- `HomoCalc/entry/src/main/ets/pages/GraphingView.ets` — 当前实现（数值采样）
- `HomoCalc/entry/src/main/ets/model/FunctionPlotterEngine.ets` — 现有数值引擎

---

## 1. 现状与差距

### 1.1 上游能力（行为规格）

上游 `IMathSolver::Analyze(IGraphAnalyzer*)` 返回 `IGraphFunctionAnalysisData`：

| 字段 | 类型 | 说明 |
|------|------|------|
| `Domain` / `Range` | 数学字符串 | 如 `x ∈ ℝ`、`y ∈ [0, ∞)` |
| `Parity` | int | 0 未知 / 1 奇 / 2 偶 / 3 非奇非偶 |
| `PeriodicityDirection` / `PeriodicityExpression` | int / 字符串 | 周期是否存在及周期表达式 |
| `Zeros` / `YIntercept` | 数学字符串 | 如 `x = 0`、`y = 0` |
| `Minima` / `Maxima` / `InflectionPoints` | 字符串列表 | 坐标点 `(x, y)` |
| `VerticalAsymptotes` / `HorizontalAsymptotes` / `ObliqueAsymptotes` | 字符串列表 | 如 `x = 0`、`y = 0` |
| `MonotoneIntervals` | 区间→方向 | 方向 1 升 / 2 降 / 3 恒定 |
| `TooComplexFeatures` | 位掩码 | `KeyGraphFeaturesFlag`，标记计算器放弃的特征 |

错误路径：`AnalysisErrorType`（`AnalysisCouldNotBePerformed` / `AnalysisNotSupported` / `VariableIsNotX`），分别对应 `KGFAnalysisCouldNotBePerformed`、`KGFAnalysisNotSupported`、`KGFVariableIsNotX`。

分析请求本身用位掩码（`PerformAnalysisType`，Domain/Range/Parity/InterceptionPoints/CriticalPoints/Asymptotes/Monotonicity/Period），上游 UI 一次请求 `PerformAnalysisType_All`。

### 1.2 当前 HarmonyOS 实现

- `GraphingView.calculateAnalysis()`：在 x ∈ [-100, 100] 上等距采样 2000 点，用差分/变号判断截距、极值、拐点、奇偶性、单调区间；定义域只在“全部采样有定义”时给 `x ∈ ℝ`；值域用采样上下界并向 ±∞ 外推；垂直渐近线用“无定义点两侧异号”或“大幅跳变”启发式；水平/倾斜渐近线固定为“没有”。
- 面板条目、文案、版式已按 `KeyGraphFeaturesPanel.xaml` 对齐（词条取自各语言 `Resources.resw`）。
- `FunctionPlotterEngine` 仅支持 12 个函数：`sin cos tan ln log sqrt abs exp floor ceil round sign`，且 `sec/csc/cot、反三角、双曲、反双曲` 在图形键盘上可插入但解析会报 `Unknown function`——绘图本身也画不出，这是当前更基础的缺口。
- 数值基础设施（已随精度分支合入 `main`）：`model/Decimal.ets` 提供 34 位有效数字的十进制精确四则运算，显示层统一 15 位有效数字、量级 `< 1e-6` 或 `≥ 1e15` 转科学计数法；`ProgrammerEngine` 的 64 位除法已改用 `BigInt`。CAS 的精确有理数与结果格式化应复用这套约定，避免第二套数值口径。
- 三角函数单位（DEG/RAD/GRAD）只影响数值求值，分析逻辑未感知单位差异（如 `sin(x)` 的零点、周期）。

### 1.3 差距清单

| 能力 | 当前 | 目标（P0） | 依赖 |
|------|------|-----------|------|
| 定义域 | 全有定义→ℝ，否则“无法计算” | 由表达式约束精确求区间集合（分母、偶次根、对数、tan 等） | 约束分析 + 区间集合 |
| 值域 | 采样上下界 + 端点外推 | 单调分片 + 极限，输出区间/ℝ/未知 | 导数、单调性、极限 |
| 奇偶性 | 对称采样 | 符号化简 f(−x) 判定 | 化简 |
| 零点 / y 截距 | 采样插值 | 精确/数值根隔离；f(0) 精确求值 | 多项式代数、求根 |
| 极值 / 拐点 | 差分 | 解 f′=0 / f″=0，验证符号变化 | 求导、求解 |
| 垂直/水平/倾斜渐近线 | 仅垂直启发式 | 极限判定三类渐近线 | 极限、主导项 |
| 单调性 | 采样差分 | 临界点 + f′ 符号，按定义域分片 | 求导、求解、区间 |
| 周期性 | 无 | 三角函数模式匹配与周期合并 | 模式匹配、化简 |
| 过于复杂 | 无 | 节点/时间预算 + 位掩码 + 原版提示 | 预算框架、资源 |
| 非 f(x) 输入 | 统一“无法分析” | 区分 `VariableIsNotX` / `NotSupported` | 输入分类 |
| 精确形式 | 全小数 | 多项式/有理函数精确，超越情形按能力 | 精确数值表示 |
| 解析器覆盖 | 12 个函数 | 续表 + 反三角/双曲/`log_b`/`n√` 等 | AST 解析器 |

---

## 2. 目标与验收

### 2.1 优先级

- **P0（本计划主线）**：函数分析面板符号化。覆盖初等函数（多项式、有理函数、根式、指数/对数、三角/反三角、双曲、绝对值、取整、分段组合），补齐周期性、过于复杂、错误分类；数值采样仅作为求根初值与极限校验，不再直接充当结论。
- **P1（可选，P0 稳定后）**：方程/不等式求解、精确值输入输出（如 `sin(π/3) = √3/2`）、化简/因式分解能力暴露到 UI。
- **P2（远期）**：导数/积分展示、步骤化解答、参数方程分析。
- **非目标**：三维绘图、矩阵/列表运算、符号积分教学、与上游逐字符一致的数学排版（面板用纯文本数学写法）。

### 2.2 P0 验收标准

1. 核心语料（约 120 个函数，覆盖 §7.1 分类）逐条比对：定义域/值域/奇偶性/零点/截距/极值/拐点/渐近线/单调区间正确率 ≥ 95%，其中多项式与有理函数 100%。
2. 面板条目存在性、空结果文案、错误文案与上游一致；周期函数出现“周期”条目。
3. 单次分析在手机上 p90 ≤ 150 ms、最坏 ≤ 1 s；超预算返回“过于复杂”而非卡死。
4. 绘图路径零回归（现有 6 个 hypium 套件 + 图形引擎测试全绿）。
5. 所有新增用户可见文案进入 `resources/**`，ArkTS lint / build 通过。

---

## 3. 技术方案选型

### 3.1 候选

- **A. 纯 ArkTS 自研「分析型 CAS」**：在 `model/cas/` 下实现 AST、精确有理数、化简、求导、极限、方程/不等式求解子集，专门服务 KGF 面板；与现有纯 TS 引擎同构，可在 Node 下跑测试。
- **B. SymEngine（MIT）经 NAPI 原生接入**：把 C++ 符号库交叉编译进 `entry/src/main/cpp`，用 NAPI 暴露 `analyze()`；简化/求导/展开/线性与多项式求解成熟，极限/求解能力有限，定义域/渐近线仍需自研层。
- **C. JS CAS（nerdamer / Algebrite，均 MIT）**：打包进应用运行。ArkTS 禁用 `eval`/`new Function`，且对动态类型/闭包有静态约束，这两个库依赖动态求值，移植成本与运行风险高。
- **D. 继续增强数值采样**：不作为长期方案（无法给出定义域集合、值域、可证明的单调区间；渐近线只能靠启发式）。

### 3.2 评估矩阵

| 维度 | A 纯 ArkTS | B SymEngine + NAPI | C JS CAS | D 数值增强 |
|------|-----------|--------------------|----------|-----------|
| 许可证 | 自有（MIT 兼容） | MIT | MIT | — |
| 能力覆盖（KGF） | 需自研，可控 | 基础代数强，极限/定义域仍需自研 | 中等 | 低 |
| 精确形式 | 按需实现 | 强 | 中等 | 无 |
| 性能 | 中（BigInt 可控） | 高 | 低（JS 桥） | 高 |
| 包体增量 | 0 | +3～6 MB（未压缩，估算） | +1～2 MB | 0 |
| 构建复杂度 | 低 | 高（NDK/CMake/ABI/16KB 页对齐） | 中（ArkTS 兼容改造） | 低 |
| 可测试性 | 高（Node 直跑） | 中（需设备/模拟器原生库） | 中 | 高 |
| 维护风险 | 自研数学正确性 | 上游/交叉编译 | 库停更 + 语法限制 | 结论不可靠 |

### 3.3 推荐

**P0 采用 A；B 作为 P1 的后备，通过适配器隔离。**

理由：

1. 当前产品只缺「分析面板」这一块符号能力，不需要通用 CAS。为 12 个条目实现定向的符号层，比引入并维护一个 C++ 引擎的交叉编译链更可控。
2. 现有架构（`model/*.ets` 纯 TypeScript、Node 24 直跑测试）是项目最大效率来源；A 延续该模式，B 会把关键逻辑移出 Node 测试面。
3. 上游引擎的接口边界清晰（§1.1），A 可以先实现与 `IGraphFunctionAnalysisData` 对应的 ArkTS 结构，未来若切 B，只需替换 provider。
4. C 的 `eval` 依赖与 ArkTS 限制冲突，直接排除；D 只能作为 P0 期间的兜底与求根辅助。

**决策门槛**：若 P1 需要“化简/因式分解/一般方程求解”达到生产级覆盖，且 A 的维护成本超出预期，则启动 B；届时保留 `FunctionAnalysisProvider` 抽象，UI 与资源无需改动。

---

## 4. 架构设计（方案 A）

### 4.1 分层

```
UI (GraphingView / 资源文案 / 版式)
        │  FunctionAnalysisProvider（可替换适配器）
        ▼
CasAnalyzer（面板编排：条目顺序、空结果、错误映射、预算）
        ├── DomainSolver     约束 → IntervalSet
        ├── RangeSolver      单调分片 + 极限 → IntervalSet
        ├── Calculus         求导、化简、临界点
        ├── LimitSolver      极限/主导项/级数
        ├── PolySolver       多项式根、因式、符号表
        ├── ParitySolver     f(−x) 化简比较
        ├── PeriodicitySolver 三角函数模式匹配
        └── CasFormatter     数学文本（x ∈ ℝ、(−∞, 0)、x = 0、(x, y)）
        ▼
Expr（AST） + Rational(BigInt) + ExactReal（π、根式）+ IntervalSet
        ▼
Parser（线性语法 → AST，支持反三角/双曲/log_b/n√）
```

### 4.2 目录与模块

```
HomoCalc/entry/src/main/ets/model/cas/
├── Types.ets          // GraphAnalysisResult、AnalysisFeature、AnalysisError、预算选项
├── Rational.ets       // BigInt p/q、四则、比较、幂、开方判定
├── ExactReal.ets      // 有理数 + π 倍数 + 根式（√n、a√n）最小表示
├── Ast.ets            // Node 类层次（Number/Var/Add/Mul/Pow/Func/Abs/...）
├── Parser.ets         // 线性语法 → AST；隐式乘法；DEG/RAD/GRAD 归一
├── Simplify.ets       // 常量折叠、同类项、约分、三角恒等式（受控）
├── Derivative.ets     // 符号求导
├── Limit.ets          // 有理函数/初等函数极限与主导项
├── IntervalSet.ets    // 区间并/交/补，开闭边界
├── Poly.ets           // 多项式展开/系数/根（有理根 + 数值隔离）
├── Analyzer.ets       // 12 条目编排与预算
├── Periodicity.ets    // 周期识别
└── Format.ets         // 数学文本格式化（不本地化符号本身）
```

### 4.3 公共接口（ArkTS，显式结果类，不用对象字面量）

```ts
export class AnalysisOptions {
  trigUnit: string = 'rad';       // rad | deg | grad
  maxNodes: number = 20000;       // AST 节点预算
  maxMillis: number = 800;        // 时间预算
}

export class AnalysisFeatureFlags {
  domain: boolean = true;
  range: boolean = true;
  parity: boolean = true;
  zeros: boolean = true;
  yIntercept: boolean = true;
  extrema: boolean = true;
  inflection: boolean = true;
  asymptotes: boolean = true;
  monotonicity: boolean = true;
  periodicity: boolean = true;
}

export class AnalysisGridRow { interval: string = ''; direction: string = ''; }

export class AnalysisItem { title: string = ''; values: string[] = []; gridRows: AnalysisGridRow[] = []; }

export class GraphAnalysisResult {
  error: string = '';            // AnalysisError 稳定键：'' | 'could_not_perform' | ...
  tooComplex: number = 0;        // 位掩码，对应 KeyGraphFeaturesFlag
  items: AnalysisItem[] = [];
}
```

`CasAnalyzer.analyze(expression: string, options: AnalysisOptions): GraphAnalysisResult` 是唯一入口；UI 只负责把 `items` 渲染成既有版式。现有 `GraphingView.calculateAnalysis()` 改为调用 provider 并把结果缓存到 `@State`。

### 4.4 与现有绘图引擎的关系

- 绘图继续使用 `FunctionPlotterEngine` 的数值求值（高频、性能敏感），CAS 只服务面板。
- 解析器先独立实现（CAS 需要 AST 与精确数），M0 的语料回归保证同一表达式在两条路径上语义一致；P1 再评估把绘图求值切到 AST 解释器，统一语法覆盖（解决 `sec/csc/cot/hyperbolic` 画不出的问题）。
- `FunctionPlotterEngine` 继续作为「数值求根初值 / 极限校验 / 预算超时兜底」的工具，不产出最终结论。

### 4.5 数值与精确表示

- 有理数用 `BigInt`（`main` 已合入 `ProgrammerEngine` 的 BigInt 用法与 `Decimal.ets` 十进制内核，ArkTS 侧已验证可用）；除法零与非有限值有显式错误。
- 显示层复用 `model/Decimal.ets` 与 `CalculatorEngine` 的格式化策略（15 位有效数字、抹零、科学计数法阈值）；CAS 的代数证明仍用有理数 `p/q`，因为十进制定点无法精确表示 `1/3`、`√2`。
- CAS 与 `Decimal` 内核解耦：只依赖其公开构造与格式化 API，内核实现（数字数组或 BigInt 系数）变化不影响 CAS。
- 精确形式优先：有理数、`π` 的有理倍数、`√n` 的化简；无法精确时保留带容差的数值，并在 `Format` 层按有效数字输出（默认 6 位，沿用 Windows 数学文本习惯）。
- 区间集合 `IntervalSet` 区分开/闭边界（定义域用开区间、值域用闭/开按可达性），支持并、交、补与空集/全集。

### 4.6 预算与降级

- 每次分析带 AST 节点数和墙钟预算；超限时把对应特征写入 `tooComplex` 位掩码，面板显示原版「这些功能过于复杂，计算器无法计算: …」。
- 单特征失败不拖垮整块：条目显示原版空结果或“未知”，并在结果中带 `Partial` 标记（内部用，不展示）。
- 不做“静默用采样结果冒充符号结论”：数值只在符号判定允许的容差内做校验。

---

## 5. 算法规格（逐条目）

### 5.1 定义域 Domain

1. 遍历 AST 收集约束：分母 ≠ 0；偶次根被开方数 ≥ 0；`ln/log` 参数 > 0；`tan` 参数 ≠ π/2 + kπ；`asin/acos` 参数 ∈ [−1, 1]；`acosh ≥ 1`、`atanh ∈ (−1, 1)`；`floor/ceil` 无限制。
2. 解约束（线性/二次/可因式分解多项式、简单三角不等式），用 `IntervalSet` 求交；多个分支（如 `|x|` 内层）求并。
3. 化简为规范区间并集；`(−∞, ∞)` 输出 `x ∈ ℝ`。
4. 无法判定时返回“无法计算此函数的定义域。”，不猜。

### 5.2 值域 Range

1. 由 `f′` 求临界点并把定义域切成单调分片。
2. 每片取两端极限与端点函数值（端点是否可达决定开闭），得到该片值域区间。
3. 对所有分片求并；两端极限用 `Limit`（主导项 + 洛必达/等价无穷小）。
4. 结果规范化为 `y ∈ ℝ`、`y ∈ [a, ∞)`、`y ∈ (−∞, b]` 或有限区间。
5. 分片过多或极限不可判定 → “无法计算此函数的值域。”

### 5.3 奇偶性 Parity

1. 计算 `f(−x)` 并与 `f(x)` 化简比较：恒等 → 偶；`f(−x) ≡ −f(x)` → 奇；两者皆否且定义域对称 → 非奇非偶；定义域不对称 → 未知。
2. 常量函数（对称定义域）判为偶。

### 5.4 零点 / y 截距

1. `f(0)` 精确求值（定义则 `y = …`，否则空结果文案）。
2. 零点：先因式分解/多项式求根（有理根定理 + 数值隔离）；超越方程按定义域分片做符号-数值混合求根（二分 + 牛顿，去重容差 1e-6），必要时输出近似值。
3. 零点列表上限 8 条，保留顺序与上游一致。

### 5.5 极值与拐点

- 临界点：解 `f′ = 0` 与 `f′` 不存在的内点；用二阶导或 `f′` 变号判定极小/极大。
- 拐点：解 `f″ = 0` 且 `f″` 两侧变号的点，输出 `(x, y)`。
- 精确解优先；数值解按 6 位有效数字输出，超上限截断。

### 5.6 渐近线

- **垂直**：候选为定义域边界/极点（分母零点、`tan` 的 π/2+kπ 等）；验证左右极限为 ±∞ 且至少一侧无界；输出 `x = a`。
- **水平**：`lim f(x)`（x→±∞）为有限值 `b` 时输出 `y = b`；两侧不同则分别列出。
- **倾斜**：`k = lim f(x)/x` 有限且非 0，`b = lim (f(x) − kx)` 有限，输出 `y = kx + b`；`k = 0` 归入水平。
- 有理函数用分子/分母次数与多项式除法精确求；其他用主导项与极限。

### 5.7 单调性 Monotonicity

1. 临界点 + 定义域断点把定义域切成区间。
2. 每段取测试点或符号判定 `f′` 符号，输出 `(区间) 上升/下降/恒定`。
3. 无穷端点写 `−∞`/`∞`；区间用开括号（数学惯例），与现版式一致。
4. 定义域不连续时逐段输出，不跨断点合并。

### 5.8 周期性 Periodicity

- 识别 `sin/cos/tan/sec/csc/cot` 及其线性内层 `a·x + b`，基本周期 `2π/|a|`、`π/|a|`；多函数组合取周期的最小公倍数（有理比）。
- `f(g(x))` 仅在 `g` 线性时判定；常量函数不算周期。
- 输出“周期”条目，值为周期表达式（`2π`、`π/2` 等）；无法判定时不显示该条目（对齐原版：`PeriodicityDirection == 0` 时直接跳过）。

### 5.9 过于复杂 TooComplex

- 位掩码与上游 `KeyGraphFeaturesFlag` 一致（Domain=1、Range=2、Parity=4、Periodicity=8、Zeros=16、YIntercept=32、Minima=64、Maxima=128、InflectionPoints=256、Vertical=512、Horizontal=1024、Oblique=2048、MonotoneIntervals=4096）。
- 超出预算或节点数上限的特征写入掩码；面板追加原版「这些功能过于复杂…」条目并列出特征标题（用现有 `graph_analysis_*` 标题拼接）。

### 5.10 错误分类

| 情形 | 结果 | 文案键 |
|------|------|--------|
| 解析失败 | `could_not_perform` | `graph_analysis_error_could_not_perform` |
| 含 `y`/隐式方程/不等式，非 f(x) | `variable_is_not_x` | 需新增 `graph_analysis_error_variable_not_x`（取自 `KGFVariableIsNotX`） |
| 无法分析的类型（如隐式关系） | `not_supported` | `graph_analysis_error_not_supported` |
| 特征超预算 | `too_complex` + 掩码 | 需新增 `graph_analysis_too_complex`（取自 `KGFTooComplexFeaturesError`） |

---

## 6. 里程碑与任务分解

> 估算单位：人日（1 人日 = 熟悉项目的工程师一个专注工作日）；已含单元测试，不含评审与发布流程。范围 P0 为 M0–M4。

### M0 基础设施（5–6 人日）

| ID | 任务 | 产出/文件 | 验收 |
|----|------|-----------|------|
| M0-1 | 精确数 `Rational` + `ExactReal` | `model/cas/Rational.ets`、`ExactReal.ets` | 四则/比较/幂/开方性质测试通过 |
| M0-2 | AST 与解析器（覆盖现有 12 函数 + `sec/csc/cot`、反三角、双曲、`log_b`、`n√`） | `Ast.ets`、`Parser.ets` | 语料 120 条解析成功；错误信息稳定 |
| M0-3 | 求值器（AST → 数值，含 DEG/RAD/GRAD） | `Evaluator.ets` | 与 `FunctionPlotterEngine` 在 1e-9 内一致 |
| M0-4 | `IntervalSet` | `IntervalSet.ets` | 并/交/补/规范化性质测试 |
| M0-5 | Node 测试骨架 + 语料表 | `Reference` 之外的 `HomoCalc/test-cas/`（Node 直跑，参照 AGENTS 的临时拷贝方式） | `npm` 脚本可一键跑 |
| M0-6 | `FunctionAnalysisProvider` 接口 + 现有数值实现适配器（行为不变） | `model/cas/Provider.ets`、`GraphingView` 接线 | 面板输出与当前完全一致 |
| M0-7 | 复用 `Decimal`/显示格式化策略，建立 `CasFormatter` 的数值文本规则 | `model/cas/Format.ets` | 与计算器显示一致：15 位有效数字、抹零、科学计数法阈值 |

### M1 分析与代数核心（8–10 人日）

| ID | 任务 | 验收 |
|----|------|------|
| M1-1 | 化简（常量折叠、同类项、约分、受控三角恒等） | 化简等价性随机测 10k 组 |
| M1-2 | 求导 + 临界点 | 数值差分校验；多项式极值精确 |
| M1-3 | 定义域约束求解 | 语料 40 条定义域 100% |
| M1-4 | 零点/截距（多项式精确 + 数值隔离） | 有理根与重根用例通过 |
| M1-5 | 奇偶性判定 | 奇/偶/非奇非偶/定义域不对称用例通过 |

### M2 极限与渐近线（9–12 人日）

| ID | 任务 | 验收 |
|----|------|------|
| M2-1 | 极限引擎（多项式/有理/初等函数、单侧、∞） | 语料 60 条极限 |
| M2-2 | 三类渐近线 | 有理函数 100%，初等函数 ≥ 90% |
| M2-3 | 值域（单调分片 + 极限） | 多项式/有理 100%，初等 ≥ 85% |
| M2-4 | 单调区间（定义域分片） | 与符号结论一致，含不连续点 |

### M3 周期、预算与错误（5–7 人日）

| ID | 任务 | 验收 |
|----|------|------|
| M3-1 | 周期性识别 | sin/cos/tan/组合周期用例通过 |
| M3-2 | 预算框架 + TooComplex 位掩码 | 超时/超节点用例返回提示 |
| M3-3 | 错误分类（variable_not_x / not_supported） | 用例矩阵通过 |
| M3-4 | 资源补齐（周期、too complex、variable not x） | 7 语言键齐平、lint 通过 |

### M4 集成与验收（4–6 人日）

| ID | 任务 | 验收 |
|----|------|------|
| M4-1 | `GraphingView` 切换到 CAS provider，删除采样结论 | 面板 12 项 + 周期条目正确 |
| M4-2 | 设备性能与内存验证（p90 预算） | 见 §2.2 第 3 条 |
| M4-3 | 回归 + 截图比对（中/英/日） | 面板版式不回退 |
| M4-4 | 文档更新（README 已知差异、AGENTS 工作指引） | 与实现同步 |

**P0 合计约 31–41 人日**；加评审、集成缓冲（20%）≈ 37–49 人日。若走 B（SymEngine），M0 的 AST/求值可省，但需额外 8–12 人日做 NDK 构建与 NAPI 桥接，且定义域/渐近线/值域仍需自研。

### P1（可选，10–15 人日）

- 方程/不等式求解接入表达式键盘（`solve` 结果、解集区间）。
- 精确值显示（`√3/2`、`π/6`）。
- 化简/因式分解作为可调用能力（先不做 UI）。

---

### 实施进度（滚动更新）

| 任务 | 状态 | 落地 |
|------|------|------|
| M0-1 精确有理数 | 完成 | `model/cas/Rational.ets`、`CasRational.test.ets`（BigInt 既约分数） |
| M0-4 区间集合 | 完成 | `model/cas/IntervalSet.ets`、`CasIntervalSet.test.ets`（并/交/补、开闭边界） |
| M0-5 Node 测试入口 | 完成 | `HomoCalc/tools/run-tests.mjs`，首次 157/157，后续持续扩展 |
| M0-2 解析器 | 完成 | `model/cas/Ast.ets` + `Parser.ets`；绘图引擎同步补齐 sec/csc/cot/反三角/双曲（修复画不出线） |
| M0-3 求值器 | 完成 | `model/cas/Evaluator.ets`；DEG/RAD/GRAD 与绘图引擎一致 |
| M0-6 Provider 适配 | 完成 | `AnalysisProvider.ets` + `NumericAnalysisProvider.ets` + `pages/AnalysisPresenter.ets`；面板行为不变 |
| M0-7 格式化复用 | 完成 | `model/cas/Format.ets`：精确值 15 位、采样近似 6 位、抹零与科学计数阈值；`CalculatorEngine` 与 `AnalysisPresenter` 已复用 |
| M1-3 定义域（首条切片） | 完成（有理函数） | `SymbolicAnalysisProvider` 取原表达式分母因子的实零点补集；`1/x` 面板显示 `x ∈ (−∞, 0) ∪ (0, ∞)` |
| M1-4 零点/截距（首条切片） | 完成（多项式/有理函数） | `Polynomial.ets` + `PolynomialRoots.ets`：求导递归隔离实根（含重根与无临界点情形）；二次零点另由 `QuadraticRoots.ets` 按求根公式精确排版，`x^2-2` → `x = −√2`、`x = √2` |
| M1-5 奇偶性（首条切片） | 完成（有理函数） | 约分后分子/分母同奇偶 → 偶、异奇偶 → 奇；定义域不对称（含可去间断）→ 非奇非偶 |
| M1-2 求导/极值/值域（首条切片） | 完成（有理函数） | `DerivativeAnalysis.ets`：f′ 分子实根 → 极值/单调区间，f″ 分子变号 → 拐点；值域由各单调支端点极限取并（含极点侧 ±∞、无穷远水平极限与开闭端），`x^3` 单调区间合并为 `(−∞, ∞) 上升`，`1/x` 值域为 `(−∞, 0) ∪ (0, ∞)` |
| M1-1 化简（首条切片） | 完成 | `Simplifier.ets`：精确常量折叠、中性元素、多项式同类项合并、sin²+cos²=1、ln(exp(g))=g、sqrt(g²)=\|g\|；只做保定义域改写，`x/x`、`(x²-1)/(x-1)` 仍保留孔洞 |
| M1-3 定义域（根式/对数/反三角） | 完成（首条切片） | `DomainAnalysis.ets` 收集分母 ≠0、偶次根 ≥0、ln/log >0、asin/acos ∈[-1,1]、acosh ≥1、atanh \|x\|<1、csch/coth ≠0；`sqrt(x)` → `[0, ∞)`，`ln(x)` → `(0, ∞)`；sec/csc/cot/asec/acsc 仍回退数值 |
| 三角分析（sin/cos/tan/sec/csc/cot） | 完成（整数倍/裸 x/相位平移/有理斜率/弧度相位/π 吸收斜率） | `TrigAnalysis.ets` + `AnalysisTextOverrides`：六个三角函数支持 `kx + φ`（k=1..12，φ 为精确 π 分数）、有理斜率（`0.5x`、`x/2`、`1.5x`）、双单位相位（π 分数与弧度常数混合，如 `sin(x+1)`、`sin(2x+3)`）以及 π 吸收斜率（`sin(πx)`、`sin(πx/2)`、`sin(2πx)`，族文本落入纯数字空间：零点 `x = n₁`、极大 `(2n₁ + 1/2, 1)`、周期 `2`，与原版一致）；sec/csc/cot 的渐近线/极值/单调区间同样按广义参数给出；相位 ≥ π 的极值翻转 bug 已修复（mod 2π 归一）；支持分配律写法（π(x+1)、2(x−1)、(x+1)/2）与相位累加（sin(2x+1+1)）；π 吸收斜率叠加弧度相位（sin(πx+1)）会引入 1/π，显式回退数值而非输出错误族 |
| 三角幂次（sin^n / cos^n） | 完成（n = 2..12） | `TrigPowerAnalysis.ets` + `CasTrigPower.test.ets`：n 偶时值域 `[0, 1]`、周期 π/k、零点与极小同族；n 奇时值域 `[-1, 1]`、周期 2π/k、极值 ±1；拐点给出 n = 2 的精确族 `π/4 + πn/2`（值 1/2），n ≥ 3 的拐点含 cos²θ = 1/n 无理族故不声明；内层复用广义线性解析（`sin(2x)^2`、`sin(πx)^2`、`sin(x + π/2)^2`），`sin^2(x)`、`sin²(x)`、`x²` 上标写法由解析器归一为幂 |
| 初等函数分析（sqrt/ln/log/exp/abs） | 完成（裸 x 与 x+c） | `ElementaryAnalysis.ets`：`sqrt(x+1)` 定义域 `x ≥ -1`、值域 `y ≥ 0`、零点/极小值 `(-1,0)`；`ln(x-1)` 定义域 `x > 1`、垂直渐近线 `x = 1`；`exp(x+1)`、`abs(x-2)` 同样走符号路径 |
| 二次参数 `ln/log/exp` | 完成 | `LogExpAnalysis.ets`：按判别式/顶点给出定义域、值域、零点、极值、垂直/水平渐近线、奇偶性与单调区间；`ln(x²+1)` → 定义域 ℝ、值域 `y ≥ 0`、极小 `(0,0)`；`ln(1-x²)` → 定义域 `[-1,1]`、值域 `(-∞,0]`、极大 `(0,0)`；`exp(x²)` → 值域 `[1,∞)`，`exp(-x²)` → 值域 `(0,1]`、水平渐近线 `y=0` |
| 反三角/双曲/反双曲（裸 x 与 x+c） | 完成 | `InverseAnalysis.ets`：18 个函数（asin/acos/atan/asec/acsc/acot、sinh/cosh/tanh/sech/csch/coth、asinh/acosh/atanh/asech/acsch/acoth）支持裸 x 与 `x+c`；平移时定义域、零点、极值、拐点、垂直渐近线与单调区间整体平移，值域不变 |
| 预算控制 | 完成（节点/墙钟） | `SymbolicAnalysisProvider` 在解析与化简前检查 `AnalysisOptions.maxNodes`/`maxMillis`，超限返回 `ANALYSIS_ERROR_TOO_COMPLEX` |
| 预算错误提示链 | 完成 | `AnalysisPresenter` 映射 `ANALYSIS_ERROR_TOO_COMPLEX`，7 语言新增 `graph_analysis_error_too_complex`；`GraphingView` 在分析返回后再次按 `maxMillis` 兜底，避免超时结果直接上屏 |
| 通用极限引擎（M2-1 首条切片） | 完成（常见函数/复合） | `Limit.ets`：有理函数按次数/首项精确判定；exp/ln/log/sqrt/abs、三角/反三角、双曲/反双曲与常见乘积/商（指数衰减×多项式、对数/多项式、指数增长/多项式等）；未覆盖形式返回 `LIMIT_UNKNOWN`，不做数值猜测；水平渐近线统一由极限引擎给出，`x*exp(-x)`、`sin(x)/x`、`1/(1+exp(-x))` 等非有理表达式可得到 y=0/1 |
| 一般符号求导/复合极值（M2-2 首条切片） | 完成（常见复合） | `Derivative.ets` 覆盖四则/幂/链式/乘积/商与 sin/cos/tan、反三角、双曲/反双曲、ln/log/sqrt/exp/abs；`CompositeAnalysis.ets` 用 f′ 符号隔离临界点并在 [-100,100] 内给出极值与单调区间；`sin(x^2)`、`ln(cos x)`、`sqrt(1+sin x)`、`x*sin(x)` 不再依赖有限差分定位极值；分段函数无统一导数时返回 null 并保留数值结果 |
| 组合周期 | 完成（简单组合） | `PeriodicityAnalysis.ets`：sin/cos 和差按频率 gcd、sin/cos 乘积按和差化积频率、tan/cot 与混合组合按 π 周期；`sin(x)+cos(x)` → 2π，`sin(2x)+cos(4x)` → π，`sin(x)cos(x)` → π，`tan(2x)+tan(4x)` → π/2；无法识别返回 null |
| 错误分类/TooComplex 位掩码 | 完成（首条切片） | `symbolic` provider 对非 x 变量返回 `variable_not_x`、不等式/非前缀方程返回 `not_supported`；`GraphAnalysisData.tooComplex` 使用 KeyGraphFeaturesFlag 位掩码，预算失败置全量位，`AnalysisPresenter` 生成特性名单并由面板展示；7 语言补 `graph_analysis_error_variable_not_x` 与 `graph_analysis_too_complex_features` |
| P1 参数扩展 `k·x+c` | 完成（初等/反函数） | `AffineParameter.ets` 统一识别 x、kx、x+c、kx+c、常数倍/除法；`ElementaryAnalysis` 支持 sqrt/ln/log/exp/abs 的斜率与反射（定义域、零点、截距、极值、单调方向）；`InverseAnalysis` 对 18 个反三角/双曲/反双曲函数做定义域/零点/极值/渐近线/单调区间的仿射变换 |
| P1 高次 ln/log/exp | 完成（3–40 次多项式） | `HighDegreeLogExpAnalysis.ets`：实根隔离给出 ln/log 定义域、零点、垂直渐近线；g′ 实根给出极值与单调区间；exp 按首项符号/奇偶次数给出值域与水平渐近线；`ln(x^3+1)`、`ln(1-x^4)`、`exp(x^3-3x)`、`exp(±x^4+1)` 已覆盖；根隔离不完整时回退数值 |
| P1 复合 ln/log/exp | 完成（abs(kx+c) / sin/cos 广义斜率 / ±c 平移） | `CompositeLogExpAnalysis.ets`：`ln/log/exp(abs(kx+c))` 精确仿射变换（拐点 x₀=−c/k、零点 (±1−c)/k、单调方向随 k 翻转）；`ln/log(sin(kx))`、`ln/log(cos(kx))` 按有理内层斜率缩放周期族定义域、(-∞,0] 值域、零点、极大值、垂直渐近线与单调区间（如 `ln(sin(2x))` → 零点 `π(4n₁+1)/4`、垂直渐近线 `πn₁/2`、周期 π）；`exp(sin(kx))`、`exp(cos(kx))` 值域 [1/e, e]、极值族与单调区间；内层相位平移（`ln(sin(2x+1))`、`exp(sin(2x+1))`）；一般嵌套 `ln/log(sin/cos(kx+φ) ± c)`：c ∈ {−1/2, 1/2, 1, 2} 精确族（`ln(sin(x)+1)` → 定义域 `x ≠ π(4n₁−1)/2`、值域 `(-∞, ln 2]`、零点 `πn₁`；c=2 有精确拐点 fn(θ)=−1/2），exp 接受任意有理 c（值域 `[e^(c−1), e^(c+1)]`）；内层斜率复用广义线性解析：有理斜率、π 吸收斜率（`log(cos(πx) + 1)` → 定义域 `x ≠ 2n₁ + 1`、值域 `(-∞, log 2]`、Y 截距 `y = log 2`、极大 `(2n₁, log 2)`，与原版一致）与 e/√n 斜率均可用，分配律写法 `cos(π(x+1))` 直接生效；x = 0 处 sin/cos 为 0/±1 时 Y 截距给出精确文本（`y = log 2`、`y = e^2`）；其余嵌套（如 `ln(sin(2x) + √2)` 的极值/单调/零点）仍回退数值，但值域由 `CompositeRangeAnalysis` 精确合成 |
| 二次零点精确排版 | 完成 | `QuadraticRoots.ets`：判别式平方因子提出后写成 `p ± q√r` 或 `(P ± Q√r)/D`；`x²−2` → `x = −√2`、`x = √2`，`x²+x−1` → `x = (−1 − √5)/2`、`x = (−1 + √5)/2`，`2x²−2x−1` → `x = (1 − √3)/2`、`x = (1 + √3)/2`，完全平方判别式写最简分数（`x²−1.5x+0.5` → `x = 1/2`、`x = 1`），重根只写一次；已接入有理函数分子、`sqrt(ax²+bx+c)` 零点、`ln/log` 的 `g=1` 零点与兜底的 `sqrt/abs/ln/log` 二次内层 |
| 三次零点精确排版 | 完成（有理根+二次 / 三个实根的三角解法） | `CubicRoots.ets`：数值根中验证有理根后综合除法降为二次（`x³−3x+2` → `x = −2`、`x = 1`）；无有理根且三个实根时用三角解法 `x_k = 2√(−p/3)cos(arccos[(3q/2p)√(−3/p)]/3 − 2πk/3) + shift`，文本保留根式与 `arccos`（`x³−2x²−3x+2` → `(2 + 2√13 cos(arccos(8√13/169)/3))/3` 等）；只有一个实根的三次式仍回退数值 |
| 极值/拐点/单调端点精确排版 | 完成（导数次数 ≤ 12 且可因式分解为有理根+二次） | `ExactPointText.ets` + `ExactFormat.ets`：数值临界点经有理根验证与综合除法还原为有理数或 `α+β√r`，再在 ℚ(√r) 上求值 `P/Q`；`x³−2x²−3x+2` 极值 `((2 ± √13)/3, (−16 ∓ 26√13)/27)`、`x⁴+x³−2x²−3x+2` 极大 `(−3/4, 773/256)`、拐点 `((−3 ± √57)/12, …)`；y 截距写最简分数（`y = 1/2`），单调区间端点（临界点/极点）同样精确；无法全部还原时整组保留数值排版 |
| 三角乘积归一化（同斜率） | 完成 | `TrigCombinationAnalysis.ets` 的积化和差：`sin(x)·sin(x)` → 值域 `[0, 1]`、周期 `π`、零点/极小 `πn₁`（相切）、极大 `(π(2n₁−1)/2, 1)`、偶函数；`cos(x)·cos(x)` 同理；`2sin²(x)+1` → `[1, 3]`、`−sin²(x)` → `[−1, 0]`；相位差为特殊角的组合（`sin(x)·sin(x+π/3)` → `[−0.25, 0.75]`、`sin(x)·cos(x+π/2)` → `[−1, 0]`）同样精确；常数项无理（`sin(x)·sin(x+1)`）与异频乘积仍回退 |
| 复合 ln/log 值域合成 | 完成（任意可证明内层值域） | `CompositeRangeAnalysis.ets`：`logRangeOf` 把内层精确值域映射到 `ln`/`log`（跨 0 区间→`(−∞, ln high]`，整段 ≤0 不贡献）；`√2` 等根式常数先做常数折叠；外层仿射包装 `−f`、`c·f`、`f+c` 逐层映射；`ln(sin(2x)+√2)` → 端点 `ln(√2∓1)`、`ln(x²+1)` → `[0, ∞)`、`ln(cos(x)+0.5)` → `(-∞, ln(3/2)]`、`2·ln(sin(x)+√2)+1` 均已覆盖 |
| 二次根式分析 `sqrt(ax²+bx+c)` | 完成 | `RadicalAnalysis.ets` + `CasRadicalAnalysis.test.ets`：按判别式与顶点给出定义域、值域、零点、极小/极大、单调区间与奇偶性；`sqrt(x²+1)` → 定义域 ℝ、值域 `y ≥ 1`、极小 `(0,1)`；`sqrt(1-x²)` → 定义域 `[-1,1]`、值域 `[0,1]`、极大 `(0,1)` |
| 三次至四十次根式分析 `sqrt(高次多项式)` | 完成（3–40 次） | `HigherRadicalAnalysis.ets` + `CasCubicRadical.test.ets`：实根构造定义域，导函数实根给出极值，临界值与无穷远方向共同确定值域；`sqrt(x³)`、`sqrt(x³-x)`、`sqrt(x⁴+1)`、`sqrt(1-x⁴)`、`sqrt(x⁹)`、`sqrt(x¹⁰+1)` 均覆盖 |
| 一般表达式结构奇偶性 | 完成 | `ParityAnalysis.ets`：按 AST 组合和/差/积/商/整数幂及已知函数奇偶性判定；`sin(x)*x` 偶、`sin(x)+x` 奇、`sin(x)+x²` 非奇非偶、`cos(x)/x` 奇 |
| 原版式排版/渐近线 | 完成 | 定义域/值域有限点排除显示 `x ≠ 0` / `y ≠ 0`，单点值域 `{1}`，空截距 `∅`；有理函数按次数关系给出水平/斜渐近线（`x/x` → `y = 1`） |

---

## 7. 测试与验收

### 7.1 语料设计（约 120 条）

| 族 | 示例 | 重点 |
|----|------|------|
| 多项式 | `x^2`、`x^3-3x`、`x^4-2x^2` | 精确根、极值、值域、单调 |
| 有理函数 | `1/x`、`(x^2-1)/(x-2)`、`1/(x^2+1)` | 定义域、三类渐近线、值域 |
| 根式 | `sqrt(x)`、`x+sqrt(x)` | 定义域、单调、值域 |
| 指数/对数 | `exp(x)`、`ln(x)`、`log(x)` | 定义域/值域、渐近线 |
| 三角 | `sin(x)`、`cos(2x)`、`tan(x)` | 周期、渐近线、奇偶、单调 |
| 反三角/双曲 | `asin(x)`、`atanh(x)`、`cosh(x)` | 定义域、值域、奇偶 |
| 绝对值/取整 | `abs(x)`、`floor(x)` | 分段、拐点/单调的边界处理 |
| 组合/嵌套 | `exp(-x^2)`、`x*sin(x)`、`1/(1+exp(-x))` | 极限、值域、数值根 |
| 困难/复杂 | 高次多项式、嵌套三角、不可积形式 | TooComplex、未知路径 |

每条语料记录：定义域、值域、奇偶、零点、截距、极值、拐点、渐近线、单调区间、周期、期望错误/掩码。

### 7.2 测试手段

1. **Node 直跑**（主）：`model/cas` 纯 TS，运行 `node HomoCalc/tools/run-tests.mjs` 即可在 Node 25 下执行全部 hypium 用例（脚本自动复制 `.ets` → `.ts`、擦除类型导入、注入最小 hypium 桩）；单元测试 + 语料回归 + 属性测试。
2. **性质测试**：AST 求值与数值引擎在随机点一致；求导结果与中心差分一致；化简前后随机点等价；解析/格式化 round-trip。
3. **hypium**：面板状态（正常/空结果/错误/too complex/周期）、语言切换、版式截图。
4. **设备验证**：模拟器 + 手机；性能采样（p50/p90），内存峰值；长表达式与病态函数不卡 UI。
5. **上游比对**：对 30 条代表性函数手工采集 Windows Calculator 面板截图，作为格式与文案基准（数值允许容差；精确形式差异记录在案）。

---

## 8. 风险与对策

| 风险 | 影响 | 对策 |
|------|------|------|
| 符号爆炸/不可终止 | 卡顿、ANR | AST/时间预算、化简策略上限、TooComplex 位掩码 |
| 值域/周期数学难度 | 结果缺失或错误 | 初期限定初等函数族；无法证明时输出“无法计算/未知”，不猜 |
| 精确形式与上游不一致 | 面板文本差异 | P0 只保证数值正确 + 格式规范；精确形式逐族推进，差异记入 README |
| ArkTS 限制（BigInt 性能、无 eval） | 性能/移植受阻 | 热路径用整数运算与记忆化；Node 先行验证；避免动态求值 |
| 原生方案 B 的构建/包体风险 | 发布受阻 | 适配器隔离；P1 再决策；优先无原生依赖 |
| 解析器两套（绘图/CAS）漂移 | 同一表达式两种结果 | M0 起统一语料回归；P1 合并求值路径 |
| 预算内随机求根漏根 | 结果不全 | 结合符号因式分解与区间隔离（Sturm/符号表）双重校验 |
| 资源遗漏 | 局部回退中文 | 7 语言键齐平校验脚本纳入 CI/检查清单 |

---

## 9. 待确认问题

1. **验收口径**：P0 是否接受“数值正确 + 格式接近”，还是要求与 Windows 面板文本完全一致（尤其超越函数的精确形式）？
2. **P1 范围**：方程/不等式求解是否进入本期路线图，还是只做分析面板？
3. **原生依赖**：是否允许为了 P1 引入 SymEngine 原生库（包体 +3～6 MB、NDK 构建）？
4. **平台基线**：目标设备的 API/ABI 与最低内存（决定预算与 BigInt 策略）。

---

## 10. 建议的下一步（可直接开工）

0. 基线已合入精度对齐分支（`cf21124`）：`Decimal.ets`、15 位显示策略与 `ProgrammerEngine` 的 BigInt 可直接复用；先跑 `lint + build` 锁住基线。
1. ✅ 已完成 `model/cas/` 骨架：`Types.ets`、`Rational.ets`、`IntervalSet.ets`，`node HomoCalc/tools/run-tests.mjs` 当时 173/173（当前 380/380）。
2. ✅ 已完成解析器与求值器：`Ast.ets`、`Parser.ets`、`Evaluator.ets`；`FunctionPlotterEngine` 同步支持 sec/csc/cot、反三角、双曲，图形键盘不再插入无法解析的表达式。
3. ✅ 已完成 provider 抽象：`AnalysisProvider.ets` + `NumericAnalysisProvider.ets` + `pages/AnalysisPresenter.ets`，`GraphingView` 已切换到统一接口且面板输出不变（M0-6）。
4. ✅ 已完成格式化复用（M0-7）：`model/cas/Format.ets` 统一数值文本规则，`CalculatorEngine` 与 `AnalysisPresenter` 复用 `Decimal` 的 15 位显示策略；面板采样值用 6 位有效数字并保留近零吸附。
5. ✅ 已完成 M1 第一条符号切片：`Polynomial.ets`、`PolynomialRoots.ets`、`RationalFunction.ets`、`SymbolicAnalysisProvider.ets`；有理函数的定义域、零点/截距、垂直渐近线与奇偶性走精确路径，其余表达式回退数值 provider。
6. 下一步：带相位/平移/分数斜率的同频正余弦叠加、三角乘积归一化、复合 ln/log 值域合成、二次/三次零点精确排版、极值/拐点/单调端点与截距的分数/根式排版均已完成；剩余回退为嵌套根式相位（`sin(x+π/4)+cos(x)`）、π 吸收斜率+弧度相位（`sin(πx+1)`）、异频乘积求和的极值族、只有一个实根的三次零点（Cardano）、不可因式分解的高次零点/临界点，以及复合函数的零点/极值/单调精确族。每完成一个里程碑，更新 README「已知差异」与本文档状态列，保持文档与实现同步。

---

## 附录 A：上游字段 → ArkTS 映射

| 上游 | ArkTS | 备注 |
|------|-------|------|
| `IGraphFunctionAnalysisData.Domain/Range` | `AnalysisItem.values[0]` | 数学文本 |
| `Parity` | `AnalysisItem.values[0]` | 文案键映射 |
| `Minima/Maxima/InflectionPoints` | `AnalysisItem.values[]` | `(x, y)` |
| `Vertical/Horizontal/ObliqueAsymptotes` | `AnalysisItem.values[]` | `x = …` / `y = …` |
| `MonotoneIntervals` | `AnalysisItem.gridRows[]` | 区间 + 方向 |
| `TooComplexFeatures` | `GraphAnalysisResult.tooComplex` | 位掩码 |
| `AnalysisErrorType` | `GraphAnalysisResult.error` | 稳定键 |
| `PerformAnalysisType` | `AnalysisFeatureFlags` | 当前固定 All |

## 附录 B：资源键计划

已有（本仓库）：`graph_analysis_*` 12 条目标题与空结果文案、`graph_a11y_analysis_back`、`graph_analysis_equation_a11y`。

需新增（取自上游 `Resources.resw`，7 语言同步）：

- `graph_analysis_period` / `graph_analysis_period_none` / `graph_analysis_periodicity_not_periodic`（`Periodicity`、`KGFPeriodicityNotPeriodic`）
- `graph_analysis_error_variable_not_x`（`KGFVariableIsNotX`）
- `graph_analysis_too_complex`（`KGFTooComplexFeaturesError`）
- `graph_analysis_periodicity_unknown`（`KGFPeriodicityUnknown`）
