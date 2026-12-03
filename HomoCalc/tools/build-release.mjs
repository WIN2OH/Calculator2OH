#!/usr/bin/env node
/**
 * 发布构建：一次产出 HAP 与 APP 两种签名产物。
 *
 * 用法（仓库根或 HomoCalc 均可用）：
 *   node HomoCalc/tools/build-release.mjs              # release 模式（默认）
 *   node HomoCalc/tools/build-release.mjs --debug      # debug 模式
 *
 * 为什么要这个脚本：`devecocli build` 不带 `--product` 时只走模块路径（assembleHap），
 * 只产出 HAP；只有带 `--product` 才走产品路径（assembleApp），额外产出 App Pack。
 * 发布需要两个产物，所以固定传 `--product`，并在构建后校验两个文件都存在。
 *
 * 前置条件：本机 `build-profile.json5` 已配置 signingConfigs（发布应使用自己的发布证书，
 * 调试证书签出的包只能本机安装）。详见 AGENTS.md「Build and validation」。
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(here, '..'); // HomoCalc/

const buildMode = process.argv.includes('--debug') ? 'debug' : 'release';
const product = 'default';

const hap = path.join(
  projectRoot,
  'entry/build/default/outputs/default/entry-default-signed.hap',
);
const app = path.join(projectRoot, 'build/outputs/default/HomoCalc-default-signed.app');

const command = `devecocli build --product ${product} --build-mode ${buildMode}`;
console.log(`build-release: ${command}  (cwd ${projectRoot})`);

const result = spawnSync(command, {
  cwd: projectRoot,
  stdio: 'inherit',
  shell: true,
});

if (result.error) {
  console.error(`\nbuild could not start: ${result.error.message}`);
  process.exit(1);
}
if (result.status !== 0) {
  console.error(`\nbuild FAILED (exit ${result.status})`);
  process.exit(result.status === null ? 1 : result.status);
}

const missing = [hap, app].filter((file) => !fs.existsSync(file));
if (missing.length > 0) {
  console.error('\n构建成功但产物缺失（检查 build-profile.json5 是否配了 signingConfigs）：');
  for (const file of missing) {
    console.error(`  missing: ${file}`);
  }
  process.exit(1);
}

const size = (file) => `${(fs.statSync(file).size / 1024 / 1024).toFixed(2)} MB`;
console.log('\n发布产物：');
console.log(`  HAP  ${hap}  (${size(hap)})`);
console.log(`  APP  ${app}  (${size(app)})`);
console.log('\n两个产物都要作为 Release 附件上传（见 .dsh/skills/gitee-release.md）。');
