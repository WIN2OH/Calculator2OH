# Agent Handoff Guide

`README.md` is the user-facing project description. This file is the working guide for coding
agents; keep both in sync when the architecture changes.

## Project overview

`homocalc` is a Windows Calculator to HarmonyOS migration project.

- `HomoCalc/` — HarmonyOS application project (ArkTS/ArkUI, DevEco/Hvigor).
- `calculator/` — Windows Calculator reference implementation (XAML, C++ engine, view models,
  tests, resources). Treat as read-only.
- `docs/` — field-by-field migration specs (`unit-converter-spec.md`, `date-calculator-spec.md`).
- `Reference/` — local Windows UI screenshots, Git-ignored.
- `.dsh/skills/` — project agent skills (`harmonyos-sys-symbol-lookup`, `gitee-release`).
- Repository root — Git root and the recommended working directory.

The migration target is to reproduce the Windows Calculator UI and behavior in HarmonyOS.

| Mode | Sidebar entry | View component | Engine in `entry/src/main/ets/model/` |
|------|---------------|----------------|----------------------------------------|
| Standard | 标准 | `StandardView` | `CalculatorEngine` |
| Scientific | 科学 | `ScientificView` | `CalculatorEngine` (separate instance) |
| Graphing | 绘图 | `GraphingView` | `FunctionPlotterEngine` |
| Programmer | 程序员 | `ProgrammerView` | `ProgrammerEngine` |
| Date Calculator | 日期计算 | `DateCalcView` | `DateCalcEngine` |
| Unit Converter | 转换器 (12 categories) | `ConverterView` | `UnitConverterEngine` |
| Currency | 货币 | `CurrencyConverterView` | `CurrencyConverterEngine` + `CurrencyData` |
| Settings | 设置 | `SettingsView` | — |

Navigation is data-driven: `pages/shell/ModeCatalog.ets` holds the mode constants, `MODE_DESCRIPTORS`
(label / `sys.symbol` icon / `hasHistoryPane` / `hasMemoryPane`), the title lookup and the
restore-eligibility rule. Matching the original, the programmer mode has memory but **no history**
(`hasHistoryPane: false`), so `Index` sizes/shows the docked panel through `supportsSidePane()` while
`HistoryPanel`/`HistorySheetContent` hide the history tab via their `showHistoryTab` prop.
`Index.ets` keeps a single `currentMode` string plus one `currentMode === …` branch chain; the sidebar
(`pages/shell/AppSideBar.ets`) renders from the catalog and reports selections back, and the title bar
(`pages/shell/AppHeader.ets`) takes a precomputed title. Adding a mode means a catalog entry, a
`model/modes/*Controller`, a route branch and its view — no label `if` chains in `Index`. The old
per-mode booleans (`scientificMode`, `programmerMode`, …) are gone — do not reintroduce them.

## Current implementation status

Two-layer architecture:

- `entry/src/main/ets/pages/` — rendering and state bridging. `Index.ets` (~516 lines) owns the
  page `@State`, mode routing, docked history/memory pane, theme/language persistence and the keyboard
  shortcut dispatch. Chrome lives in `pages/shell/`: `ModeCatalog.ets` (mode data), `AppSideBar.ets`
  (navigation list), `AppHeader.ets` (brand/back/title/keep-on-top/graph-view/history buttons) and
  `UiStateStore.ets` (Preferences orchestration for theme / page restore / rate cache, including the
  "suppress persist while restoring" flag). Keyboard shortcuts are routed by
  `model/modes/ShortcutRouter.ets`: `Index` injects a `ShortcutTargets` closure table in
  `aboutToAppear`, the router decides per mode, and unhandled keys keep bubbling.
  Every mode surface lives in `pages/modes/`: `UnitPane.ets`, `DatePane.ets`, `CurrencyPane.ets`,
  `CalculatorPane.ets` (standard + scientific, picks its controller from a `mode` prop) and
  `ProgrammerPane.ets`. Each pane owns its render mirror as `@State`, takes the shared controller as
  a plain parameter, and re-reads `getSnapshot()` on `aboutToAppear` and when its `syncTick` prop
  changes. That is what preserves inputs across mode switches — never duplicate engine state in a
  pane, always re-sync from the controller. Panes that own history/memory report them up with
  `onSessionChanged(history, memoryStack, hasMemory)` so the docked `HistoryPanel` (still in `Index`)
  can render them. `isHistorySheetOpen`/`sidePaneTab` are `@Link`-forwarded from `Index` through the
  panes into the views.
  Caution when a pane switches between two controllers inside one struct: a plain (non-`@Prop`)
  member is not refreshed when ArkUI reuses the struct instance at the same position in a branch
  chain (standard ↔ scientific share the `else` branch), so `CalculatorPane` takes **both**
  `standardController` and `scientificController` and selects via a `mode` prop instead of taking a
  single `controller`.
