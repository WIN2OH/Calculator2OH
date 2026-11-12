# Windows Calculator — DateCalculator 移植规格（HarmonyOS ArkTS）

来源（只读参考，未修改）：
- `calculator/src/Calculator/Views/DateCalculator.xaml`（965–1232 为实际 UI 布局，前半为样式）
- `calculator/src/Calculator/Views/DateCalculator.xaml.cs`（事件回调）
- `calculator/src/Calculator.ViewModels/DateCalculatorViewModel.cs`
- `calculator/src/Calculator.ViewModels/Common/DateCalculator.cs`（`DateCalculationEngine` 真实算法）
- `calculator/src/Calculator/Resources/en-US/Resources.resw`（标签文案）

标注约定：**[源码]** = 直接取自上述文件；**[推断]** = ArkTS 落地时补的合理实现建议。

> 重要修正：本版本**没有**"含首含尾 / include end date" 复选框。差值语义是 `endDate - startDate`（不含末尾额外 +1）。下文第 5 节说明差值的确切边界处理。

---

## 1. 两种计算模式

模式由顶部一个 `ComboBox`（`DateCalculationOption`）切换，两个选项：

| ComboBox 项 | 绑定状态 | 含义 |
| --- | --- | --- |
| `Date_DifferenceOption` → "Difference between dates" | `IsDateDiffMode = true` | 日期差值 |
| `Date_AddSubtractOption` → "Add or subtract days" | `IsDateDiffMode = false`（经取反绑定） | 日期加减 |

默认 `SelectedIndex = 0`，即默认进入**日期差值**模式。[源码 xaml:1004-1042]

### 1.1 日期差值（Difference between dates）`DateDiffGrid`（xaml:1046-1100）

输入控件：
- `CalendarDatePicker DateDiff_FromDate` — Header "From"（`DateDiff_FromHeader.Header`），`DateChanged="FromDate_DateChanged"`。
- `CalendarDatePicker DateDiff_ToDate` — Header "To"（`DateDiff_ToHeader.Header`），`DateChanged="ToDate_DateChanged"`。

输出展示（从上到下）：
- Caption 标签 "Difference"（`Date_DifferenceLabel.Text`）。
- `TextBlock DateDiffAllUnitsResultLabel` — 显示**年/月/周/日组合**结果，绑定 `ViewModel.StrDateDiffResult`，`IsTextSelectionEnabled=True`，可复制。
- 第二个 `TextBlock` — 显示**总天数**，绑定 `ViewModel.StrDateDiffResultInDays`。仅当 `IsDiffInDays == false` 时可见（`BooleanToVisibilityNegationConverter`）。

按钮：**无计算按钮**，选完日期即时计算（差值模式无 "Calculate" 按钮）。

差值结果展示规则（ViewModel.UpdateDisplayResult, VM:229-273）：
- 若计算失败（结果为 `DateDifferenceUnknown`）：显示资源 `CalculationFailed`，隐藏天数行。
- 若 `Day == 0`：显示 `Date_SameDates`（"The two dates are the same"），隐藏天数行（`IsDiffInDays=true`）。
- 若组合结果为空（Year/Month/Week 全 0）或未知：只显示天数（`GetDateDiffStringInDays`），隐藏组合行。
- 否则：同时显示组合行 + 天数行。

### 1.2 日期加减（Add or subtract days）`AddSubtractDateGrid`（xaml:1103-1231）

输入控件：
- `CalendarDatePicker AddSubtract_FromDate` — Header "From"（`AddSubtract_Date_FromHeader.Header`），`DateChanged="AddSubtract_DateChanged"`。
- 加减方向：两个 `RadioButton`（xaml:1137-1152）：
  - `AddOption` Content "Add"（`IsChecked` ↔ `IsAddMode`）。
  - `SubtractOption` Content "Subtract"（`IsChecked` ↔ `!IsAddMode`，经 `BooleanNegationConverter`）。
  - 两者共用 `Checked="AddSubtractOption_Checked"`。
- 加减量（`DateOffsetGrid`，xaml:1157-1214）：三组 `ComboBox`，均为 `ItemsSource=ViewModel.OffsetValues`（0..999 的本地化数字串），`MinWidth=84`：
  - `YearsValue` — Label "Years"，`SelectedIndex` ↔ `ViewModel.YearsOffset`。
  - `MonthsValue` — Label "Months"，`SelectedIndex` ↔ `ViewModel.MonthsOffset`。
  - `DaysValue` — Label "Days"，`SelectedIndex` ↔ `ViewModel.DaysOffset`。
  - 事件：`SelectionChanged="OffsetValue_Changed"`，`DropDownClosed="OffsetDropDownClosed"`。

