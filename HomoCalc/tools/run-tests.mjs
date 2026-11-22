#!/usr/bin/env node
/**
 * 在 Node 下直接运行 entry/src/test 的 hypium 用例（无需 DevEco Studio）。
 *
 * 做法：
 *   1. 把 entry/src/main/ets/model 与 entry/src/test 复制到系统临时目录，
 *      .ets 重命名为 .ts，并把无扩展名的相对 import 补成 .ts；
 *   2. 生成一个最小 @ohos/hypium 桩（describe / it / expect）；
 *   3. 由 Node 的类型擦除直接执行 List.test.ts。
 *
 * 用法：
 *   node HomoCalc/tools/run-tests.mjs          # 跑完清理临时目录
 *   node HomoCalc/tools/run-tests.mjs --keep   # 保留临时目录便于排查
 *
 * 注意：这是引擎层测试的快速回路；UI/设备行为仍需 devecocli 在模拟器或真机验证。
 */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(here, '..');
const entryRoot = path.join(projectRoot, 'entry');
const keep = process.argv.includes('--keep');

const work = fs.mkdtempSync(path.join(os.tmpdir(), 'homocalc-tests-'));
const targetEntry = path.join(work, 'entry');

// ArkTS 的 interface/type 在 Node 类型擦除后不存在运行时导出，
// 但引擎文件里有 `import { InputBuffer, NegateGate }` 这类混用写法；
// 收集全部类型名，导入时剔除，避免 Node 报“does not provide an export”。
const typeOnlyNames = new Set();

function collectTypeOnlyNames(sourceDir) {
  for (const entry of fs.readdirSync(sourceDir, { withFileTypes: true })) {
    const sourcePath = path.join(sourceDir, entry.name);
    if (entry.isDirectory()) {
      collectTypeOnlyNames(sourcePath);
      continue;
    }
    if (!entry.isFile() || !entry.name.endsWith('.ets')) {
      continue;
    }
    const content = fs.readFileSync(sourcePath, 'utf8');
    for (const match of content.matchAll(/export\s+(?:interface|type)\s+([A-Za-z0-9_$]+)/g)) {
      typeOnlyNames.add(match[1]);
    }
  }
}

function stripTypeOnlyImports(source) {
  return source.replace(/^import\s*\{([^}]*)\}\s*from\s*'([^']+)';\s*$/gm, (match, names, specifier) => {
    const parts = names.split(',').map((part) => part.trim()).filter((part) => part.length > 0);
    const kept = parts.filter((part) => {
      const base = part.split(/\s+as\s+/)[0].trim();
      return !typeOnlyNames.has(base);
    });
    if (kept.length === 0) {
      return '';
    }
    return `import { ${kept.join(', ')} } from '${specifier}';`;
  });
}

function rewriteImports(source) {
  return source.replace(/from\s+'(\.[^']+)'/g, (match, specifier) => {
    if (specifier.endsWith('.ts') || specifier.endsWith('.js')) {
      return match;
    }
    return `from '${specifier}.ts'`;
  });
}

function copyTree(sourceDir, targetDir) {
  fs.mkdirSync(targetDir, { recursive: true });
  for (const entry of fs.readdirSync(sourceDir, { withFileTypes: true })) {
    const sourcePath = path.join(sourceDir, entry.name);
    if (entry.isDirectory()) {
      copyTree(sourcePath, path.join(targetDir, entry.name));
      continue;
    }
    if (!entry.isFile() || !entry.name.endsWith('.ets')) {
      continue;
    }
    const targetName = entry.name.slice(0, -'.ets'.length) + '.ts';
    const content = rewriteImports(stripTypeOnlyImports(fs.readFileSync(sourcePath, 'utf8')));
    fs.writeFileSync(path.join(targetDir, targetName), content);
  }
}

