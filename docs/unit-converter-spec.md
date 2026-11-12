# UnitConverter → ArkTS 移植规格

> Windows Calculator 单位转换器的结构化移植参考。所有数据均从 `calculator/` 只读源码提取，未修改任何源文件。
> 数据来源标注：`[源码]` = 直接从 XAML / C# / .resw / C++ 提取；`[推断]` = 由行为推断，需在实现时验证。

主要源文件：
- `calculator/src/Calculator/Views/UnitConverter.xaml` / `.xaml.cs`（780 / 437 行）
- `calculator/src/Calculator/Views/NumberPad.xaml`（125 行）
- `calculator/src/Calculator.ViewModels/UnitConverterViewModel.cs`（1525 行）
- `calculator/src/Calculator.ViewModels/DataLoaders/UnitConverterDataLoader.cs`（867 行，**所有单位与因子数据源**）
- `calculator/src/CalcManager/UnitConverter.cpp` / `.h`（944 行，引擎）
- `calculator/src/Calculator/Resources/{en-US,zh-CN}/Resources.resw`（本地化字符串）

---

## 1. 整体布局（竖向行结构）

外层 `Grid x:Name="UnitConverterRootGrid"`，共 7 行、4 列。默认（竖屏/窄屏）布局下的行定义 `[源码 UnitConverter.xaml L293-311]`：

| 行 | 名称 | 高度 | 用途 |
|---|---|---|---|
| 0 | `RowTopNav` | `{HamburgerHeightGridLength}` | 顶部汉堡导航栏（Hamburger + 模式标题），与主页共用 |
| 1 | `RowDisplay1` | `56*`（MinHeight 56） | **Value1**：第一个数值（"从"值），右对齐 `CalculationResult`，可点击激活输入 |
| 2 | `RowUnit1` | `32*`（MinHeight 32） | **Units1**：从单位 `ComboBox` 下拉选择器 |
| 3 | `RowDisplay2` | `56*`（MinHeight 56） | **Value2**：第二个数值（"到"值），实时换算结果，也可反向激活输入 |
| 4 | `RowUnit2` | `32*`（MinHeight 32） | **Units2**：到单位 `ComboBox` |
| 5 | `RowDltrUnits` | `Auto`（MinHeight 48） | **SupplementaryResults**：补充结果行（见下），货币模式显示汇率等式/时间戳/刷新 |
| 6 | `RowNumPad` | `272*` | **ConverterNumPad**：转换器数字键盘 |

列定义 `[L312-317]`：竖屏时仅 `ColumnLeft=1*`（NumPad 占满）；横屏 `LandscapeLayout`（宽高比 ≥1，`AspectRatioTrigger`）切为左右分栏：`ColumnLeft=1*`、`ColumnRight=1*`，NumPad 移到右半 `Grid.Row=1` `RowSpan=5` `Column=2` `ColumnSpan=2`，`RowNumPad` 高度置 0。Display/Unit 行改为 `4* / 2* / 4* / 2* / 2*`。

### Display 行细节 `[L528-558]`
`Value1Container` 内含三列：`CurrencySymbol1Block`（货币符号，非货币类不可见）+ `Value1`（`controls:CalculationResult`）。字体大小随窗口宽度自适应（`VisualStateGroup "Sizing"`）：
- `Wide`（≥1280×768）：`ValueLargeStyle`（MaxFontSize 46）、按钮 `NumericButtonStyle46`、Units 高 44
- `Wide640`（≥640 宽）：`ValueLargeStyle`、按钮 `NumericButtonStyle28`
- `DefaultLayout`（最小窗口）：`ValueMediumStyle`（MaxFontSize 40）、按钮 `NumericButtonStyle18`

`CalculationResult` 关键属性：`DisplayValue`（绑定 `ViewModel.Value1/Value2`）、`IsActive`（双向，标记哪个框在输入）、`FlowDirection` 跟随布局方向、右对齐。