- `entry/src/main/ets/model/` — pure TypeScript engines with no ArkUI imports, so they can run
  under Node. State is exposed through `getSnapshot()`-style result objects. Per-mode business logic
  lives in `model/modes/` controllers (`CalculatorModeController`, `ProgrammerModeController`,
  `UnitModeController`, `DateModeController`, `CurrencyModeController`): they own the engine and
  interpret key tokens / shortcut gates, while `Index` only projects snapshots into `@State`.
  History/memory calls go through `HistoryMemoryCapable` via `Index.activeHistoryTarget()`, so the
  pane code never branches on the current mode.
  Function analysis is dispatched by `model/cas/AnalysisPipeline.ets` — an ordered `AnalysisRule`
  table (trig → trig-power → exponential → exponential-trig → elementary → inverse →
  quadratic radical → higher radical → quadratic log-exp → high-degree log-exp → composite log-exp).
  Rational functions live in
  `model/cas/RationalAnalysis.ets` and run after the pipeline; numeric fallback enrichment lives in
  `model/cas/FallbackEnrichment.ets`. Adding a family means a new `*Analysis.ets` plus one registry
  line — do not add branches to `SymbolicAnalysisProvider.ets`; the numeric-fallback enrichment
  families (`TrigTransformAnalysis`, `AbsTrigAnalysis`, `TrigCombinationAnalysis`,
  `CompositeTrigFamilies`) are hooked from `FallbackEnrichment.ets` instead.
  Graphing rendering is side-effect free in `model/graph/`: `GraphRenderer.ets` draws from a
  `GraphRenderInput` (equations/`Viewport`/line width/fine-sampling/dark) and returns the trace
  caches; curve breaks (step jumps such as floor/ceil and asymptotes) come from
  `model/graph/CurveContinuity.ets`, inequality boundary selection from
  `model/graph/InequalityBoundary.ets` (`planInequalityBoundary` → y=f(x) curve, x=c vertical
  line, or implicit zero contour; shared with `ViewAutoFit.ets`); the implicit contour reuses the
  marching-squares helper that also draws implicit equalities and stitches cell segments into
  polylines so dashed boundaries keep their dash rhythm;
  `ViewportTransform.ets` owns world↔screen math and grid steps; `ViewAutoFit.ets` picks the
  reset/auto-fit window (default ±10, wide-domain framing, an extrema-core shrink when polynomial
  tails inflate the y span, e.g. `x⁴+x³−2x²−3x+2` → x ∈ [−2, 2] instead of ±10 with y up to 1e4,
  and implicit contours — `f(x,y)=0` equalities and implicit inequality boundaries — fitted from
  a sign-change grid bounding box with scale probing `[10, 100, 1000, 1, 0.1, 0.01]`, so both
  large and tiny circles get framed instead of staying at ±10);
  `TraceLocator.ets` finds
  the nearest curve point for the trace overlay; `GraphKeyboardModel.ets` holds the keyboard
  label/token tables (including the 2ⁿᵈ mappings). The page keeps only ArkUI state and hands
  `EquationItem` (pages/graph/EquationModel.ets) to the renderer through the `PlottableEquation`
  interface. Equation kinds are explicit constants (`EquationKind.Curve/VerticalLine/…`) — never
  infer curve type from NaN sentinels. They are class static members rather than a TS `enum`
  because the Node test harness runs in strip-only mode, which cannot compile enums.
  The graphing session (equations, active row, viewport, angle unit, line width, auto-fit, custom
  parameter states)
  lives in `pages/graph/GraphSession.ets`, owned by `Index`; `GraphingView` writes it back in
  `aboutToDisappear` and restores it in `aboutToAppear`, so leaving the mode and coming back keeps
  the entered functions. It is memory-only — do not persist it to Preferences.
  Custom parameters mirror the original variable sliders: `model/graph/Parameters.ets` owns the
  pure model (`ParameterState`, `collectParameterNames`, `syncParameterStates`,
  `clampParameterValue`, `parameterValueMap`; default value 1, range −5..5, step 0.1) and
  `pages/graph/ParameterPanel.ets` renders one row per parameter (value input, slider,
  min/step/max). `FunctionPlotterEngine` tokenizes unknown letters as `parameter` tokens
  (`ax` → a·x; `i` is rejected like the original), and `setParameterValues(Map)` feeds the graph,
  auto-fit and implicit contours. Parameters are collected in first-appearance order across all
  equations of all kinds, shared by name, and dropped when no equation references them.
  `ParameterRow` keeps its own `sliderValue`/`sliderMin`/`sliderMax`/`sliderStep` state because
  `ForEach` keyed by name does not refresh an existing row's `@Prop`s when the parent replaces the
  array — do not make the row a pure `@Prop` mirror again. Range fields (min/step/max) are collapsed
  behind a chevron centered below the slider; only one row may be open at a time. `ParameterPanel` owns
  `expandedName` and appends `:open` to that row's `ForEach` key, so the toggled row is recreated with
  the right `rangeExpanded` prop (per-row `@Prop` updates are unreliable for reused ForEach children);
  do not move that state into the row or drop the key marker. Value and range inputs use the
  original underlined-field style (labels inline, value italic), not boxed inputs. Slider output
  goes through `snapParameterValue(value, min, step)` before it reaches the row state, parent array
  and engine, and numbers display via `formatParameterNumber`; this keeps values on the step grid
  and strips binary tails (`5.400001` → `5.4`, `0.30000000000000004` → `0.3`). While dragging the
  slider a self-drawn value bubble follows the thumb (`sliderWidth`/`tipVisible`/`tipText` +
  `sliderTipLeft`; the system slider showTips style is not customizable) and lingers 600 ms after
  release. Position it from the measured **track** width plus the 15 vp block/border inset — using the
  Slider node bounds puts the bubble about 15 vp to the left of the thumb. Value input commits on
  submit/blur; typed values are kept as entered (not force-snapped); out-of-range typed values
  expand the corresponding bound, and crossing min/max auto-adjusts the other end by ±10 (original
  behavior). Parameter changes redraw only — they must not re-run auto-fit.
  Equations containing parameters skip symbolic analysis with
  `app.string.graph_analysis_parameter_unsupported`.
  The analysis panel, the trig/inequality/function flyouts and the drawing-options panel live in
  `pages/graph/` (`AnalysisPanel.ets`, `GraphCategoryMenu.ets`, `GraphSettingsPanel.ets`). The
  settings panel owns its four range inputs (they need `$$` two-way bindings in the same component),
  watches the `Viewport` prop and only reports a validated viewport back — the page no longer
  mirrors range strings. ArkUI custom components must be instantiated inside a `@Builder`, not
  directly inside a `bindPopup` arrow — that compiles to a plain call and crashes at runtime with
  "class constructor cannot called without 'new'".

Implemented:

- Standard keypad with memory row (MC/MR/M+/M−/MS/M▾), `%`, `CE`, `C`, `⌫`, `±`, `1/x`, `x²`, `√x`.
- Scientific keys incl. trig + hyperbolic via `2nd`/`⁻¹`/`hyp` flyouts, `ln`/`log`/`logᵧ`,
  `xʸ`/`x!`/`10ˣ`/`2ˣ`/`eˣ`/`exp`, `abs`/`floor`/`ceil`/`rand`, `mod`, parenthesis expression mode,
  `DEG`/`RAD`/`GRAD`, `DMS`, `F-E` scientific notation toggle.
