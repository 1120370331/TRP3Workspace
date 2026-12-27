import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { decodeExport } from '../tools/lib/trp3-codec.mjs';

async function workspace(t) {
  const cwd = await mkdtemp(join(tmpdir(), 'trp3 workshop-'));
  t.after(() => rm(cwd, { recursive: true, force: true }));
  function run(tool, ...args) {
    const proc = spawnSync(process.execPath, [resolve('tools', tool), ...args], { cwd, encoding: 'utf8' });
    if (proc.error) throw proc.error;
    if (proc.status !== 0) throw new Error(proc.stderr);
  }
  return { cwd, run };
}

test('new native item builds in isolation, verifies and keeps its identity on update', async t => {
  const { cwd, run } = await workspace(t);
  const dir = join(cwd, 'items/counter');
  const file = join(dir, 'item.json');
  const args = ['new-item.mjs', 'counter', '计数器', '小星-测试服'];
  run(...args);
  const initial = JSON.parse(await readFile(file, 'utf8'));
  assert.match(initial.rootId, /^\d{10}[A-Za-z0-9]{5}$/);
  assert.equal(initial.entry.mode, 'script');
  assert.throws(() => run(...args), /EEXIST/);
  assert.throws(() => run('new-item.mjs', '../escape', ...args.slice(2)), /slug/);
  assert.throws(() => run('new-item.mjs', 'invalid', '道具', '未填'), /角色名/);
  run('build.mjs', 'items/counter');
  run('build.mjs', '--verify-only', 'items/counter');
  const artifact = join(dir, 'dist/item.t3e.txt');
  const item = decodeExport(await readFile(artifact, 'utf8'));
  assert.equal(item[2], initial.rootId);
  assert.equal(item[3].MD.CB, '小星-测试服');
  assert.deepEqual(Object.keys(item[3].SC.onUse.ST), ['1']);
  const effect = item[3].SC.onUse.ST[1].e[1];
  assert.equal(effect.id, 'script');
  assert.match(effect.args[1], /setVar/);
  assert.doesNotMatch(effect.args[1], /args\._G/);
  assert.deepEqual(Object.keys(item[3].details), ['SEC_REASON_SCRIPT']);
  await writeFile(join(dir, 'main.lua'), 'effect("text", args, "新版", 1)\n');
  assert.throws(() => run('build.mjs', '--verify-only', dir), /stale/);
  await writeFile(file, JSON.stringify({ ...initial, objectVersion: 2, releaseVersion: '1.1.0' }));
  run('build.mjs', dir);
  const updated = decodeExport(await readFile(artifact, 'utf8'));
  assert.equal(updated[2], item[2]);
  assert.equal(updated[3].MD.V, 2);
  assert.match(updated[3].SC.onUse.ST[1].e[1].args[1], /新版/);
});

test('UI and ItemGame starters build together with frozen verification', async t => {
  const { cwd, run } = await workspace(t);
  for (const mode of ['ui', 'game']) run('new-item.mjs', mode, '演示', '小星-测试服', mode);
  await mkdir(join(cwd, 'examples'));
  run('build.mjs', '--all', '--update-lock');
  run('build.mjs', '--all', '--verify-only', '--frozen-lockfile');
  for (const mode of ['ui', 'game']) {
    const dir = join(cwd, 'items', mode);
    const report = JSON.parse(await readFile(join(dir, 'dist/build-report.json'), 'utf8'));
    assert.equal(report.inGameVerified, false);
    assert.ok(report.sizes.macroBytes > 0 && report.sizes.macroBytes <= 255);
    if (mode === 'game') assert.deepEqual(report.packages.resolved, ['runtime']);
    else assert.match(await readFile(join(dir, 'dist/item.generated.lua'), 'utf8'), /M\.boot/);
  }
});
