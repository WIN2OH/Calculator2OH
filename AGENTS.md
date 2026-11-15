# Agent Handoff Guide

## Project overview

`homocalc` is a Windows Calculator to HarmonyOS migration project.

- `HomoCalc/` — HarmonyOS application project (ArkTS/ArkUI, DevEco/Hvigor).
- `calculator/` — Windows Calculator reference implementation, including XAML, C++ engine, view models, tests, and resources.
- Repository root — Git root and the recommended working directory.

The current migration target is to reproduce the Windows Calculator UI and behavior in HarmonyOS. The following modes are implemented:

| Mode | Sidebar entry | Entry component |
|------|---------------|-----------------|
| Standard | 标准 | `StandardView` |
| Scientific | 科学 | `ScientificView` |
| Programmer | 程序员 | `ProgrammerView` |
| Graphing | 函数绘图 | `GraphingView` |
| Unit Converter | 转换器 (12 sub-categories) | `ConverterView` |
| Date Calculator | 日期计算 | `DateCalcView` |
| Currency | 货币 | `CurrencyConverterView` |
| Settings | 设置 | `SettingsView` |

`Index.ets` owns sidebar navigation (`SideBarContainer` + Overlay), mode state flags
(`scientificMode`, `programmerMode`, `converterMode`, `dateMode`, `currencyMode`,
`graphingMode`, `settingsMode`), and routes to the matching entry component.

## Current implementation status

The HarmonyOS app currently contains a working Standard calculator page in:

`HomoCalc/entry/src/main/ets/pages/Index.ets`

Implemented UI/features:

- Windows-inspired Standard mode layout.
- Header with menu/mode title and history affordance.
- Right-aligned expression/result display.
- Memory row: MC, MR, M+, M−, M▾.
- Four-column keypad.
- Number input, decimal point, sign toggle, backspace, CE, C.
- Addition, subtraction, multiplication, division, equals.
- Percentage, reciprocal, square, square root.
- Basic in-memory history and memory operations.

The page has been built, installed, and visually checked on a connected Huawei Mate 60 Pro. The current implementation is intentionally a first migration slice; do not claim full Windows Calculator feature parity yet.

## Build and validation

Run commands from `HomoCalc/`:

```bash
# Build the HarmonyOS project
devecocli build

# Run ArkTS lint
devecocli check lint entry/src/main/ets/pages/Index.ets

# List devices
devecocli device list

# Build, install, and launch on a device
devecocli run --device <device-serial-or-name>

# Capture a device screenshot; destination must not already exist
devecocli ui screenshot --device <device-serial-or-name> --path ./preview.png
```

The project has previously passed `devecocli build` and ArkTS lint with no errors. Always rerun both after modifying ArkTS or project configuration.

## Versioning

App version is date-based and lives in `HomoCalc/AppScope/app.json5`:

- `versionName` — `YY.MM.DD.NNN`, e.g. `26.11.14.001`
  - `YY` — last two digits of the year (`26` = 2026)
  - `MM` — zero-padded month (`01`–`12`)
  - `DD` — zero-padded day of month (`01`–`31`)
  - `NNN` — build sequence for that calendar day, starting at `001` (`002`, `003`, …)
- `versionCode` — the same digits as one integer without separators: `26|11|14|001` → `261114001`.
  Must stay within `1..2147483647`; this encoding is safe until year 2100+.
- `buildVersion` — build sequence as a plain integer **without leading zeros** (`"1"`, `"2"`, …).
  The schema (`^(?=.{1,18}$)(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){0,2}$`) rejects `"001"`.

Compute today's version (bash, run from the repo root):

```bash
D=$(date +%y.%m.%d); echo "versionName=$D.001  versionCode=$(date +%y%m%d)001"
# 26.11.14 -> versionName=26.11.14.001  versionCode=261114001
```

When bumping on the same day, increment `NNN` and the trailing three digits of `versionCode` together
(`26.11.14.002` / `261114002`), never reuse a published pair.

### Publishing a release