- Programmer mode: HEX/DEC/OCT/BIN, QWORD/DWORD/WORD/BYTE, clickable bit-flip panel,
  And/Or/Xor/Not/Nand/Nor, Rol/Ror/Lsh/Rsh.
- Graphing: multiple equations with per-equation color/visibility/delete, inequalities and
  `y`-bearing equations, custom parameter sliders (`y=ax+b` → a/b rows, shared by name across
  equations, values/ranges editable, session-preserved), graph/expression view toggle, grid range
  and zoom controls; the analysis
  panel uses `SymbolicAnalysisProvider` (exact domain/zeros/parity/asymptotes, derivative-based
  extrema/inflections/monotonics, and exact range from monotone-branch limits for rational functions;
  exact radical/log/inverse-trig domain constraints; `Simplifier` folds exact constants, combines
  polynomial like terms and applies domain-preserving identities; `TrigAnalysis` gives periodic
  families for sin/cos/tan and sec/csc/cot, including kx+φ phase shifts with exact π-fraction
  families; for all six also rational slopes (0.5x, x/2), dual-unit phases combining
  π-fractions with plain radian constants (e.g. sin(x+1)), and π-absorbed slopes (sin(πx),
  period/zeros in plain-number space, e.g. zeros x = n₁);
  `ElementaryAnalysis` covers sqrt/ln/log/exp/abs for kx+c, `LogExpAnalysis` handles
  quadratic arguments of ln/log/exp, `HighDegreeLogExpAnalysis` handles degree 3–40 polynomial
  arguments, `CompositeLogExpAnalysis` covers ln/log/exp of abs(kx+c) and ln/log/exp of
  sin(kx)/cos(kx) with rational inner slopes, radian phases (e.g. ln(sin(2x + 1))), π-absorbed
  slopes (log(cos(πx) + 1) → families in plain-number space) and exact ±c shifts (ln/log:
  c ∈ {−1/2, 1/2, 1, 2}; exp: any rational c, e.g. ln(sin(x) + 1));
  `TrigPowerAnalysis` covers sin^n(x)/cos^n(x) (n = 2..12) over the same generalized linear
  arguments, with exact ranges, periodic extrema/monotone families and the n = 2 inflection
  family (π/4 + πn/2, 1/2);
  `InverseAnalysis` covers inverse trig, hyperbolic and
  inverse-hyperbolic functions with bare x or x+c, `RadicalAnalysis` covers sqrt(ax²+bx+c),
  `HigherRadicalAnalysis` covers sqrt of degree 3–40 polynomials, and `ParityAnalysis` derives
  structural parity for general composite expressions, with
  `NumericAnalysisProvider` as fallback for parameterized/remaining expressions. Panel text follows the original formatting (`x ≠ 0`,
  `y ∈ {1}`, `∅` intercepts, horizontal/oblique asymptotes). Quadratic zeros are printed in
  simplified quadratic-formula form by `model/cas/QuadraticRoots.ets` — `x²−2` → `x = −√2`,
  `x = √2`; `x²+x−1` → `x = (−1 − √5)/2`, `x = (−1 + √5)/2`; `2x²−2x−1` → `x = (1 − √3)/2`,
  `x = (1 + √3)/2`; a perfect-square discriminant gives reduced fractions (`x = 1/2`) and a repeated
  root is listed once. It is wired into the rational numerator, `sqrt(ax²+bx+c)` zeros,
  `ln/log(g)` zeros (`g = 1`) and the fallback `sqrt/abs/ln/log` paths whose inner polynomial is
  quadratic; `exactZeroTextsFor` skips exact text when a numeric root has no closed-form match.
  Cubic zeros (`model/cas/CubicRoots.ets`) are reduced to a rational root plus a quadratic factor when
  possible (`x³−3x+2` → `x = −2`, `x = 1`) and otherwise use the trigonometric solution for three
  real roots, keeping the radicals and `arccos` (`x³−2x²−3x+2` →
  `x = (2 + 2√13 cos(arccos(8√13/169)/3))/3` and the two companion forms); an irreducible cubic with a
  single real root still falls back to numeric zeros. `model/cas/ExactPointText.ets` also restores
  extrema/inflection coordinates as exact fractions or radicals (`x⁴+x³−2x²−3x+2` → maxima
  `(−3/4, 773/256)`, inflections `((−3 ± √57)/12, …)`; `x³−2x²−3x+2` → extrema
  `((2 ± √13)/3, (−16 ∓ 26√13)/27)`), and `RationalAnalysis` prints the y-intercept as a reduced
  fraction (`y = 1/2`) and monotone interval endpoints with the same exact boundary texts.
  `model/cas/ExactFormat.ets` owns the fraction/radical/term formatting shared by those modules.
- Unit converter: 12 categories (volume, length, weight, temperature, energy, area, speed,
  time, power, data, pressure, angle) with bidirectional pickers and supplementary results.
- Date calculator (difference and add/subtract) and currency converter (bundled rate snapshot
  plus online refresh with cache via `utils/CurrencyRateService.ets`).
- Shared converter plumbing — `pages/ConverterShared.ets` (ConverterKeypad component used by
  both unit and currency modes, `converterDisplayValue` localization) and `model/InputBuffer.ets`
  (shared digit/backspace/negate string editing; engines call convert()/convertBack() themselves
  so reverse write-back must not re-trigger forward conversion). Currency view takes the
  preformatted exchange-rate line from its pane (`CurrencyPane`) as an `@Prop` — the view holds no
  engine.
- History/memory panel — docked side pane on wide windows, half-modal sheet on narrow. Matching the
  original Windows Calculator, the programmer mode's panel has a memory tab only (`showHistoryTab`
  false), so `ProgrammerPane` reports memory and the header history button stays hidden there.
  Calculator histories render like the original two-line list (expression above, result below).
- Responsive layout from `getWindowWidthBreakpoint()`: `isDocked` at WIDTH_MD/LG/XL,
  `isUltraWide` at WIDTH_LG/XL (60% vs 68% keypad split).
