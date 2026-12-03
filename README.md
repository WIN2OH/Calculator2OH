# HomoCalc

**鸿蒙计算器 · Windows Calculator 复刻 for HarmonyOS / A Windows Calculator port for HarmonyOS**

HarmonyOS 上的 Windows 计算器复刻。视觉与行为以 [Microsoft Calculator](https://github.com/microsoft/calculator) 为基准，用 ArkTS / ArkUI 重写界面层，用纯 TypeScript 重写计算引擎，运行在 HarmonyOS 手机、平板与 2-in-1 设备上。支持标准 / 科学 / 绘图 / 程序员 / 日期计算 / 单位转换 / 货币共 7 种模式，内置深色主题、中英双语、键盘快捷键与响应式布局。

| | |
|---|---|
| 应用包名 | `com.win2homo.calc` |
| 当前版本 | `26.12.03.002`（日期式版本号，见[版本与发布](#版本与发布)） |
| 移植状态 | 主要功能已完成，后续按反馈修复未发现的问题 |
| 目标 SDK | HarmonyOS `26.0.0`（compatible = target） |
| 设备类型 | `phone` / `tablet` / `2in1` |
| 参考实现 | `calculator/`（Windows Calculator 源码，只读保留） |
| 开源许可 | [MIT](LICENSE)（`calculator/` 保留 Microsoft 原始 MIT 许可） |

## 模式一览

侧栏入口与代码位置的对应关系：

| 模式 | 侧栏入口 | 视图组件 | 引擎（`entry/src/main/ets/model/`） |
|------|----------|----------|-------------------------------------|
| 标准 | 标准 | `StandardView` | `CalculatorEngine` |
| 科学 | 科学 | `ScientificView` | `CalculatorEngine`（独立实例） |
| 绘图 | 绘图 | `GraphingView` | `FunctionPlotterEngine` |
| 程序员 | 程序员 | `ProgrammerView` | `ProgrammerEngine` |
| 日期计算 | 日期计算 | `DateCalcView` | `DateCalcEngine` |
| 单位转换 | 转换器（12 个分类） | `ConverterView` | `UnitConverterEngine` |
| 货币 | 货币 | `CurrencyConverterView` | `CurrencyConverterEngine` + `CurrencyData` |
| 设置 | 设置 | `SettingsView` | — |

各模式已实现的能力（按当前代码，不等同于 Windows 版全量功能）：

- **标准**：四列键盘、表达式/结果显示行、记忆行（MC、MR、M+、M−、MS、M▾）、`%` `CE` `C` `⌫` `±` `1/x` `x²` `√x`。
- **科学**：三角与双曲函数（含 `2nd`、`⁻¹`、`hyp` 弹出菜单）、对数（`ln` `log` `logᵧ`）、幂与根（`xʸ` `x!` `10ˣ` `2ˣ` `eˣ` `exp`）、取模、`abs`/`floor`/`ceil`/`rand`、括号表达式模式、`DEG`/`RAD`/`GRAD` 角度单位与 `DMS`、`F-E` 科学记数法切换。标准模式按输入顺序即时求值，表达式（括号）模式按优先级求值。
- **程序员**：`HEX`/`DEC`/`OCT`/`BIN` 进制切换、`QWORD`/`DWORD`/`WORD`/`BYTE` 位宽、可点击翻转的位面板、逻辑运算（`And` `Or` `Xor` `Not` `Nand` `Nor`）与移位（`Rol` `Ror` `Lsh` `Rsh`）。
- **绘图**：多条函数曲线（独立颜色与可见性开关）、不等式与含 `y` 的等式、图形/表达式双视图、网格范围与缩放控制、三角学/函数/不等式分类键盘、画布工具栏图像分享（截取当前画布为 PNG 并拉起系统分享面板）、最近点追踪（分析工具开启后由鼠标/方向键/拖动控制指针并吸附到最近曲线点显示精确坐标，鼠标点击退出；未开启时鼠标 hover 或触摸位置也会显示最近点）。切换模式后再次进入绘图会保留已输入的方程、当前方程、视口与绘图选项（仅内存会话，应用重启后清空）。取整函数（floor/ceil/round/sign）在整数跳变处断笔、不画竖直连线；不等式区域按原版绘制边界——能写成 `y=f(x)` 的按曲线、`x=c` 的按竖线、`x²+y²≤1` 这类隐式形式按零等值线，含等号（≤/≥）用实线、严格不等号（</>）用虚线。自动视图/自动刷新会按零等值线包围盒拟合隐式方程与隐式不等式边界（依次尝试不同探测尺度，大圆/小特征都能框住），不再固定 ±10。自定义参数：方程中除 x/y/e/i 外的单字母（如 `y=ax+b` 的 a、b）自动生成参数滑块，默认值 1、范围 −5~5、步长 0.1；每个参数一行「名称 = 数值 + 滑块」，数值为原版下划线样式；滑块取值按步长吸附并清理二进制浮点尾差（不会出现 `5.400001`），范围（最小值/步骤/最大值）默认收起，点滑块下方居中的 chevron 展开，且一次只展开一个参数；拖动或点按滑块时在滑块上方显示跟随滑块圆心的自绘数值气泡（原版风格圆角白底，松手后短暂保留），数值与范围都可编辑，拖动滑块或改数值会实时重绘，越界输入自动扩展对应边界，最小值/最大值互相越界时自动调整另一端 ±10；同一参数被多条方程使用时共享一个滑块，全部引用删除后移除并恢复默认；参数随模式切换保留（仅内存会话），含参数的方程暂不做符号分析并给出提示。
- **单位转换**：体积、长度、重量、温度、能量、面积、速度、时间、功率、数据、压力、角度共 12 个分类，双向选择与补充结果。
- **货币**：主流货币双向换算；点击顶部或底部金额即可把该侧设为换算源（活跃侧加粗，另一侧即时变成结果），切换后的首个数字键从新金额开始输入，换币种或刷新汇率时保留活跃侧的数值。
- **日期计算**：两日期间隔（差值）与日期增减两种模式，结果含年/月/日/周分解。
- **通用**：历史面板与记忆面板（宽屏停靠为侧栏页签，窄屏为半模态弹窗；程序员模式与原版一致，只有记忆页、没有历史页）；历史条目按原版分两行显示表达式与结果，记录时机对齐原版（标准模式连算时逐条结算、科学模式整条算式在等号时结算、连续等号重复上次运算、一元算式在新数字或 `CE` 时隐式入历史）；主题（跟随系统/浅色/深色，`resources/dark` 资源目录 + Preferences 持久化）、语言（跟随系统/中文/英文）、无障碍标签（`A11yLabels.ets` 为计算器/科学/程序员/绘图键盘、记忆键与绘图分类浮层提供中英读名）、键盘快捷键（2in1/键盘设备，对齐 Windows 计算器：数字与运算符、`Enter` `=` 等号、`Backspace` 退格、`Esc` 清空、`Delete` 清除当前项、`F9` 正负号、`r` 倒数、`@` 平方根、`%` 百分比、`()` 括号（科学模式）、`Ctrl+M/R/P/Q/L` 记忆存取、`Ctrl+H` 历史面板、程序员模式 `A-F` 十六进制输入并按当前进制过滤无效数字）。

## 工程结构

```
homocalc/
├── HomoCalc/                      # HarmonyOS 应用工程（ArkTS/ArkUI + Hvigor）
│   ├── AppScope/app.json5         # 包名与 versionName / versionCode
│   ├── build-profile.example.json5 # SDK 版本与 buildMode 模板（本机生成 build-profile.json5）
│   └── entry/src/
│       ├── main/ets/
│       │   ├── pages/             # 视图层：Index（导航与状态）+ 各模式页面
│       │   ├── model/             # 引擎层：纯 TS 计算逻辑，不含 ArkUI 依赖
│       │   └── utils/             # LanguageManager 等工具
│       ├── main/resources/        # base（中文默认）/ dark / en_US / de_DE / es_ES / fr_FR / ja_JP / ko_KR
│       └── test/                  # hypium 本地单元测试（引擎层，594 个用例）
├── calculator/                    # Windows Calculator 参考实现（只读）
├── docs/                          # 移植规格文档
│   ├── date-calculator-spec.md
│   └── unit-converter-spec.md
├── Reference/                     # 本地 UI 参考截图（Git 忽略，不入库）
└── .dsh/skills/                   # 项目内 Agent 技能（符号查找、Gitee 发布）
```

架构上分两层：`pages/` 只做渲染与状态桥接，`Index.ets` 用单一 `currentMode` 字符串加 `MODE_DESCRIPTORS` 数据表完成模式路由；`model/` 是可直接在 Node 里运行的纯 TS，运算符、单位、模式均以数据表/注册表驱动——新增能力优先加表项，而不是加分支。

## 环境要求

- DevEco Studio 命令行工具：`devecocli`（`npm i -g @deveco/deveco-cli` 或官方安装包），本仓库在 `HomoCalc/command_line_tools/` 本地存放了工具链。
- HarmonyOS SDK `26.0.0`（本地放置在 `HomoCalc/SDK/`）。
- `SDK/`、`command_line_tools/`、`local.properties`、`build-profile.json5`、`oh_modules/`、构建产物与签名材料均被 `.gitignore` 排除，需自行准备。
- 一台已连接的华为真机或模拟器（`devecocli device list` / `devecocli emulator` 查看）。
- 调试签名：`HomoCalc/build-profile.json5` 保存本机证书路径与加密口令，因此不入库；仓库只提交不含签名材料的 `build-profile.example.json5` 模板。
- 发布证书需自备：HAP/APP 产物都必须由 `signingConfigs` 中配置的证书签名才能安装或上架；仓库不提供、也不会提交任何发布证书与 profile。

## 快速开始

以下命令都在 `HomoCalc/` 目录执行。

```bash
# 首次克隆：从模板生成本机构建配置，并写入本机调试签名
cp build-profile.example.json5 build-profile.json5
devecocli signature generate

# 安装依赖（oh_modules 不入库）
ohpm install

# 构建（debug product，本机调试用，只产出 HAP）
devecocli build

# 构建发布包（release product，一次产出 HAP + APP 两种产物）
node tools/build-release.mjs

# ArkTS 代码检查（可传目录做全量检查）
devecocli check lint entry/src/main/ets

# 列出设备
devecocli device list

# 构建 + 安装 + 启动
devecocli run --device <device-serial-or-name>

# 截图（目标文件不能已存在）
devecocli ui screenshot --device <device-serial-or-name> --path ./preview.png

# 读取设备 UI 布局，取真实坐标做点击验证
devecocli ui layout --device <device-serial-or-name>
```

## 测试

引擎层单元测试位于 `HomoCalc/entry/src/test/`，使用 hypium（`@ohos/hypium`），`List.test.ets` 汇总 52 个套件、594 个 `it()` 用例，覆盖表达式求值与优先级、连续运算、除零、进制与位运算、单位换算、日期算法、函数解析与显示格式化、绘图断笔与不等式边界、自定义参数模型。

`devecocli` 没有 `test` 子命令。在 DevEco Studio 里运行是最完整的方式（UI 交互相关的用例必须在这里跑）；日常快速回归可以在仓库根目录用 Node 直接跑同一批套件，无需 DevEco：

```bash
node HomoCalc/tools/run-tests.mjs
```

该脚本把 `entry/src/test/` 的 `.ets` 复制为 `.ts` 到临时目录并注入最小 hypium 桩，需要 Node 25+。另外也可以手工把无 ArkUI 依赖的 `model/*.ets` 复制成临时 `.ts`，用 `.mts` 脚本 import 并断言（Node 24 默认开启类型剥离），几秒内可跑几十条端到端用例；跑完删除临时文件，不要把副本提交进仓库。UI 行为仍以真机/模拟器验证为准——点击坐标取 `devecocli ui layout` 输出的设备坐标，不要用截图换算。

## Windows → HarmonyOS 映射

| Windows 参考 | HomoCalc 对应 |
|---|---|
| `src/Calculator/Views/MainPage.xaml`（导航 + 停靠面板） | `pages/Index.ets`（`SideBarContainer`、`MODE_DESCRIPTORS`、断点判断） |
| `Views/Calculator.xaml` + `NumberPad.xaml` + `CalculatorStandardOperators.xaml` | `pages/StandardView.ets` |
| `Views/CalculatorScientificOperators.xaml` + `CalculatorScientificAngleButtons.xaml` | `pages/ScientificView.ets` |
| `Views/CalculatorProgrammer*.xaml` | `pages/ProgrammerView.ets` + `model/ProgrammerEngine.ets` |
| `Views/HistoryList.xaml`、`Views/Memory.xaml` | `pages/HistoryPanel.ets` |
| `Views/UnitConverter.xaml`、`ViewModels/UnitConverterViewModel.cs`、`DataLoaders/UnitConverterDataLoader.cs` | `pages/ConverterView.ets` + `model/UnitConverterEngine.ets`（数据源见 `docs/unit-converter-spec.md`） |
| `Views/DateCalculator.xaml`、`ViewModels/Common/DateCalculator.cs` | `pages/DateCalcView.ets` + `model/DateCalcEngine.ets`（见 `docs/date-calculator-spec.md`） |
| `Views/GraphingCalculator/*`、`src/GraphControl` | `pages/GraphingView.ets` + `model/FunctionPlotterEngine.ets` |
| `src/CalcManager/CEngine`（`scicomm.cpp` 的 `NPrecedenceOfOp` 等） | `model/CalculatorEngine.ets`（优先级表 `EXPR_PRECEDENCE_LEVELS`） |
| `Resources/{en-US,zh-CN}/Resources.resw` | `resources/base`（中文默认）、`resources/en_US`、`pages/A11yLabels.ets` |

移植时以 `calculator/` 源码为语义权威：遇到行为分歧，先读 Windows 实现再决定，并在提交说明里写明有意的偏离。

## 版本与发布

版本号为日期式，写在 `HomoCalc/AppScope/app.json5`：

- `versionName` — `YY.MM.DD.NNN`，如 `26.11.17.001`（`NNN` 为当天构建序号，从 `001` 起）
- `versionCode` — 同一段数字去掉分隔符的整数，如 `261117001`
- `buildVersion` — 不带前导零的构建序号（schema 拒绝 `"001"`）

同一天再次发版时，`NNN` 与 `versionCode` 末三位一起递增，不可复用已发布的组合。

发布到 Gitee（`.dsh/skills/gitee-release.md` 描述了完整 API 流程，全程无需浏览器）：

```
bump app.json5 → devecocli check lint → node tools/build-release.mjs
→ commit & push main
→ git tag -a v<versionName> && git push tag
→ 创建 Release 并上传签名产物（HAP + APP 两个）
```

发布构建一次产出两种签名产物，Release 两个都要上传：

| 产物 | 路径 | 用途 |
|---|---|---|
| HAP | `HomoCalc/entry/build/release/outputs/default/entry-default-signed.hap` | 单模块安装包，`hdc install` 直接安装 |
| APP | `HomoCalc/build/outputs/release/HomoCalc-release-signed.app` | App Pack，上架/分发用，内含已签名的 HAP |

注意：

- 项目有两个 product，共用同一份代码，只有签名不同：`default` 绑本机调试证书（日常 `devecocli build` / `run` / 装模拟器），`release` 绑发布证书（出正式包）。发布必须用 `release`。
- 不带 `--product` 时 `devecocli build` 只走 `assembleHap`，只产出 HAP，**不会**生成 APP；需要 APP 时必须带 `--product`（发布即 `node tools/build-release.mjs`，内部固定 `--product release --build-mode release`）。
- 发布证书需自备：`HomoCalc/build-profile.json5` 的 `signingConfigs` 指向本机证书（`.p12`/`.cer`/`.p7b` 与加密口令），该文件 Git 忽略、不入库。调试证书签出的包只能本机安装，不能用于上架。
- `HomoCalc/build/` 整个目录被 `.gitignore` 的 `**/build` 排除，APP 产物不要提交进仓库，只作为 Release 附件上传。

环境变量 `GITEE_TOKEN`（Windows 用户级）必须存在。仓库：`https://gitee.com/system_administrator/homocalc.git`，默认分支 `main`。

## 已知差异与限制

- 货币模式内置静态汇率快照，支持在线更新：汇率信息行有刷新按钮（`ohos.permission.INTERNET`），固定使用 `https://open.er-api.com/v6/latest/USD` 作为 USD 基准汇率源；上次结果会缓存并在重启后恢复，未更新前界面标注数据时效。
- 绘图模式覆盖常用函数与不等式、最近点追踪、自定义参数滑块，尚未达到 Windows 版 GraphControl 的全部交互（如参数化方程）。
- 绘图页在 2in1 上默认沿用桌面端的 hover 方程行操作按钮；未检测到鼠标/触控板，或本次应用会话内使用过触摸后，操作按钮改为常驻，直到应用重启重新判断，避免只能悬停才能打开函数分析。
- 绘图「自动视图」在按方程拟合视口时会在多项式尾部把 y 轴拉得远大于内部极值区（如 `x⁴+x³−2x²−3x+2`）时，把 x 窗口收缩到内部极值附近再拟合 y，避免只显示巨大尾部的“对称 U 形”；抛物线、单调函数、三角与渐近线函数仍保持原版默认窗口/回退规则。
- 函数分析面板的文案与版式对齐 Windows 原版 `KeyGraphFeaturesPanel.xaml`（返回按钮 + 公式、20 号标题、12 号次要标题 + 14 号结果值、单调区间网格）；有理函数（多项式、分式、整数次幂）的定义域/零点/奇偶性/渐近线/极值/拐点/单调区间已符号化精确求解，二次根式与三次至四十次根式、二次参数的 `ln/log/exp`、反三角/双曲/反双曲函数的裸 x 与 `x+c` 形式，以及一般复合表达式的结构奇偶性也已精确求解；二次多项式零点用求根公式的精确形式排版（`x²−2` → `x = −√2`、`x = √2`，`x²+x−1` → `x = (−1 − √5)/2`、`x = (−1 + √5)/2`，有理根写最简分数、重根只写一次；分式分子、根式与对数内部的二次零点同样处理）；三次零点在可因式分解时给出有理根与二次形式（`x³−3x+2` → `x = −2`、`x = 1`），否则对三个实根用三角解法保留 `arccos` 与根式（`x³−2x²−3x+2` 的根为 `(2 ± √13 cos(arccos(8√13/169)/3) ± √39 sin(…))/3` 族形式），只有一个实根的三次式仍回退数值；极值/拐点坐标、y 截距与单调区间端点在可精确还原时写最简分数或根式（`x⁴+x³−2x²−3x+2` 的极大 `(−3/4, 773/256)`、拐点 `((−3 ± √57)/12, …)`，`(x²−1)/(x−2)` 的截距 `y = 1/2`）；`sin/cos/tan/sec/csc/cot(kx+φ)`（φ 为 π 的精确分数）按相位平移给出周期族结果；指数函数 `e^x`、`2^x`、`3^(2x+1)`（含常数倍与取负，如 `2·e^x`、`−e^x`）给出精确的定义域、开区间值域 `(0, ∞)`、无零点与渐近线 `y = 0`，`e^u` 在分析前统一按 `exp(u)` 处理（`e^(x^2)`、`e^(−x^2)` 因此复用二次/高次复合族的精确结果），`ln(cos(x) − 1)` 这类外层处处无定义的表达式直接给出定义域 `∅`；指数与三角的乘积 `e^x·sin(x)`、`e^x·cos(x)`（含常数倍/取负，指数与三角斜率同为 1–12 的整数）给出与 Windows 原版一致的零点族 `x = πn₁`、极值族 `(2πn₁ + 3π/4, √2e^(2πn₁ + 3π/4)/2)` 与拐点族，并且由指数因子一侧趋于 0、另一侧无界证明值域为 `ℝ`（原版此处给不出结论）；输入既接受 `π` 也接受 ASCII 写法 `pi`。三角函数的外层线性变换（`2·sin(x)`、`−sin(x)`、`sin(x)/2`、`sin(x)+1`、`2·sin(x)+3`）继承周期族并映射 y 值，相切零点（如 `sin(x)+1`）也能给出周期族；`|sin x|`、`|cos x|`、`|tan x|` 等绝对值的周期减半为 π、值域与极值也精确。同频正余弦叠加与乘积恒等式也精确：`sin(x)+cos(x)` 的值域为 `[-√2, √2]`、零点族 `x = π(4n₁ − 1)/4`、周期 `2π`；`3·sin(x)+4·cos(x)` 的合振幅恰为 `5`，`2·sin(x)+3·cos(x)` 的合相位不是 π 的分数，按 `arctan` 型相位族给出（零点 `x = πn₁ − arctan(3/2)`、极大 `(π(4n₁ + 1)/2 − arctan(3/2), √13)`）；`√3·sin(x)+cos(x)` 合振幅为 `2`、相位为 `π/6`；`sin(2x)+cos(2x)` 的周期缩为 `π`；`sin(x)·cos(x)` 化为倍角族 `sin(2x)/2`（值域 `[-0.5, 0.5]`、周期 `π`、奇函数），带根式系数（如 `√2·sin(x)·cos(x)`）也给出精确振幅 `√2/2`。带内层相位的叠加也保留相位：`sin(x+π/4)+cos(x+π/4)` 化为 `√2·cos(x)`（零点 `x = π(2n₁ − 1)/2`、偶函数），`sin(x+1)+cos(x+1)` 保留弧度相位；叠加后的竖直平移按精确的 `c ± R` 给出（`sin(x)+cos(x)+1` 的值域 `[1 - √2, 1 + √2]`、极大 `(π(8n₁ + 1)/4, 1 + √2)`、极小 `(π(8n₁ + 5)/4, 1 − √2)`，`sin(x)+cos(x)+2` 无零点，`sin(x)·cos(x)+1` 的值域 `[0.5, 1.5]`，当 `0 < |c| < R` 时零点仍回退采样）；非整数斜率按 `p/q` 缩放（`sin(x/2)+cos(x/2)` 周期 `4π`、零点 `π(4n₁ − 1)/2`，`sin(x/2)+2cos(x/2)` 的极大 `2πn₁ − 2arctan(2)`）；不同相位的组合在合向量 `P·sin(kx)+Q·cos(kx)` 的 `P/Q` 可识别为有理数或单个根式时合并（`sin(x+π/2)+cos(x)` 化为 `2·cos(x)`）。同斜率的三角乘积按积化和差归一化：`sin(x)·sin(x)` 的值域 `[0, 1]`、周期 `π`、相切零点族 `x = πn₁`、极大 `(π(2n₁ − 1)/2, 1)` 且为偶函数（`cos(x)·cos(x)` 同理，`2sin²(x)+1` → `[1, 3]`、`−sin²(x)` → `[−1, 0]`）；相位差为特殊角的组合也精确（`sin(x)·sin(x+π/3)` → `[−0.25, 0.75]`、`sin(x)·cos(x+π/2)` → `[−1, 0]`）。嵌套根式（如 `sin(x+π/4)+cos(x)`）、π 吸收斜率带普通相位、常数项无理的相位差（`sin(x)·sin(x+1)`）与异频乘积（`sin(x)·sin(2x)`）仍回退采样。外层 `ln`/`log` 的值域由可证明的内层精确值域合成（`ln(sin(2x)+√2)` 的端点即 `ln(√2 - 1)`、`ln(√2 + 1)`，`ln(x^2+1)` → `[0, ∞)`，`ln(cos(x)+0.5)` → `(-∞, ln(3/2)]`；`√2` 这类根式常数先做常数折叠，`−f`、`c·f`、`f+c` 仿射包装也逐层映射，如 `2·ln(sin(x)+√2)+1`）。其余表达式仍由数值采样估算，不保证与 Windows 完全一致。有理函数值域端点不再显示小数：二次分子除以一次分母时临界点保留闭式根式（`(x²+1)/(x−1)` 的值域 `(−∞, 2 - 2√2] ∪ [2 + 2√2, ∞)`，`(x²−1)/(x−2)` 为 `(−∞, 4 - 2√3] ∪ [4 + 2√3, ∞)`）；反三角外层的复合也给出精确值域（`atan(x²)` → `[0, π/2)`、`atan(x²+1)` → `[π/4, π/2)`、`asin(x²)`/`acos(x²)` → `[0, π/2]`，`asin(x²+2)` 直接给出空定义域/值域）；复合函数的拐点由符号化二阶导数的符号变化与二分法求数值根（`sin(sin(x))` 给出 `x = kπ`、`sin(tan(x))` 求出 `tan u = 2u` 的根）。水平渐近线与有理函数值域端点由 `model/cas/Limit.ets` 极限引擎统一给出；该引擎覆盖有理函数、常见初等函数与复合形式（如 `x·e^{-x}`、`sin(x)/x`、`1/(1+e^{-x})`），未覆盖形式显式返回未知，不用采样冒充极限结论。符号化改造路线见 [`docs/cas-port-plan.md`](docs/cas-port-plan.md)。
- 历史记录机制已对齐 Windows 原版（`calculator/src/CalcManager/CEngine/History.cpp` 与 `Calculator.Tests/HistoryTests.cs`）：条目把表达式与结果分开保存并按两行右对齐显示，按下等号（含裸 `0=`/`5=`）与新算式开始时的隐式结算都会入历史，连续等号会重复最近一次二元运算，标准模式在连算时逐条结算并重启算式（`1 + 2 + 3 =` 得到 `1 + 2=`、`2 + 3=` 两条），科学模式则整条算式只在等号时结算；一元运算在新数字或 `CE` 到来时隐式入历史、`C` 丢弃，括号表达式模式也保留一元记法。保留的差异：历史文案使用应用自己的紧凑函数记法（`sin(30)`、`x²(...)`、`√(...)`）而不是原版按语言与角度制生成的 `sin₀`/`sqr` 等资源串；科学模式括号外仍按输入顺序即时求值（原版科学模式始终按优先级）；括号表达式模式暂不支持 `%`；从历史恢复后直接按等号会记录 `结果=`，而不是原版那样重复写入被恢复的表达式。
- 页面恢复对齐原版：正常退出后重新打开回到上次所在页面（上次模式 + 转换器类别 + 货币币种对，存于 Preferences）；输入、历史、记忆等会话内容仍不做跨重启持久化。与原版一致，程序员模式没有历史记录面板，只有记忆面板。用户可见文案已全部迁移到本地化资源（base 中文默认 + en_US 英文等），切换语言需重启应用完全生效。

## 参考

- `docs/` — 单位转换器与日期计算器的逐字段移植规格
- `calculator/README.md` — Windows Calculator 官方说明
- Microsoft Calculator — MIT License，`calculator/LICENSE`

## 许可

本仓库采用 [MIT License](LICENSE)，版权归 BUGP Association 所有（`Copyright (c) 2026 BUGP Association`）。

- HarmonyOS 移植代码（`HomoCalc/`、`docs/` 及仓库根目录的文档）按上述 MIT 许可发布。
- `calculator/` 目录是 Microsoft Windows Calculator 的源码，仅作只读参考，保留其原始 MIT 许可与版权声明（`calculator/LICENSE`）以及第三方声明（`calculator/NOTICE.txt`）。该目录的代码不随本项目的 MIT 许可重新授权。
- 请勿提交任何签名私钥、证书或 `.env`/token 文件。