### SupplementaryResults 行（第 5 行）
- 非货币类：`SupplementaryResults` 列表，显示"whimsical"（趣味）单位的换算结果（如 1 米 ≈ 多少曲别针），仅当列表非空时可见 `[ViewModel L404-405, L945-974]`。
- 货币类：显示 `CurrencyRatioEquality`（如 "1 USD = 0.9 EUR"）、`CurrencyTimestamp`、刷新按钮、离线提示。

---

## 2. 单位类别（Category）

`UnitConverterDataLoader.LoadData()` 中 `converterModes` 数组定义顺序 `[源码 L225-232]`。第 0 位是 Currency 占位（与 `NavCategoryManifest` 顺序对齐）。共 **13 个类别**：

| 顺序 | ViewMode | 英文名（resw `CategoryName_*Text`） | 中文名（zh-CN resw） | 支持负数 |
|---|---|---|---|---|
| 0 | Currency | Currency | 货币 | 否（无 Negate 键，走专门逻辑） |
| 1 | Volume | Volume | 体积 | 否 |
| 2 | Length | Length | 长度 | 否 |
| 3 | Weight | Weight and mass | 重量 | 否 |
| 4 | Temperature | Temperature | 温度 | **是** |
| 5 | Energy | Energy | 能量 | 否 |
| 6 | Area | Area | 面积 | 否 |
| 7 | Speed | Speed | 速度 | 否 |
| 8 | Time | Time | 时间 | 否 |
| 9 | Power | Power | 功率 | 否 |
| 10 | Data | Data | 数据 | 否 |
| 11 | Pressure | Pressure | 压强 | 否 |
| 12 | Angle | Angle | 角度 | **是** |

`SupportsNegative`（决定是否显示 Negate 键）`[源码 L239]`：仅 **Temperature、Power、Angle** 为 true。注意 Power 在此处支持负数（数据源），而 `NegateVisibility` 由 `Category.SupportsNegative` 驱动 `[ViewModel L32]`。

区域相关 `[源码 L215-221]`：`useUSCustomary`（美/利比里亚等）、`useFahrenheit`（美/FM/MH/PW/BS/KY/LR）、`useWattInsteadOfKilowatt`（英 GB）、`usePyeong`（日/台/朝/韩，面积多一个坪）。ArkTS 移植可先固定为 SI 区域或按设备区域判断。

---

## 3–6. 各类别单位完整列表与换算因子

基准说明：每个类别的因子以 `factor` 字段表示"该单位 = factor × 基准单位"。基准单位在表中已标出（factor=1 者）。换算公式：`目标值 = 源值 × (源factor / 目标factor)` `[源码 L738-758]`。

whimsical（趣味/比喻）单位标注 `whim`，正常换算但通常只用于 SupplementaryResults 展示，不应作为默认源/目标。`IsConversionSource/Target` 决定默认选中的"从/到"单位（见各表括号）。

### 3.1 长度 Length（基准 Meter，factor=1）`[源码 L551-568]`

| Unit | 英文 | 中文 | 缩写 | factor |
|---|---|---|---|---|
| Angstrom | Angstroms | 埃 | A | 1e-10 |
| Nanometer | Nanometers | 纳米 | nm | 1e-9 |
| Micron | Microns | 微米 | µm | 1e-6 |
| Millimeter | Millimeters | 毫米 | mm | 0.001 |
| Centimeter | Centimeters | 厘米 | cm | 0.01（SI 默认源→英寸目标） |
| **Meter** | Meters | 米 | m | **1** |
| Kilometer | Kilometers | 公里 | km | 1000 |
| Inch | Inches | 英寸 | in | 0.0254（US 默认源→厘米目标） |
| Foot | Feet | 英尺 | ft | 0.3048 |
| Yard | Yards | 码 | yd | 0.9144 |
| Mile | Miles | 英里 | mi | 1609.344 |
| NauticalMile | Nautical miles | 海里 | nmi | 1852 |
| Paperclip *(whim)* | paperclips | 曲别针 | — | 0.035052 |
| Hand *(whim)* | hands | 手 | — | 0.18669 |
| JumboJet *(whim)* | jumbo jets | 大型喷气式客机 | — | 76 |