function writeHypiumStub() {
  const packageDir = path.join(work, 'node_modules', '@ohos', 'hypium');
  fs.mkdirSync(packageDir, { recursive: true });
  fs.writeFileSync(
    path.join(packageDir, 'package.json'),
    JSON.stringify({ name: '@ohos/hypium', version: '0.0.0-stub', type: 'module', main: 'index.js' }, null, 2)
  );
  fs.writeFileSync(
    path.join(packageDir, 'index.js'),
    `const state = { tests: 0, passed: 0, failures: [] };
let suiteName = '';

function format(value) {
  try {
    return typeof value === 'bigint' ? value.toString() + 'n' : JSON.stringify(value);
  } catch (error) {
    return String(value);
  }
}

function deepEqual(left, right) {
  if (Object.is(left, right)) {
    return true;
  }
  if (typeof left !== typeof right) {
    return false;
  }
  if (left === null || right === null || typeof left !== 'object') {
    return false;
  }
  try {
    return JSON.stringify(left) === JSON.stringify(right);
  } catch (error) {
    return false;
  }
}

export function describe(name, body) {
  const previous = suiteName;
  suiteName = previous.length > 0 ? previous + ' > ' + name : name;
  try {
    body();
  } finally {
    suiteName = previous;
  }
}

export function it(name, _filter, body) {
  state.tests++;
  const fullName = suiteName.length > 0 ? suiteName + ' > ' + name : name;
  try {
    body();
    state.passed++;
  } catch (error) {
    state.failures.push({ name: fullName, error });
  }
}

export function expect(actual) {
  return {
    assertEqual(expected) {
      if (!deepEqual(actual, expected)) {
        throw new Error('assertEqual failed: got ' + format(actual) + ', want ' + format(expected));
      }
    },
    assertTrue() {
      if (actual !== true) {
        throw new Error('assertTrue failed: got ' + format(actual));
      }
    },
    assertFalse() {
      if (actual !== false) {
        throw new Error('assertFalse failed: got ' + format(actual));
      }
    },
    assertLess(max) {
      if (!(actual < max)) {
        throw new Error('assertLess failed: got ' + format(actual) + ', want < ' + format(max));
      }
    },
    assertNull() {
      if (actual !== null) {
        throw new Error('assertNull failed: got ' + format(actual));
      }
    }
  };
}

export function getState() {
  return state;
}
`
  );
}

async function main() {
  // 引擎里只有 UnitConverterEngine 的图标表引用了 ArkUI 的 $r；
  // 单测不消费图标，给它一个返回稳定字符串的桩即可。
  globalThis.$r = (resource) => String(resource);
  collectTypeOnlyNames(path.join(entryRoot, 'src', 'main', 'ets', 'model'));
  copyTree(path.join(entryRoot, 'src', 'main', 'ets', 'model'), path.join(targetEntry, 'src', 'main', 'ets', 'model'));
  copyTree(path.join(entryRoot, 'src', 'test'), path.join(targetEntry, 'src', 'test'));
  writeHypiumStub();

  const stubUrl = pathToFileURL(path.join(work, 'node_modules', '@ohos', 'hypium', 'index.js')).href;
  const suiteUrl = pathToFileURL(path.join(targetEntry, 'src', 'test', 'List.test.ts')).href;
  const stub = await import(stubUrl);
  const suite = await import(suiteUrl);
  suite.default();

  const state = stub.getState();
  if (state.failures.length > 0) {
    for (const failure of state.failures) {
      console.error(`FAIL ${failure.name}`);
      console.error(`     ${failure.error && failure.error.message ? failure.error.message : failure.error}`);
    }
    console.error(`\n${state.passed}/${state.tests} passed, ${state.failures.length} failed`);
    process.exitCode = 1;
  } else {
    console.log(`${state.passed}/${state.tests} model tests passed`);
  }
}

try {
  await main();
} catch (error) {
  console.error(error && error.stack ? error.stack : error);
  process.exitCode = 1;
} finally {
  if (keep) {
    console.log(`Kept test workspace: ${work}`);
  } else {
    fs.rmSync(work, { recursive: true, force: true });
  }
}