输出展示：
- Caption 标签 "Date"（`DateLabel.Text`）。
- `TextBlock DateResultLabel` — 绑定 `ViewModel.StrDateResult`，字体大小跟随差值结果标签，可选、可复制、`LiveSetting=Polite`。

按钮：**无计算按钮**，改动任一输入即时重算。

越界处理：若 `AddDuration/SubtractDuration` 返回 null，`_isOutOfBound = true`，结果显示 `Date_OutOfBoundMessage`（"Date out of Bound"）。

---

## 2. 整体布局（从上到下）

根 `Grid DateCalculatorGrid`（xaml:965-1232），`Margin="16,0,16,0"`，三行：
1. `Row 0`：`1*`，`MinHeight=HamburgerHeight`，`MaxHeight=52` — **顶部导航/汉堡行**（模式标题区域；注意本文件只占位，实际汉堡按钮在 `MainPage` 层，`MainPage.xaml.cs:613 EnsureDateCalculator` 把本控件挂进主页面）。
2. `Row 1`：`Auto` — **计算类型 `ComboBox`**（`DateCalculationOption`）。
3. `Row 2`：`8*` — **模式内容区**，两个互斥 Grid 叠放：
   - `DateDiffGrid`（`Visibility = IsDateDiffMode`）。
   - `AddSubtractDateGrid`（`Visibility = !IsDateDiffMode`，`x:DeferLoadStrategy="Lazy"`，首次加载 `AddSubtractDateGrid_Loaded`）。

列定义：`C0=*`，`C1=0`。自适应（`VisualStateGroup`，xaml:980-1001）：
- `LeftAlignedLayout`（`MinWindowWidth=480`）：`C0=456`，`C1=*`，结果字体 `FontSize=20`。
- `DefaultLayout`（`MinWindowWidth=0`）：结果字体 `FontSize=14`。

差值/加减内部各自行高用 `1*` + `MaxHeight` 做间距微调，落地 ArkTS 时可用等价 padding/间距替代。[推断]

`AutomationProperties.LandmarkType="Main"` 在根 Grid 上。[源码]

---

## 3. 日期选择控件

- Windows 用 `CalendarDatePicker`（`Style=DateCalculation_CalendarPickerStyle`），点击展开一个 `CalendarView` 日历浮层（flyout）。日/月/年在日历里点选，Header 下方显示已选日期。[源码 xaml:70-961 为其模板/样式]
- 差值模式两个（From / To）；加减模式一个（From）。
- **ArkTS 落地建议**：HarmonyOS 无同名控件，可用 `DatePicker`（带 `lunar` 可选）或 `CalendarPicker` 组件，外层用 `MenuItem`/自定义浮层模拟。日期值统一存为 `Date`（或 y/m/d 三字段），变更时回调 `FromDate_DateChanged` / `ToDate_DateChanged` / `AddSubtract_DateChanged` 的等价逻辑。[推断]

日期初始化（VM:89-97）：构造时用 `Windows.Globalization.Calendar`（UTC 时区）取今天，差值模式的 From/To、加减模式的 StartDate、结果全部初始化为今天。`ClipTime`（VM:334-344）把时分秒归零到 UTC 午夜。**差值计算前 From/To 都会 `ClipTime`**；加减模式的 `StartDate` 用原始 today（未 clip）。[源码]

---

## 4. 加减参数控件

- 三列 `ComboBox`（Years/Months/Days），数据源 `OffsetValues` = `0..999` 的字符串列表（`MaxOffsetValue = 999`，VM:17,102-108）。`SelectedIndex` 直接等于数值（index 0 → 0 天，index 12 → 12 月）。
- 加减方向用 `RadioButton`（Add / Subtract）二选一，绑定 `IsAddMode`（bool）。默认 `IsAddMode = true`（VM:70），即默认 Add。[源码]
- **ArkTS 落地建议**：三个 `Select`/`Picker`（0–999），加一个 `Radio`/`SegmentedButton` 切换加/减。[推断]

---

## 5. 日期运算逻辑（真实算法，来自 `DateCalculationEngine`）

数据结构（`Common/DateCalculator.cs`）：

