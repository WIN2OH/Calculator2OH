---
name: harmonyos-sys-symbol-lookup
category: harmonyos
description: Fast lookup for HarmonyOS SDK sys.symbol.* icon names to avoid build-time trial-and-error
tags: [harmonyos, arkts, symbols, icons, sdk]
version: 1.0.0
added: 2026-11-13
---

# HarmonyOS `sys.symbol.*` Lookup

## Why this exists

The ArkTS compiler validates symbol names at build time but reports only the **first** miss per build, so discovering names by trial-and-error can take one rebuild per bad guess. The SDK ships the full table as a giant object literal in `sysResource.js`; extract it once with Node and grep it locally.

## Locate `sysResource.js`

Search these paths (CLT preferred, DevEco Studio fallback):

- `<CLT>/sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js`
- `<DEVECO>/sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js`

In the `aesim` repo the CLT path is `command_line_tools/sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js`.

## Extract the name table

```bash
node -e "
const fs=require('fs');
const src=fs.readFileSync('command_line_tools/sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js','utf8');
const re=/([a-z_0-9]+):\s*1258\d{5}/g;
const names=new Set(); let m;
while((m=re.exec(src))!==null){names.add(m[1]);}
const arr=[...names];
console.log('total:', arr.length);
console.log(arr.filter(n=>/<regex>/.test(n)).join(' '));
"
```

The regex `([a-z_0-9]+):\s*1258\d{5}` matches the `name: 1258XXXXXX` id assignment pattern used by the file; ids all start with `1258` in the symbol block, so this avoids picking up unrelated numeric literals.

- Filter with a regex to find concepts: `/pencil|edit|trash|gearshape|chevron|bolt/`
- Print the full list with `console.log(arr.sort().join('\n'))`
- Table size: ~7,300 names for API 26.

## Use in code

```typescript
SymbolGlyph($r('sys.symbol.archivebox'))
  .fontSize(16)
  .fontColor([this.theme.dim])
```

- `fontColor` takes an **array** of `ResourceColor` (`[hex]`), not a bare string.
- For text+icon buttons, thread a `symbol` prop through a shared `ActionButton` and render the glyph before the label; use `''` to suppress it.

## Names verified absent (API 26)

`refresh`, `shippingbox`, `cube`, `puzzlepiece`, `flask`, `scroll`, `clipboard`, `desktopcomputer`, `laptop`, `ellipsis`, `sum`, `pencil`.

Common substitutes:

| Concept | Use |
|---|---|
| refresh / reload | `arrow_clockwise` / `arrow_counterclockwise` |
| package / box | `archivebox` |
| puzzle piece | `puzzle` |
| desktop / monitor | `desktop` / `computer` / `pc` |
| document | `doc` / `doc_text` / `doc_plaintext` |
| flask / lab | no match — use custom SVG or a nearby concept (`waveform`, `exclamationmark_triangle`) |
| clipboard / list | `list_bullet` / `list_square` |
| pencil / edit | `pencil_line` / `square_and_pencil` |
| ellipsis (vertical) | `ellipsis_circle` |
| warning | `exclamationmark` / `exclamationmark_triangle` / `exclamationmark_circle` |
| close / X | `xmark` / `xmark_circle` |
| checkmark | `checkmark` / `checkmark_circle` |

## Build error reference

```
10903329 ArkTS Compiler Error
Error Message: Unknown resource name '<name>'. At File: <file>:<line>:<col>
```

Only the first invalid name per build is reported. Grep the table instead of iterating builds.