### 3.2 温度 Temperature（**仿射换算，见 §6**）`[源码 L375-378, L668-689]`

| Unit | 英文 | 中文 | 缩写 |
|---|---|---|---|
| DegreesCelsius | Celsius | 摄氏度 | °C |
| DegreesFahrenheit | Fahrenheit | 华氏度 | °F |
| Kelvin | Kelvin | 开尔文 | K |

默认源/目标随 `useFahrenheit` 切换：华氏区域默认 °F→°C，其余 °C→°F `[源码 L376-377]`。

### 3.3 重量 Weight and mass（基准 Kilogram，factor=1）`[源码 L617-637]`

| Unit | 英文 | 中文 | 缩写 | factor |
|---|---|---|---|---|
| Milligram | Milligrams | 毫克 | mg | 1e-6 |
| Carat | Carats | 克拉 | CD | 0.0002 |
| Centigram | Centigrams | 厘克 | cg | 1e-5 |
| Decigram | Decigrams | 分克 | dg | 0.0001 |
| Gram | Grams | 克 | g | 0.001 |
| Decagram | Dekagrams | 十克 | dag | 0.01 |
| Hectogram | Hectograms | 百克 | hg | 0.1 |
| **Kilogram** | Kilograms | 千克 | kg | **1**（US 默认源→磅目标） |
| Tonne | Metric tonnes | 公吨 | t | 1000 |
| Pound | Pounds | 磅 | lb | 0.45359237（SI 默认源→千克目标） |
| Ounce | Ounces | 盎司 | oz | 0.028349523125 |
| Stone | Stone | 英石 | st | 6.35029318 |
| ShortTon | Short tons (US) | 短吨（美制） | ton (US) | 907.18474 |
| LongTon | Long tons (UK) | 长吨（英制） | ton (UK) | 1016.0469088 |
| Snowflake *(whim)* | snowflakes | 雪花 | — | 2e-6 |
| SoccerBall *(whim)* | soccer balls | 足球 | — | 0.4325 |
| Elephant *(whim)* | elephants | 大象 | — | 4000 |
| Whale *(whim)* | whales | 鲸鱼 | — | 90000 |

> 注：Carat 缩写在 zh-CN resw 中为 "CD"（疑似本地化笔误，en-US 也是 "CD"），移植时建议用 "ct"。此条为观察，非源码强制。

### 3.4 面积 Area（基准 SquareMeter，factor=1）`[源码 L478-495]`

| Unit | 英文 | 中文 | 缩写 | factor |
|---|---|---|---|---|
| SquareMillimeter | Square millimeters | 平方毫米 | mm² | 1e-6 |
| SquareCentimeter | Square centimeters | 平方厘米 | cm² | 0.0001 |
| **SquareMeter** | Square meters | 平方米 | m² | **1**（US 默认源→平方英尺目标） |
| SquareKilometer | Square kilometers | 平方公里 | km² | 1000000 |
| Hectare | Hectares | 公顷 | ha | 10000 |
| SquareFoot | Square feet | 平方英尺 | ft² | 0.09290304（SI 默认源→平方米目标） |
| SquareInch | Square inches | 平方英寸 | in² | 0.00064516 |
| SquareYard | Square yards | 平方码 | yd² | 0.83612736 |
| SquareMile | Square miles | 平方英里 | mi² | 2589988.110336 |
| Acre | Acres | 英亩 | ac | 4046.8564224 |
| Hand *(whim)* | hands | 手 | — | 0.012516104 |
| Paper *(whim)* | sheets of paper | 纸张 | — | 0.06032246 |
| SoccerField *(whim)* | soccer fields | 足球场 | — | 10869.66 |
| Castle *(whim)* | castles | 城堡 | — | 100000 |
| Pyeong *(仅日/台/朝/韩)* | Pyeong | 坪 | Pyeong | 400/121 ≈ 3.305785124 |