Releases are published to Gitee through the `gitee-release` skill (OpenAPI, no browser). The tag is
`v<versionName>` (e.g. `v26.11.14.001`) and the attached asset is the signed HAP:

`HomoCalc/entry/build/default/outputs/default/entry-default-signed.hap`

Flow: bump `app.json5` → lint + `devecocli build` → commit and push `main` → `git tag -a v<version>`
and push the tag → `POST /repos/{owner}/{repo}/releases` → `POST .../releases/{id}/attach_files`.
`GITEE_TOKEN` must be present in the environment (Windows user-level variable).

## UI migration guidance

Use the Windows implementation as the visual and behavioral reference:

- `calculator/src/Calculator/Views/MainPage.xaml`
- `calculator/src/Calculator/Views/Calculator.xaml`
- `calculator/src/Calculator/Views/NumberPad.xaml`
- `calculator/src/Calculator/Views/CalculatorStandardOperators.xaml`
- `calculator/src/Calculator/Views/HistoryList.xaml`
- `calculator/src/Calculator/Views/Memory.xaml`

Preserve these design characteristics unless there is a platform-specific reason not to:

- Light neutral page background.
- Strong right alignment for expression/result text.
- Four-column keypad with separate function/operator and number key treatments.
- Blue equals key.
- Compact memory controls above the keypad.
- Responsive layout for phone, tablet, and 2-in-1 devices.

When adding ArkUI builders or helper methods, avoid naming methods `key`, because `CustomComponent` already exposes a `key` property. Use names such as `calculatorKey`.

## Engineering rules

1. Keep HarmonyOS source changes under `HomoCalc/` and preserve the Windows source under `calculator/` as the reference.
2. Do not commit DevEco SDK/toolchain directories, build outputs, caches, signing materials, or generated previews. Root `.gitignore` already excludes these.
3. Do not commit real signing credentials or machine-specific signing files.
4. Prefer small commits grouped by feature, for example:
   - `feat: add scientific calculator layout`
   - `fix: correct keypad layout on phone`
   - `test: validate standard calculator operations`
5. After UI changes, verify on a real device or emulator and inspect a screenshot, not only the compiler output.
6. For ArkUI `ForEach`, provide a key generator where practical to avoid performance lint warnings.
7. Keep user-visible labels and UI behavior consistent with the Windows reference unless the HarmonyOS interaction model requires an explicit adaptation.
8. To debug a specific page in isolation, temporarily set `@State tempShowGraphing: boolean = true` in `Index.ets` and route to the target view component instead of the standard `SideBarContainer`. Change `GraphingView()` to whichever view needs debugging (e.g. `ConverterView({ isDocked: this.isDocked })`). Revert to `false` before committing.

## Git and remote

The Git root is the repository root, not `HomoCalc/`.

- Default branch: `main`.
- Remote: `origin` → `https://gitee.com/system_administrator/homocalc.git`.
- Push completed successfully for the current baseline.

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

1. Add a real history panel instead of displaying the latest history item in the expression area.
2. Add responsive phone/tablet layouts matching the adaptive XAML states.
3. Separate calculator state/evaluation logic from `Index.ets` into a reusable ArkTS model/service.
4. Add unit tests for operator precedence, chained operations, divide-by-zero, decimal input, memory, and history.
5. Migrate Scientific mode using `CalculatorScientificOperators.xaml` and `CalculatorScientificAngleButtons.xaml`.
6. Migrate Programmer mode, unit/date conversion, settings, accessibility labels, and localization.
7. Add a project README documenting DevEco prerequisites, SDK setup, signing, build, deployment, and the Windows-to-HarmonyOS mapping.

## Handoff checklist

Before handing work to another agent:

```bash
cd D:/DEV/homo/homocalc
git status --short
git log -3 --oneline
cd HomoCalc
devecocli check lint entry/src/main/ets/pages/Index.ets
devecocli build
```

Record in the handoff message:

- What was changed and why.
- Exact files changed.
- Build/lint/device verification results.
- Remaining known issues.
- The next recommended task.