- Theming (system/light/dark, `resources/dark` + Preferences `app_settings`/`app_theme`),
  language (`utils/LanguageManager.ets`, auto/zh/en), accessibility labels (`pages/A11yLabels.ets`).
- hypium unit tests in `entry/src/test/` — 52 suites, 594 `it()` cases wired by `List.test.ets`.

Known gaps: currency rate staleness labeling uses the bundled snapshot until first refresh,
full GraphControl parity (point tracing, parametric equations). Function analysis is symbolic
for rational functions, sqrt of degree ≤40, elementary sqrt/log/exp/abs with kx+c, quadratic
and degree 3–40 polynomial ln/log/exp, ln/log/exp of abs(kx+c), ln/log/exp of sin(kx)/cos(kx),
inverse trig/hyperbolic
functions with x+c, structural parity for general expressions,
and all six trig functions with rational k (0 < k ≤ 12), dual-unit phases (π-fraction and
radian constants), π-absorbed slopes (sin(πx) style) and distributive arguments (π(x+1),
2(x−1), (x+1)/2); ln/log/exp of sin/cos(kx+φ) ± c is exact for c ∈ {−1/2, 1/2, 1, 2}
(inflections for c = 2 only) and exp accepts any rational c, over rational, π-absorbed and
e/√n slopes alike; a π-absorbed slope combined with a radian phase (sin(πx + 1)) falls back
because its families would contain 1/π; irrational coefficients are exact too — √n/e slopes
(`sin(√2x)`, `sin(ex/2)`, `tan(ex)`), combined π·√n / π·e slopes (`sin(π√2x)`), and e/√n phase
constants (`sin(x+e)`, `sin(2x − √2)`) all produce reduced family texts (`π√2`, `π√2n₁/2`,
`πn₁ − e`), while a π-absorbed slope with a non-π phase still falls back; the exponential family
(`ExponentialAnalysis`) is exact for `e^x` / `2^x` / `3^(2x+1)` including constant factors and
negation (`2·e^x`, `−e^x`) — range `(0, ∞)` open, no zeros, horizontal asymptote `y = 0` — and
`e^u` is normalized to `exp(u)` before dispatch, so `e^(x²)` / `e^(−x²)` reuse the quadratic and
high-degree log-exp families; the exponential×trig product family (`ExponentialTrigAnalysis`) is
exact for `e^x·sin(x)` / `e^x·cos(x)` (integer slopes 1–12 with equal exponent slope, optional
constant factor, negation and `1/e^u`): zeros `x = πn₁`, maxima `(2πn₁ + 3π/4, √2e^(2πn₁ + 3π/4)/2)`,
minima `(2πn₁ + 7π/4, −√2e^(2πn₁ + 7π/4)/2)`, inflection and monotone families, horizontal
asymptote `y = 0`, and range `ℝ` (the original Windows panel leaves the range undecided) — unequal
slopes such as `e^x·sin(2x)` still fall back to sampling because their critical angle is an
arctan of a non-π fraction; ASCII `pi` is accepted alongside `π` in both the analyzer and
`FunctionPlotterEngine`; sin^n/cos^n (n = 2..12) are exact, while for n ≥ 3 no inflections
are listed (their inflections solve cos²θ = 1/n and are irrational);
other nested compositions (e.g. ln(sin(2x) + √2)) still fall back for extrema/monotone/zeros,
but `FallbackEnrichment` composes the provable parts: outer `ln`/`log` over any exact inner range
(`ln(sin(2x) + √2)` → `y ∈ [ln(√2−1), ln(√2+1)]`, `ln(x²+1)` → `[0, ∞)`, `ln(cos(x)+0.5)` →
`(-∞, ln(3/2)]`, with the `√2` node constant-folded so the shift is recognized), affine wrappers
around a composed outer (`-f`, `c·f`, `f+c`, so `2·ln(sin(x)+√2)+1` maps too), and `analyzeDomainDetailed` excludes
inner trig poles (`sin(tan(x))` → `x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ`, including e/√n slopes and raw radian
phases such as `sin(tan(√2x))`), `CompositeRangeAnalysis` composes the
outer sin/cos/tan/cot/abs/exp/ln/log range over the inner exact range (`sin(tan(x))` → `y ∈ [-1, 1]`,
`ln(sin(x)+√2)` → `[ln(√2−1), ln(√2+1)]`),
`PeriodicityAnalysis` inherits the inner period through period-preserving outers (`sin(tan(x))` → π),
and `CompositeTrigFamilies` gives arctan-family monotone/zero/extremum rows for `sin/cos/tan/cot`
over `tan(x)` (e.g. monotone `(arctan(π(4m₁ − 1)/2) + πn₁, arctan(π(4m₁ + 1)/2) + πn₁), m₁, n₁ ∈ ℤ`,
zeros `x = arctan(πm₁) + πn₁, m₁, n₁ ∈ ℤ`, extrema with y = ±1) and inherits the monotone rows for
bounded inners (`sin(sin(x))`); inflections of such composites have no closed form (e.g. `sin(tan(x))`
solves `tan u = 2u`), so `CompositeAnalysis` recomputes them from the symbolic second derivative with
grid sign-change isolation and bisection — `sin(sin(x))` now lists the exact lattice `x = kπ` (y = 0)
instead of `±100`-window difference noise. `CompositeRangeAnalysis` also composes the inverse-trig
outers (`atan(x²)` → `y ∈ [0, π/2)`, `atan(x²+1)` → `y ∈ [π/4, π/2)`, `asin(x²)`/`acos(x²)` →
`[0, π/2]`), restricting the inner range to `[-1, 1]` for `asin/acos` so `asin(x²+2)` reports the
empty domain/range. In radians
`FallbackEnrichment` also covers outer linear transforms of an analyzable trig node
(`2·sin(x)`, `−sin(x)`, `sin(x)/2`, `sin(x) + 1`, `2·sin(x) + 3`): period/zero families are
inherited, y values are mapped by `sign·|A|·y + c`, and a tangent zero (`|c| = |A|`) becomes a
periodic family at the extremum positions — when `0 < |c| < |A|` the zeros stay sampled because
they are no longer π-fractions; and absolute values `|sin x| / |cos x| / |tan x| / |cot x| /
|sec x| / |csc x|` (bare `x` only) get exact period-π families with the halved period.
Same-frequency sine/cosine combinations and the product identity are handled by
`TrigCombinationAnalysis`: `A·sin(kx)+B·cos(kx)` gives exact families with the amplitude written as
an exact rational square root (`3sin(x)+4cos(x)` → 5, `sin(x)+cos(x)` → √2, `sin(x)+2cos(x)` → √5,
`√3·sin(x)+cos(x)` → 2) and the phase either as an exact π fraction (`sin(x)+cos(x)` →
`x = π(4n₁ − 1)/4`) or as an arctan family (`2sin(x)+3cos(x)` → `x = πn₁ − arctan(3/2)`, maxima
`(π(4n₁ + 1)/2 − arctan(3/2), √13)`); frequency scaling (`sin(2x)+cos(2x)` → period π, zeros
`π(4n₁ − 1)/8`, `sin(2x)+2cos(2x)` → `πn₁/2 − arctan(2)/2`) and the product identity
`sin(kx)·cos(kx) = sin(2kx)/2` (`sin(x)·cos(x)` → `y ∈ [-0.5, 0.5]`, period π, including radical
coefficients such as `√2·sin(x)·cos(x)` → `y ∈ [-√2/2, √2/2]`) are exact too. Equal-phase sums carry
the phase through (`sin(x+π/4)+cos(x+π/4)` → √2·cos x with zeros `π(2n₁ − 1)/2` and even parity;
`sin(x+1)+cos(x+1)` keeps the radian phase as `… − 1`), a vertical constant is read as exact
`c ± R` (`sin(x)+cos(x)+1` → `y ∈ [1 - √2, 1 + √2]`, `sin(x)+cos(x)+2` → no zeros; zeros stay
sampled when `|c| < R`, coincide with extrema when `|c| = R`; `sin(x)·cos(x)+1` → `[0.5, 1.5]`),
rational slopes scale exactly (`sin(x/2)+cos(x/2)` → period 4π, zeros `π(4n₁ − 1)/2`;
`sin(x/2)+2cos(x/2)` → `2πn₁ − 2arctan(2)`), and a differing-phase pair is accepted when the combined
vector `P·sin(kx)+Q·cos(kx)` has P/Q recognizable as a rational or single radical
(`sin(x+π/2)+cos(x)` → 2·cos x). Equal-slope products are normalized by sum-to-product identities:
`sin(x)·sin(x)` → `y ∈ [0, 1]` with period π, exact tangent zeros at `πn₁`, maxima
`(π(2n₁ − 1)/2, 1)` and even parity (`cos(x)·cos(x)` likewise, `2sin²(x)+1` → `[1, 3]`,
`-sin²(x)` → `[-1, 0]`); phase-shifted pairs with a rational constant term are exact too
(`sin(x)·sin(x+π/3)` → `[-1/4, 3/4]` with extrema at `π(3n₁−2)/3` / `π(6n₁−1)/6`,
`sin(x)·cos(x+π/2)` → `[-1, 0]`). Nested radicals such as `sin(x+π/4)+cos(x)`, π-absorbed slopes with
phases, products with an irrational phase constant (`sin(x)·sin(x+1)`) and unequal frequencies
(`sin(x)·sin(2x)`) still fall back to sampling. The shared
`model/cas/Limit.ets` engine proves limits for rational functions, elementary functions and common
composites (exp/ln/sqrt, exponential decay × polynomial, log/polynomial, exp/polynomial), returns
`unknown` for uncovered forms instead of sampling, and backs horizontal asymptotes plus the rational
range endpoints; for a degree-2 numerator over a linear denominator `DerivativeAnalysis.ets` keeps
the critical values as closed-form radicals (`QuadraticValue` = α + β√D, `buildExactRangeText`), so
`(x²+1)/(x−1)` reports `y ∈ (−∞, 2 - 2√2] ∪ [2 + 2√2, ∞)` instead of decimals (`(x²−1)/(x−2)` →
`(−∞, 4 - 2√3] ∪ [4 + 2√3, ∞)`), and `RationalAnalysis` only keeps the text when the derivative
analysis produced one. Remaining composite limits/ranges still fall back to sampling.
`NumericAnalysisProvider` samples the main ±100 window (2000 points) for features and then probes the
outer segments `[−10000,−100]` / `[100,10000]` (200 points each) purely to extend the range
endpoints — the zero/extremum/monotone thresholds stay on the main window. `CasCoverageGolden.test.ets`
pins one row per canonical expression recording every panel field as exact text / numeric / absent,
so a field regressing from exact to sampling fails immediately. Provider entry also enforces
the `AnalysisOptions` AST-node and wall-clock budgets (`too_complex`).
Page restore across restart
is done (`Index.ets` restoreLastPage/persistUiState: last mode + converter category + currency
pair in Preferences `app_settings`); per-mode engine session state (inputs/history/memory)
is not yet persisted.

