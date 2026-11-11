# Agent Handoff Guide

## Project overview

`homocalc` is a Windows Calculator to HarmonyOS migration project.

- `HomoCalc/` — HarmonyOS application project (ArkTS/ArkUI, DevEco/Hvigor).
- `calculator/` — Windows Calculator reference implementation, including XAML, C++ engine, view models, tests, and resources.
- Repository root — Git root and the recommended working directory.

The current migration target is to reproduce the Windows Calculator UI and behavior in HarmonyOS, starting with Standard mode and expanding to Scientific, Programmer, Converter, History, and other modes later.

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