```csharp
[Flags] enum DateUnit { Year=0x01, Month=0x02, Week=0x04, Day=0x08 }
struct DateDifference { int Year, Month, Week, Day; }
```

`DateDifferenceUnknown` = 四字段全 `int.MinValue`。引擎用 `Windows.Globalization.Calendar`（UTC，可切日历系统）。

### 5.1 日期加减 — AddDuration / SubtractDuration（cs:73-131）

- `AddDuration(startDate, duration)`：
  - `SetDateTime(startDate)`；若日历系统是 Japanese 先切 Gregorian 做数学。
  - 顺序：**年 → 月 → 日**（`AddYears(duration.Year)` → `AddMonths(duration.Month)` → `AddDays(duration.Day)`，跳过 0）。
  - 返回 `GetDateTime()`；`ArgumentException` 时返回 null（→ 越界）。
- `SubtractDuration(startDate, duration)`：
  - 顺序**与 Add 相反：日 → 月 → 年**（`AddDays(-Day)` → `AddMonths(-Month)` → `AddYears(-Year)`）。注释明确："For Subtract the algorithm is different than Add: smaller units first, then larger." [源码 cs:112-115]
  - 结果若 `>= s_minSupportedDate`（1601-01-01，FILETIME 纪元下限）才返回，否则 null。
- **月末/闰年处理**：完全依赖底层日历的 `AddYears/AddMonths/AddDays` 语义 —— 即 .NET/WinRT 日历的"月末钳制"。例如 1月31日 + 1 个月，日历会钳到 2 月最后一个有效日（非闰年 2/28、闰年 2/29）。这是日历组件的标准行为，源码未手写钳制逻辑。[源码语义，依据 AddMonths 契约]
- 例外/越界：捕获 `ArgumentException` → 返回 null → ViewModel 置 `_isOutOfBound` → 显示 "Date out of Bound"。

### 5.2 日期差值 — TryGetDateDifference（cs:133-233）

输入 `date1, date2, outputFormat`：
1. **排序**：`startDate = min(date1,date2)`，`endDate = max(...)`（差值恒为非负）。[cs:135-146]
2. `pivotDate = startDate`；`daysDiff = GetDifferenceInDays(startDate, endDate)`（按 UTC ticks 整除 `c_day`）。
3. 若 `outputFormat` 含非 Day 位（`& 7 != 0`）：
   - 取 `daysInMonth = calendar.NumberOfDaysInThisMonth(startDate)`（闰年自动正确）。
   - 取 `daysInYear = Σ 各月天数(endDate 所在年)`（`approximateDaysInYear`，闰年 366）。
   - `daysIn[] = { daysInYear, daysInMonth, 7, 1 }`，对应 Year/Month/Week/Day。
   - 对 unitIndex 0..2（Year/Month/Week）迭代：
     - 初值 `differenceInDates[unitIndex] = daysDiff / daysIn[unitIndex]`（**用天数除以近似单位天数做初猜**）。
     - `pivotDate = AdjustCalendarDate(tempPivotDate, unit, 猜测值)`（真实日历加法）。
     - 内层 do/while：`tempDaysDiff = GetDifferenceInDays(pivot, endDate)`；
       - `< 0`：猜多了 → `differenceInDates[unitIndex] -= 1`，pivot 回退重算，`isEndDateHit=true`（下一轮 break）。
       - `> 0`：还能再进一个单位 → 试 `+1`，成功则 `+= 1` 继续；`ArgumentException`（超日历上限）则 break。
       - 直到 `tempDaysDiff == 0` 或命中上限。
     - 用 `signedDaysDiff` 更新剩余 `daysDiff`；若 `< 0` 返回 null。
   - 日历上限（如年份太大）通过捕获 `ArgumentException` 并把该单位计数减 1 处理（`overshoot` 回退，cs:178-183）。
4. `differenceInDates[3] = daysDiff`（剩余天数，0..6，因为 week 已抽走）。
5. 返回 `{ Year, Month, Week, Day }`。

要点：**这是"日历精确"差值** —— 年/月按真实日历加法反向逼近，周=剩余天数/7，日=余数。所以 2024-01-31 → 2024-03-01 这类跨月/闰年都会得到日历正确结果，而不是简单 ticks 除法。[源码]

`AdjustCalendarDate(date, unit, diff)`（cs:276-312）：SetDateTime 后按 unit 调 `AddYears/AddMonths/AddWeeks`（Week 走 `AddWeeks`），Japanese→Gregorian 转换，finally 恢复原日历系统。

