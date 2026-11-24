#!/usr/bin/env node
/**
 * 提交前一站式验证：模型单测 → ArkTS lint → 构建。
 *
 * 用法（仓库根或 HomoCalc 均可用）：
 *   node HomoCalc/tools/verify.mjs                 # 全部三步
 *   node HomoCalc/tools/verify.mjs --skip-build    # 只跑单测 + lint（改引擎/测试时最快）
 *   node HomoCalc/tools/verify.mjs --skip-lint     # 跳过 lint
 *   node HomoCalc/tools/verify.mjs --tests         # 只跑模型单测
 *
 * 任一步失败即停止，并以该步的退出码结束；全部通过退出码 0。
 * 说明：模型单测不需要 DevEco；lint/build 需要本机 devecocli 与 SDK（见 AGENTS.md）。
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(here, '..');

const argv = process.argv.slice(2);
const showHelp = argv.includes('--help') || argv.includes('-h');
const onlyTests = argv.includes('--tests');
const skipLint = onlyTests || argv.includes('--skip-lint');
const skipBuild = onlyTests || argv.includes('--skip-build');

if (showHelp) {
  console.log(fs.readFileSync(fileURLToPath(import.meta.url), 'utf8').split('*/')[0]);
  process.exit(0);
}

function quote(value) {
  return /\s/.test(value) ? `"${value}"` : value;
}

const steps = [
  {
    name: 'model tests',
    command: `${quote(process.execPath)} tools/run-tests.mjs`,
    skip: false,
  },
  {
    name: 'lint',
    command: 'devecocli check lint entry/src/main/ets',
    skip: skipLint,
  },
  {
    name: 'build',
    command: 'devecocli build',
    skip: skipBuild,
  },
];

const enabled = steps.filter((step) => !step.skip);
console.log(`verify: ${enabled.length} step(s) in ${projectRoot}`);

for (let i = 0; i < enabled.length; i++) {
  const step = enabled[i];
  const startedAt = Date.now();
  console.log(`\n[${i + 1}/${enabled.length}] ${step.name}: ${step.command}`);
  const result = spawnSync(step.command, {
    cwd: projectRoot,
    stdio: 'inherit',
    shell: true,
  });
  const seconds = ((Date.now() - startedAt) / 1000).toFixed(1);
  if (result.error) {
    console.error(`\n${step.name} could not start: ${result.error.message}`);
    process.exit(1);
  }
  if (result.status !== 0) {
    console.error(`\n${step.name} FAILED (exit ${result.status}, ${seconds}s)`);
    process.exit(result.status === null ? 1 : result.status);
  }
  console.log(`${step.name} ok (${seconds}s)`);
}

console.log('\nverify: all steps passed');
