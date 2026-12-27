import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile, writeFile, mkdir, mkdtemp } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { build } from '../tools/build-trp3-item.mjs';
import { decodeExport } from '../tools/lib/trp3-codec.mjs';

const manifest = resolve('examples/tentacle-filter/item.json');
await mkdir('.test-output', { recursive: true });

test('generic builder emits a deterministic, decodable TRP3 item', async () => {
  const out = await mkdtemp(resolve('.test-output/generic-'));
  const first = await build(manifest, { out });
  const encoded = await readFile(join(out, 'item.t3e.txt'), 'utf8');
  const second = await build(manifest, { out });
  assert.equal(first.exportHash, second.exportHash);
  assert.equal(encoded, await readFile(join(out, 'item.t3e.txt'), 'utf8'));

  const root = decodeExport(encoded)['3'];
  assert.equal(root.TY, 'IT');
  assert.equal(root.MD.MO, 'EX');
  assert.equal(root.MD.CB, first.publisher);
  assert.equal(root.MD.V, first.objectVersion);
  assert.equal(root.MD.dV, first.target.extendedDisplayVersion);
  assert.equal(root.BA.US, true);
  assert.equal(root.LI.OU, 'onUse');
  assert.equal(root.IN.help.TY, 'DO');

  const steps = root.SC.onUse.ST;
  assert.equal(steps['1'].e['1'].id, 'secure_macro');
  assert.equal(steps['1'].n, '2');
  assert.equal(steps['2'].t, 'delay');
  assert.equal(steps['2'].d, 0.1);
  assert.equal(steps['3'].e['1'].id, 'script');
  assert.equal(Buffer.byteLength(steps['1'].e['1'].args['1'], 'utf8'), first.sizes.macroBytes);
  assert.ok(first.sizes.macroBytes <= 255, 'secure macro must fit the TRP3 editor limit');
  assert.equal(first.security.level, 1);
  assert.ok(first.security.details.SEC_REASON_SCRIPT.includes(first.rootId));
  assert.ok(first.security.details.SEC_REASON_MACRO.includes(first.rootId));

  const decoded = JSON.parse(await readFile(join(out, 'item.decoded.json'), 'utf8'));
  assert.equal(decoded.summary.rootId, first.rootId);
  assert.equal(decoded.summary.checks.typedRoundTrip, true);
  assert.equal(first.inGameVerified, false);
});

test('development profile keeps module/entry markers for troubleshooting', async () => {
  const out = await mkdtemp(resolve('.test-output/generic-dev-'));
  await build(manifest, { out, profile: 'development' });
  const root = decodeExport(await readFile(join(out, 'item.t3e.txt'), 'utf8'))['3'];
  const script = root.SC.onUse.ST['3'].e['1'].args['1'];
  for (const marker of ['-- module: util', '-- module: filter', '-- module: protocol', '-- module: panel', '-- entry: main.lua']) {
    assert.ok(script.includes(marker), `missing ${marker}`);
  }
  assert.ok(script.includes('M.BUILD='), 'bundle must carry its build hash');
});

test('verify-only rejects a stale artifact and accepts a fresh build', async () => {
  const out = await mkdtemp(resolve('.test-output/generic-verify-'));
  await build(manifest, { out });
  await build(manifest, { out, verifyOnly: true });
  await writeFile(join(out, 'item.t3e.txt'), '!stale\n', 'utf8');
  await assert.rejects(build(manifest, { out, verifyOnly: true }), /stale/);
});

test('manifest identity problems fail before touching the artifact', async () => {
  const out = await mkdtemp(resolve('.test-output/generic-invalid-'));
  const base = JSON.parse(await readFile(manifest, 'utf8'));
  const dir = await mkdtemp(resolve('.test-output/generic-manifest-'));
  const broken = { ...base, rootId: 'with space' };
  const path = join(dir, 'item.json');
  await writeFile(path, JSON.stringify(broken), 'utf8');
  await assert.rejects(build(path, { out }), /Root ID/);
});