### 3.5 体积 Volume（基准 Milliliter = CubicCentimeter = 1）`[源码 L591-616]`

基准 mL 与 cc 同为 1（双基准）。`Liter=1000`。

| Unit | 英文 | 中文 | 缩写 | factor |
|---|---|---|---|---|
| **Milliliter** | Milliliters | 毫升 | mL | **1**（US 默认源→茶匙(美)目标） |
| CubicCentimeter | Cubic centimeters | 立方厘米 | cm³ | 1 |
| Liter | Liters | 升 | L | 1000 |
| CubicMeter | Cubic meters | 立方米 | m³ | 1000000 |
| TeaspoonUS | Teaspoons (US) | 茶匙（美制） | tsp. (US) | 4.92892159375（SI 默认源→毫升目标） |
| TablespoonUS | Tablespoons (US) | 汤匙（美制） | tbsp. (US) | 14.78676478125 |
| FluidOunceUS | Fluid ounces (US) | 液盎司（美制） | fl oz (US) | 29.5735295625 |
| CupUS | Cups (US) | 杯（美制） | cup (US) | 236.588237 |
| PintUS | Pints (US) | 品脱（美制） | pt (US) | 473.176473 |
| QuartUS | Quarts (US) | 夸脱（美制） | qt (US) | 946.352946 |
| GallonUS | Gallons (US) | 加仑（美制） | gal (US) | 3785.411784 |
| CubicInch | Cubic inches | 立方英寸 | in³ | 16.387064 |
| CubicFoot | Cubic feet | 立方英尺 | ft³ | 28316.846592 |
| CubicYard | Cubic yards | 立方码 | yd³ | 764554.857984 |
| TeaspoonUK | Teaspoons (UK) | 茶匙（英制） | tsp. (UK) | 5.91938802083 |
| TablespoonUK | Tablespoons (UK) | 汤匙（英制） | tbsp. (UK) | 17.7581640625 |
| FluidOunceUK | Fluid ounces (UK) | 液盎司（英制） | fl oz (UK) | 28.4130625 |
| PintUK | Pints (UK) | 品脱（英制） | pt (UK) | 568.26125 |
| QuartUK | Quarts (UK) | 夸脱（英制） | qt (UK) | 1136.5225 |
| GallonUK | Gallons (UK) | 加仑（英制） | gal (UK) | 4546.09 |
| CoffeeCup *(whim)* | coffee cups | 咖啡杯 | — | 236.5882 |
| Bathtub *(whim)* | bathtubs | 浴缸 | — | 378541.2 |
| SwimmingPool *(whim)* | swimming pools | 游泳池 | — | 3750000000 |

### 3.6 速度 Speed（基准 CentimetersPerSecond，factor=1）`[源码 L638-650]`

| Unit | 英文 | 中文 | 缩写 | factor |
|---|---|---|---|---|
| **CentimetersPerSecond** | Centimeters per second | 厘米/秒 | cm/s | **1** |
| MetersPerSecond | Meters per second | 米/秒 | m/s | 100 |
| KilometersPerHour | Kilometers per hour | 公里/小时 | km/h | 27.777…(=100/3.6)（US 默认源→mph 目标） |
| MilesPerHour | Miles per hour | 英里/小时 | mph | 44.7（SI 默认源→km/h 目标） |
| FeetPerSecond | Feet per second | 英尺/秒 | ft/s | 30.48 |
| Knot | Knots | 节 | kn | 51.44 |
| Mach | Mach | 马赫 | M | 34030 |
| Turtle *(whim)* | turtles | 海龟 | — | 8.94 |
| Horse *(whim)* | horses | 马 | — | 2011.5 |
| Jet *(whim)* | jets | 喷气式飞机 | — | 24585 |

### 其余 7 类别（单位数 / 基准 / factor 摘要）`[源码 L496-580, L651-665]`