`GetDifferenceInDays`（cs:235-239）：`(date2.UTC - date1.UTC) / c_day` 整除。

### 5.3 ViewModel 的输出格式选择（VM:182-227, 287-325）

- 差值算两次：`allDateUnitsOutputFormat = Year|Month|Week|Day` 得 `_dateDiffResult`；`daysOutputFormat = Day` 得 `_dateDiffResultInDays`。
- `GetDateDiffString()`（VM:300-318）：按 **年 → 月 → 周 → 日** 拼接，只拼 >0 的段；单复数取 `Date_Year/Date_Years` 等；用 `listSeparator`（本地化列表分隔符 + 空格）连接。若全为 0（`parts.Count==0`）强制拼 Day 段。
- `GetDateDiffStringInDays()`（VM:320-325）：`"<n> day/days"`，单复数按 `Day==1`。
- 加减结果：`_dateTimeFormatter.Format(_dateResult)`，格式 `"longdate"`，`TwentyFourHour` 时钟，按当前输入法语言/地区/日历标识。[VM:292-297]

---

## 6. 结果展示格式（汇总）

差值模式：
- 组合格式（主结果 `StrDateDiffResult`）：`"X year(s), Y month(s), Z week(s), W day(s)"`（英文资源），仅 >0 段，逗号+空格分隔；同日 → `Date_SameDates`；仅差天数 → 直接显示天数串。
- 天数格式（`StrDateDiffResultInDays`）：`"N day(s)"`，显示在主结果下方，仅当存在组合结果时可见。

加减模式：
- `StrDateResult` = longdate 格式的结果日期（如 "Saturday, January 31, 2026"），本地化。
- 越界 → `"Date out of Bound"`。

资源键（en-US）：
- 选项：`Date_DifferenceOption`="Difference between dates"，`Date_AddSubtractOption`="Add or subtract days"。
- 头部：`DateDiff_FromHeader`="From"，`DateDiff_ToHeader`="To"，`AddSubtract_Date_FromHeader`="From"。
- 加减方向：`AddOption`="Add"，`SubtractOption`="Subtract"。
- 偏移标签：`YearsLabel`="Years"，`MonthsLabel`="Months"，`DaysLabel`="Days"。
- 结果标签：`Date_DifferenceLabel`="Difference"，`DateLabel`="Date"。
- 单位：`Date_Year/Date_Years`="year/years"，`Date_Month/Months`，`Date_Week/Weeks`，`Date_Day/Days`="day/days"。
- 状态：`Date_SameDates`，`Date_OutOfBoundMessage`="Date out of Bound"，`CalculationFailed`。

---

## 7. ArkTS 移植清单（结构化）

状态（`DateCalculatorState`）：
- `isDateDiffMode: boolean = true`；`isAddMode: boolean = true`。
- `fromDate/toDate/startDate: Date`（今天初始化）。
- `yearsOffset/monthsOffset/daysOffset: number = 0`。
- `strDateDiffResult/strDateDiffResultInDays/strDateResult: string`；`isDiffInDays: boolean`。

核心算法（建议单独 `DateCalcEngine.ets`）：
- `addDuration(start, {y,m,d})`：年→月→日；用 JS `Date` + 月末钳制（见下）。
- `subtractDuration(start, {y,m,d})`：**日→月→年**；下限检查（1601-01-01 或自定下限）。
- `getDateDifference(d1, d2)`：排序 → 年/月/周/日 逐单位日历逼近（复刻 5.2）；返回 `{year,month,week,day}`。
- 月末钳制 helper：`addMonthsClamp(y,m,d,n)` —— 先加月，若目标月无该日则取目标月最后一天。[对应 5.1 语义]

UI：
- `ComboBox` → `Select`/`Picker`（两个模式项，默认 index 0）。
- `CalendarDatePicker` → HarmonyOS `DatePicker`/`CalendarPicker`（差值 2 个、加减 1 个，Header 用 From/To/From）。
- 加减方向 → `Radio`（Add/Subtract，绑 `isAddMode`）。
- 偏移 → 3 个 `Select`(0–999)：Years/Months/Days。
- 结果区 → `Text`（可长按复制），差值模式显示组合行 + 天数行；加减模式显示结果日期 + 越界文案。

交互：所有输入变更即时重算（无 Calculate 按钮）。自适应：窄屏结果字号 14，宽屏（≥480）布局换列、字号 20。[推断落地]