User-visible UI strings live in `resources/base/element/string.json` (Chinese
default) and `resources/en_US/element/string.json`; views reference them via
`$r('app.string.*')`, internal state uses stable keys (theme
`system/light/dark`, history/memory tabs, category ids). Engines in `model/`
stay pure TypeScript: they emit stable error tokens (`ERR_DIV_BY_ZERO`,
`ERR_INVALID_INPUT`, `ERR_SYNTAX`) resolved by `pages/EngineText.ets`, and
bilingual data tables (units, currencies, key a11y labels) that views pick by
`LanguageManager.getCurrentLanguage()`.

## Build and validation

Run commands from `HomoCalc/`:

```bash
devecocli build                                                 # default product: HAP only (assembleHap)
node tools/build-release.mjs                                    # release product: HAP + APP + check
devecocli build --product release --build-mode release          # same, without the artifact check
devecocli check lint entry/src/main/ets                         # ArkTS lint (whole ets tree)
devecocli device list
devecocli run --device <device-serial-or-name>                  # build + install + launch
devecocli ui screenshot --device <serial> --path ./preview.png  # destination must not exist
devecocli ui layout --device <serial>                           # node bounds in device space
```

There are two products in `build-profile.json5`, sharing one codebase and differing only in signing:
`default` (local debug certificate — `devecocli build` / `run` / emulator installs) and `release`
(publish certificate — release builds only). **Never point `default` at the publish certificate**:
the release profile is not provisioned for local devices, so `hdc install` of such a HAP fails with
`install sign info inconsistent`.