- **数据 Data**（38 单位，基准 Megabyte=1）：Bit 1.25e-7、Nibble 5e-7、Byte 1e-6、Kilobyte 0.001、Megabyte 1、Gigabyte 1000、Terabyte 1e6、Petabyte 1e9、Exabyte 1e12、Zettabyte 1e15、Yottabyte 1e18；bit 系 Kilo/Mega/Giga/Tera/Peta/Exa/Zetta/Yottabit = 0.000125 / 0.125 / 125 / 125000 / 1.25e8 / 1.25e11 / 1.25e14 / 1.25e17；IEC 二进制 KiB 0.001024、MiB 1.048576、GiB 1073.741824、TiB 1099511.627776、PiB 1.125899906842624e9、EiB 1.152921504606847e12、ZiB 1.180591620717411e15、YiB 1.208925819614629e18（bit 版 ÷8）；whim：FloppyDisk 1.47456、CD 700、DVD 4700。默认源/目标 Gigabyte→Megabyte。
- **能量 Energy**（基准 Joule=1）：ElectronVolt 1.602176565e-19、Joule 1、Kilojoule 1000、Calorie 4.184、Kilocalorie 4184、BritishThermalUnit 1055.056、Foot-Pound 1.3558179483314、Kilowatthour 3600000；whim：Battery 9000、Banana 439614、SliceOfCake 1046700。默认 Joule→Kilocalorie。
- **功率 Power**（基准 Watt=1）：Watt 1、Kilowatt 1000、Horsepower 745.69987158227022、Foot-PoundPerMinute 0.0225969658055233、BTUPerMinute 17.58426666666667；whim：LightBulb 60、Horse 745.7、TrainEngine 2982799.486329081。默认（SI）Kilowatt→Horsepower；GB 区域 Watt 为默认源。
- **时间 Time**（基准 Second=1）：Microsecond 1e-6、Millisecond 0.001、Second 1、Minute 60、Hour 3600、Day 86400、Week 604800、Year 31557600（=365.25 天）。默认 Hour→Minute。
- **压强 Pressure**（基准 Atmosphere=1）：Atmosphere 1、Bar 0.9869232667160128、KiloPascal 0.0098692326671601、MillimeterOfMercury 0.0013155687145324、Pascal 9.869232667160128e-6、PSI 0.068045961016531。默认 Atmosphere→Bar。
- **角度 Angle**（基准 Degree=1，支持负数）：Degree 1、Radian 57.29577951308233（=180/π）、Gradian 0.9。默认 Degree→Radian。
- **货币 Currency**：占位类别，数据来自 `CurrencyDataLoader`（在线汇率），不在本次移植范围；非货币类别的 `SupportsCategory` 排除它 `[源码 L862-865]`。

---

## 4. 交互流程

### 4.1 双框输入模型 `[源码 ViewModel L553, L843-886]`
- 两个显示框 `Value1`（从）和 `Value2`（到）**都可被激活输入**。点击某框 → `IsActive=true` → 该框成为"源"，另一框显示实时换算结果。
- `OnSwitchActive`：切换活跃框时交换 `_value1cp`（Source/Target）、交换两个未本地化数值字符串 `_valueFromUnlocalized/_valueToUnlocalized`，并调用引擎 `_model.SwitchActive(fromValue)`。
- 默认 `Value1Active=true`。

### 4.2 数字输入 `[源码 ViewModel L888-923]`
- 按键 → `OnButtonPressed` → `CommandFromButtonId` 映射到 `UnitConverterCommand`（Zero…Nine、Decimal、Negate、Backspace、Clear）→ `_model.SendCommand(command)`。
- **无运算符**：`CommandFromButtonId` 的 switch 只处理 数字/Decimal/Negate/Backspace/Clear，其余返回 `None`（转换器键盘不发送 +−×÷）。
- 达到最大小数位后 `_isInputBlocked=true`，除 Clear/Backspace 外忽略输入 `[L908-917]`。下拉框展开时 Clear 被忽略 `[L902-904]`。