`devecocli build` without `--product` takes the module path (`assembleHap` per module) and emits
only the HAP. Passing `--product <name>` switches to the product path (`assembleApp`), which emits
both the signed HAP and the signed App Pack. `node tools/build-release.mjs` wraps the `release`
product build and fails loudly if either artifact is missing. Artifacts (product name is part of the
output path):

| Product | Artifact | Path |
|---|---|---|
| `default` | HAP | `HomoCalc/entry/build/default/outputs/default/entry-default-signed.hap` |
| `release` | HAP | `HomoCalc/entry/build/release/outputs/default/entry-default-signed.hap` |
| `release` | APP | `HomoCalc/build/outputs/release/HomoCalc-release-signed.app` |

The `.app` is a zip containing the signed HAP plus `pack.info` / `pac.json`; `HomoCalc/build/` is
Git-ignored by `**/build`, so never commit it — it is a Release attachment only.

Always rerun lint and build after modifying ArkTS or project configuration. `SDK/`,
`command_line_tools/`, `oh_modules/`, `local.properties` and build outputs are Git-ignored
and must exist locally. `HomoCalc/build-profile.json5` is Git-ignored too: on a fresh clone, copy
`build-profile.example.json5` to it and run `devecocli signature generate` before building.

### Verifying behavior

Two complementary loops — prefer the cheap one first, then confirm on device:

1. **Node harness for engines.** `model/*.ets` files have no ArkUI imports, so copy the file to a
   temp dir as `.ts`, import it from a `.mts` script, and run it under Node 24+ (type stripping is
   on by default). Drive the public API (`press`, `pressScientific`, `pressParenthesis`,
   `getSnapshot()`) and assert on snapshot fields. Keep the copy outside the repo and delete it
   afterwards. This is far faster than device clicking and catches real engine bugs.
2. **Device/emulator for UI.** Take tap coordinates from `devecocli ui layout` bounds (device space),
   never from a screenshot — screenshots are downscaled non-uniformly. Flyouts only appear under
   `--all-windows`, so dump layout after opening a popup before clicking its items, and re-check
   layout after critical clicks (`C`, `=`, mode switch) because emulator clicks can be dropped.
3. **`devecocli ui text` spacing.** The global install at
   `C:/Users/super/AppData/Roaming/npm/node_modules/@deveco/deveco-cli/dist/cli.js` carries a local
   patch: `it()` passes each argument as its own argv element and `iR()` is identity (no shell
   escaping) — hdc itself wraps a space-containing argv element in double quotes and the remote
   shell strips exactly that outer layer, so `"AB CD 123"` delivers cleanly. Any quoting added by
   the caller lands literally in the text; avoid `"`, `` ` `` and `$` in injected text (the remote
   shell expands them inside hdc's double quotes). Re-apply after a devecocli upgrade with
   `node Reference/fix-devecocli-it.cjs`. `uitest uiInput inputText` appends at the focused field —
   click the row's clear (X) first when replacing content. A text with **no space** but shell
   metacharacters (`(sin(x))^2`) is *not* quoted by hdc and breaks the remote shell — append a
   space (`(sin(x)) ^2`) to force quoting; the expression parsers ignore spaces.
   Both the analyzer parser and `FunctionPlotterEngine` accept `sin^2(x)` / `sin²(x)` / `x²`
   as power forms (superscript digits are normalized to `^n`), so the expression analyses and
   plots with the same spelling.

`devecocli` has no `test` subcommand. Run the hypium engine tests in `entry/src/test/` with
`node HomoCalc/tools/run-tests.mjs` (Node 25, no DevEco needed; it copies `.ets` → `.ts` into a
temp dir and injects a minimal hypium stub). The same suites still run in DevEco Studio when UI
interaction is involved.

One-shot gate before committing: `node HomoCalc/tools/verify.mjs` runs model tests → ArkTS lint →
build in order and stops at the first failure. Narrow it with `--tests` (model tests only),
`--skip-lint`, or `--skip-build` while iterating on engines.

`CasDispatchOrder.test.ets` locks the function-analysis dispatch contract: each canonical
expression must be matched by exactly one analyzer family (trig → trig-power → exponential →
exponential-trig → elementary → inverse → quadratic radical → higher radical → quadratic log-exp →
high-degree log-exp → composite log-exp → rational fallback), and representative panel texts are pinned. When adding or broadening an analyzer family,
update that table first — it fails loudly on overlapping rules or a dropped registration.

## Versioning

App version is date-based and lives in `HomoCalc/AppScope/app.json5`:

- `versionName` — `YY.MM.DD.NNN`, e.g. `26.11.17.001`
  - `YY` — last two digits of the year (`26` = 2026)
  - `MM` — zero-padded month (`01`–`12`)
  - `DD` — zero-padded day of month (`01`–`31`)
  - `NNN` — build sequence for that calendar day, starting at `001` (`002`, `003`, …)
- `versionCode` — the same digits as one integer without separators: `26|11|17|001` → `261117001`.
  Must stay within `1..2147483647`; this encoding is safe until year 2100+.
- `buildVersion` — build sequence as a plain integer **without leading zeros** (`"1"`, `"2"`, …).
  The schema (`^(?=.{1,18}$)(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){0,2}$`) rejects `"001"`.

Compute today's version (bash, run from the repo root):

```bash
D=$(date +%y.%m.%d); echo "versionName=$D.001  versionCode=$(date +%y%m%d)001"
# 26.11.17 -> versionName=26.11.17.001  versionCode=261117001
```

When bumping on the same day, increment `NNN` and the trailing three digits of `versionCode` together
(`26.11.17.002` / `261117002`), never reuse a published pair.

### Publishing a release

Releases are published to Gitee through the `.dsh/skills/gitee-release.md` skill (OpenAPI, no
browser). The tag is `v<versionName>` (e.g. `v26.11.17.001`) and **both** signed artifacts are
attached to the release — they come from the `release` product, not `default`:

| Asset | Path |
|---|---|
| HAP | `HomoCalc/entry/build/release/outputs/default/entry-default-signed.hap` |
| APP | `HomoCalc/build/outputs/release/HomoCalc-release-signed.app` |

Only a product build produces the `.app`, so the release build must pass `--product`:

```bash
cd HomoCalc
node tools/build-release.mjs   # == devecocli build --product release --build-mode release
```

Flow: bump `app.json5` → lint + `node tools/build-release.mjs` → commit and push `main` →
`git tag -a v<version>` and push the tag → `POST /repos/{owner}/{repo}/releases` →
`POST .../releases/{id}/attach_files` once per asset.
`GITEE_TOKEN` must be present in the environment (Windows user-level variable).

Release certificates are **not** in the repository. `HomoCalc/build-profile.json5` is Git-ignored and
holds machine-local `signingConfigs`; publish with your own release certificate/profile bound to the
`release` product. Debug-signed artifacts install only on the signing machine — they are not
publishable, and a publish-signed HAP cannot be installed on a local emulator (its profile does not
cover that device).

## UI migration guidance

Use the Windows implementation as the visual and behavioral reference:

- `calculator/src/Calculator/Views/MainPage.xaml` — navigation, docked panel, width breakpoints
- `calculator/src/Calculator/Views/Calculator.xaml`, `NumberPad.xaml`, `CalculatorStandardOperators.xaml`
- `calculator/src/Calculator/Views/CalculatorScientificOperators.xaml`, `CalculatorScientificAngleButtons.xaml`
- `calculator/src/Calculator/Views/CalculatorProgrammer*.xaml`
- `calculator/src/Calculator/Views/HistoryList.xaml`, `Memory.xaml`, `SupplementaryResults.xaml`
- `calculator/src/Calculator/Views/UnitConverter.xaml` + `Calculator.ViewModels/UnitConverterViewModel.cs`
- `calculator/src/Calculator/Views/DateCalculator.xaml` + `Calculator.ViewModels/Common/DateCalculator.cs`
- `calculator/src/Calculator/Views/GraphingCalculator/` + `calculator/src/GraphControl`
- `calculator/src/CalcManager/` — evaluation semantics (`CEngine/scicomm.cpp` `NPrecedenceOfOp`,
  `CalculatorManager.cpp` history commits)
- `calculator/src/Calculator/Resources/{en-US,zh-CN}/Resources.resw` — label text

Preserve these design characteristics unless there is a platform-specific reason not to:

- Light neutral page background; dark palette under `resources/dark`.
- Strong right alignment for expression/result text.
- Four-column keypad with separate function/operator and number key treatments.
- Blue equals key (`app.color.accent_color`).
- Compact memory controls above the keypad.
- Responsive layout for phone, tablet, and 2-in-1 devices.

When adding ArkUI builders or helper methods, avoid naming methods `key`, because `CustomComponent` already exposes a `key` property. Use names such as `calculatorKey`.

## Engineering rules

1. Keep HarmonyOS source changes under `HomoCalc/` and preserve the Windows source under `calculator/`
   as the reference.
2. Do not commit DevEco SDK/toolchain directories, build outputs, caches, signing materials, or
   generated previews. Root `.gitignore` already excludes these. `HomoCalc/build-profile.json5` is
   Git-ignored because it holds machine-local certificate paths and encrypted passwords — recreate it
   from `HomoCalc/build-profile.example.json5` and run `devecocli signature generate` on each machine.
   Never commit real private keys, `.env`, or token files.
3. Prefer small commits grouped by feature: `feat: …`, `fix: …`, `refactor: …`, `test: …`.
   Commit messages in this repo are currently Chinese; match that style.
4. After UI changes, verify on a real device or emulator (layout bounds + display text), not only
   the compiler output.
5. For ArkUI `ForEach`, always provide a key generator to avoid performance lint warnings.
6. Keep user-visible labels and behavior consistent with the Windows reference unless the HarmonyOS
   interaction model or an agreed product decision requires an explicit adaptation — then state the
   divergence in the commit message and in README 已知差异.
7. Extensibility is data-table driven. A new mode is a `pages/shell/ModeCatalog.ets` entry, a
   `model/modes/` controller and one `currentMode === …` route branch plus its view; a new
   unit/operator/category is a table entry in the relevant `model/` file. Do not add special-case
   branches for labels or Chinese-text matching when a table field can carry the data.
8. ArkTS constraints to respect: `@State` must live inside `@Component` structs (engines stay
   stateless and pass data through parameters/results); object literals are not valid return types —
   define explicit result classes; do not name builder/helper methods `key` because
   `CustomComponent` already exposes `key`; ArkUI does not track state reads inside a callback prop,
   so read the `@Prop` directly (or `void this.someProp;`) when a child must re-render on parent change.
9. Localization gotchas (probed on emulator): `getStringSync($r('app.string.x'))` — the
   Resource-object path always resolves the **base** resource regardless of the app preferred
   language; use `resStr(mgr, $r(...), args)` from `utils/ResourceText.ets` (numeric-id path) when a
   plain localized string is needed. `$r` format args are consumed by the ArkUI rendering pipeline
   (`Text($r(...))`) but not by `getStringSync`. `I18n.System.setAppPreferredLanguage('default')`
   only takes effect on cold start — for "follow system" in-app switching set
   `I18n.System.getSystemLanguage()` explicitly.
10. To isolate a page while debugging, temporarily point the `Index` body at the target view
    (e.g. `ConverterView({ isDocked: this.isDocked })`) instead of the `SideBarContainer`, and revert
    before committing. There is no `tempShowGraphing` flag any more.
11. When a `sys.symbol.*` name fails with error `10903329 Unknown resource name`, use the
    `.dsh/skills/harmonyos-sys-symbol-lookup.md` skill instead of guessing names.

## History semantics (Windows parity)

Standard and scientific calculators reproduce the Windows Calculator history mechanism
(`calculator/src/CalcManager/CEngine/History.cpp`, `calculator/src/Calculator.Tests/HistoryTests.cs`).
A `HistoryCollector` (`model/HistoryCollector.ets`) mirrors `CHistoryCollector`: operands are added
to the running expression only at settlement boundaries, so the expression row shows the committed
part (`2 +`) and the operand stays in the main display until an operator/unary/equals arrives.

- Entries store expression and result separately (`HistoryEntry`, `model/HistoryEntry.ets`),
  rendered as two right-aligned lines in `HistoryPanel` (expression above, result below), newest
  first, capped at 20. Result text is grouped for display only; restore uses the raw result.
- Standard mode evaluates immediately and settles an intermediate equation on every chained binary
  operator: `1 + 2 +` records `1 + 2=` with result `2`, then the running line restarts from the
  result (`1 + 2 + 3 =` yields `1 + 2=` and `2 + 3=`). `CalculatorModeController(standard)` passes
  the flag; scientific mode (`new CalculatorEngine(false)`) keeps one running expression and only
  settles it on `=`.
- Pressing `=` always records an entry, including the bare `0=` / `5=` cases; the committed
  expression (with `=`) stays in the expression row until the next input. Consecutive `=`
  repeats the last binary operation on the current display (`2 + 3 = =` → `5 + 3=`).
- Unary operations join the running line immediately in function notation (`sin(30)`,
  `x²(sin(30))`, `√(9)`, `1/(4)`); a unary-only line settles **without** `=` when a new number
  starts or `CE` is pressed, while `C` discards it. Invalid results are never recorded.
- Parenthesis/expression mode uses the same collector, so unary text inside groups is preserved
  (`(2 + √(3)) =`), groups are evaluated and collapsed when closed, and implicit multiplication
  (`(8)2 =`) is inserted like the original.
- Clicking a history item restores its result and expression; an operator continues the calculation
  (`5 + 1 =`), a digit starts a new one.

Retained divergences (also in README 已知差异): history text uses the app's compact function
notation instead of Windows' localized engine strings (`sin₀`, `sqr`); scientific mode keeps the
app's sequential evaluation outside parenthesis mode; `%` is not implemented inside expression
mode; `=` after restoring a history item records `result=` instead of duplicating the restored
expression. Regression cases live in `entry/src/test/CalculatorEngine.test.ets`.

## Git and remote

The Git root is the repository root, not `HomoCalc/`.

- Default branch: `main`.
- Remote: `origin` → `https://gitee.com/system_administrator/homocalc.git`.
- Released tags: `v26.11.14.001` … `v26.12.03.002`.