### 4.3 实时换算 `[源码 UnitConverter.cpp 引擎]`
- 每次输入命令、切换单位或切换活跃框后，引擎重算并回调 `UpdateDisplay(from, to)` 与 `UpdateSupplementaryResults`，刷新 `Value1/Value2` 与补充结果行。
- 换算方向：由当前活跃框决定源；结果写入另一框。

### 4.4 单位选择 `[源码 UnitConverter.xaml.cs OnUnitSelectionChanged, ViewModel OnUnitChanged L799-842]`
- 两个 `ComboBox`（Units1/Units2）共用同一 `ItemsSource = ViewModel.Units`（当前类别全部单位）。
- 选择后调用 `_model.SetCurrentUnitTypes(from, to)` 通知引擎，并触发重算；同时 `SaveUserPreferences()` 持久化。
- `IsDropDownEnabled = Units.Count > 0 && Units[0].ModelUnitID() != -1` `[L1088]`（数据未加载时禁用下拉与键盘）。

### 4.5 默认源/目标单位
由 `AddUnit(..., isSource, isTarget, ...)` 的区域参数决定 `[源码 L276-458]`。例如长度：SI 区域 `Centimeter` 为源、`Inch` 为目标；US 区域相反。移植可先取各表 `factor` 中 `useSI` 路径的默认对。

### 4.6 支持负数
Temperature / Power / Angle 类别显示 Negate 键（`ConverterNegateButton`，`Visibility` 绑定 `CurrentCategory.NegateVisibility`），其余类别该键隐藏 `[XAML L765-776]`。

---

## 5. NumPad（转换器数字键盘）

### 5.1 结构 `[源码 UnitConverter.xaml L703-777]`
`ConverterNumPad` Grid，5 行 × 3 列：
- **第 0 行**（`Grid.Column=1, Span=2`）"Display controls" 区：`ClearEntryButtonPos0`（**CE**，ButtonId=Clear）+ `BackSpaceButtonSmall`（**⌫**，ButtonId=Backspace）。
- **第 1–4 行**（`Grid.RowSpan=4, ColumnSpan=3`）：`<local:NumberPad>`（复用标准计算器的 NumberPad 控件）。
- **第 4 行第 0 列**：`ConverterNegateButton`（**±**，ButtonId=Negate），仅负数类别可见。

### 5.2 NumberPad 控件 `[源码 NumberPad.xaml]`
4 行 × 3 列，纯数字键盘（**无运算符列**）：
- 7 8 9
- 4 5 6
- 1 2 3
- 0 . （`DecimalSeparatorButton`，`IsEnabled` 绑定 `IsDecimalEnabled`）

### 5.3 与标准计算器键盘的差异（关键）
| 项 | 标准计算器 | 转换器 |
|---|---|---|
| 数字 0–9 | 有 | 有（复用 NumberPad） |
| 小数点 | 有 | 有 |
| 运算符 + − × ÷ | 有 | **无**（NumberPad 不含运算符，无 operators panel） |
| 等号 = | 有（蓝色） | **无** |
| CE / C | 有 | 仅 **CE**（Clear） |
| 退格 ⌫ | 有 | 有 |
| ±（Negate） | 有 | 有，但**仅负数类别显示**（温度/功率/角度） |
| %、1/x、x²、√ | 有 | **无** |
| 内存 MC/MR/M+/M− | 有 | **无** |
| 括号 / 函数 | 科学模式 | **无** |

结论：转换器键盘 = **数字 + 小数点 + CE + 退格 +（条件性）±**，共 10–11 个键，无任何运算/等号/内存键。ArkTS 直接复用现有 Standard 数字键盘组件，去掉运算符列即可。

---

## 6. 换算逻辑

### 6.1 比例类（除温度外的全部类别）`[源码 L738-758]`
每个单位有基准因子 `factor`（§3 各表）。对源单位 `s`（factor `fs`）与目标单位 `t`（factor `ft`）：