Typical workflow:

```bash
cd D:/DEV/homo/homocalc
git status
git add <changed-files>
git commit -m "<message>"
git push
```

The original Windows Calculator directory previously contained its own nested `.git`. It was renamed to `calculator/.git.nested-backup` so that the outer repository tracks the actual source files instead of a gitlink. Keep that backup ignored and do not restore it as an embedded repository.

## Recommended next work

1. Shell split (phase 3 completed): `Index.ets` is ~516 lines with 20 `@State`; all mode surfaces
   are panes in `pages/modes/` and the docked `HistoryPanel` receives history/memory from the active
   pane through `onSessionChanged`. Remaining polish: the docked panel still needs a wide window to
   appear (narrow windows use the half-modal sheet), and on 2in1 the settings page currently has
   neither the sidebar toggle nor the back chevron, so there is no in-app way back — decide whether
   to show a back affordance there. Graphing is fully split
   (`GraphingView.ets` ~1410 lines; renderer, viewport math, trace locator, keyboard model, equation
   row, analysis panel, flyouts and settings panel are separate).
2. History polish: implement `%` inside expression (parenthesis) mode and decide whether to replicate
   Windows' duplicate-entry quirk when `=` follows a restored history item. Unary text inside
   parenthesis groups is already preserved by the shared `HistoryCollector`.
3. Currency rates polish: auto-refresh on entry, background refresh scheduling, richer staleness
   handling on top of the existing `utils/CurrencyRateService.ets` fetch/cache flow.
4. A11y coverage: standard/scientific/programmer/graphing keyboards (including the trig/func
   flyouts, the graphing 2ⁿᵈ variants and inverse-function names), memory keys, graphing category
   flyouts and graph settings are covered by `pages/A11yLabels.ets` (`keyAccessibilityLabel`,
   `graphKeyAccessibilityLabel`, `programmerKeyAccessibilityLabel`). Remaining gap: TalkBack
   walk-through on a device (the emulator only proves the tree builds) and the graphing canvas/trace
   overlay. Keep new user-visible strings in `resources/base` + `resources/en_US`, never hard-code
   display text.
5. Session persistence must follow the original, not be added everywhere: Windows Calculator only
   restores the converter category and the currency pair; calculator/graphing history and memory are
   intentionally reset after a restart. Page restore is already done in
   `Index.ets` restoreLastPage/persistUiState — do **not** persist calculator or graphing session
   state without an explicit product decision. Mode switching is different from restart: the
   calculator controllers and `GraphSession` are owned by `Index` for the lifetime of the page, so
   switching modes keeps inputs; they are never written to Preferences.
6. CI: lint + build + hypium test job; validation is currently manual per agent session.
7. Graphing parity extras: point tracing, inequality shading polish, shared line styles.

## Handoff checklist

Before handing work to another agent:

```bash
cd D:/DEV/homo/homocalc
git status --short
git log -3 --oneline
cd HomoCalc
devecocli check lint entry/src/main/ets
devecocli build
```

Record in the handoff message:

- What was changed and why.
- Exact files changed.
- Lint/build results, which device or emulator was used, and the engine-level checks run.
- Remaining known issues.
- The next recommended task.