```
result = value × (fs / ft)
```
即 `UnitConversionEntry.Ratio = sourceFactor / targetFactor`，`Offset=0`，`OffsetFirst=false`。

### 6.2 温度仿射换算（**explicit conversion**）`[源码 L668-689]`
温度用显式 `(ratio, offset, offsetFirst)` 三元组覆盖。公式（`offsetFirst=true` 表示先加 offset 再乘 ratio）：

```
若 offsetFirst = false :  result = value × ratio + offset
若 offsetFirst = true  :  result = (value + offset) × ratio
```

显式表（源 → 目标）：

| 源 | 目标 | ratio | offset | offsetFirst | 等价公式 |
|---|---|---|---|---|---|
| °C | °C | 1 | 0 | false | `v` |
| °C | °F | 1.8 | 32 | false | `v×1.8 + 32` |
| °C | K | 1 | 273.15 | false | `v + 273.15` |
| °F | °C | 0.5555…(=5/9) | −32 | **true** | `(v − 32) × 5/9` |
| °F | °F | 1 | 0 | false | `v` |
| °F | K | 0.5555…(=5/9) | 459.67 | **true** | `(v + 459.67) × 5/9` |
| K | °C | 1 | −273.15 | **true** | `v − 273.15` |
| K | °F | 1.8 | −459.67 | false | `v×1.8 − 459.67` |
| K | K | 1 | 0 | false | `v` |

> 移植建议：ArkTS 中为温度单独实现 `convertTemp(value, from, to)`，或统一实现 `apply(value, ratio, offset, offsetFirst)`（`offsetFirst ? (value+offset)*ratio : value*ratio+offset`），非温度类别 `offset=0, offsetFirst=false`，这样一套公式即可覆盖全部类别。

### 6.3 ArkTS 数据模型建议
从 §3 各表可直接生成常量表：

```typescript
interface UnitDef { id: string; name: string; abbr: string; factor: number; isWhimsical?: boolean; }
interface TempConv { ratio: number; offset: number; offsetFirst: boolean; }

const LENGTH: UnitDef[] = [ /* {id:'Meter', factor:1, ...} */ ];
const TEMP_EXPLICIT: Record<string, Record<string, TempConv>> = { /* Celsius:{Fahrenheit:{ratio:1.8,offset:32,offsetFirst:false},...} */ };

function convert(value: number, from: UnitDef, to: UnitDef): number {
  return value * (from.factor / to.factor);
}
```
温度单独走 `TEMP_EXPLICIT`。whimsical 单位参与正常换算，但 UI 上仅用于 SupplementaryResults 展示。

---

## 7. 源码依据 / 推断标注

**有源码依据**：§1 全部行高与元素名、§2 类别列表与顺序及 SupportsNegative、§3 全部单位名/缩写/因子（取自 `UnitConverterDataLoader.cs` 与 en-US/zh-CN `Resources.resw`）、§4 交互流程、§5 键盘布局与差异、§6 全部换算公式与温度三元组。全部为真实提取值，无编造。

**推断 / 需注意**：
- Carat 缩写 "CD"（应为 "ct"）：源 resw 即如此，移植建议修正，属观察非强制。
- 各类别默认"从/到"单位对：源码由区域标志在 `AddUnit` 调用点决定（已在各表标注 US/SI 路径），完整运行时行为需结合设备区域验证。
- Currency 类别（第 0 位）：仅占位，依赖在线 `CurrencyDataLoader`，本次未提取其单位。
- Power 类别 `SupportsNegative=true`（数据源 L239 含 Power），但实际 Power 单位因子均为正，负值仅数学允许；UI 是否真显示 ± 键建议在设备上核对。
- 横屏/平板自适应断点（1280×768、640 宽）为 XAML `AdaptiveTrigger` 值，ArkTS 需映射到 `breakpoints` 或媒体查询。
