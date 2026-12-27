import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile, writeFile, mkdir, mkdtemp } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { buildCampaign } from '../tools/build-trp3-campaign.mjs';
import { decodeExport } from '../tools/lib/trp3-codec.mjs';

const manifest = resolve('examples/tentacle-filter/campaign.json');
await mkdir('.test-output', { recursive: true });

test('campaign builder emits a decodable CA object with signal steps', async () => {
  const out = await mkdtemp(resolve('.test-output/campaign-'));
  const first = await buildCampaign(manifest, { out });
  const encoded = await readFile(join(out, 'campaign.t3e.txt'), 'utf8');
  const root = decodeExport(encoded)['3'];
  assert.equal(root.TY, 'CA');
  assert.equal(root.MD.CB, first.publisher);
  assert.equal(root.MD.V, first.objectVersion);

  const quest = root.QE.quest_1;
  assert.equal(quest.TY, 'QU');
  assert.equal(quest.BA.IN, true, 'campaign needs an initial quest');
  const steps = quest.ST;
  assert.equal(steps.step_1.BA.IN, true, 'first step must be the initial step');
  assert.equal(steps.step_2.SC.onStart.ST['1'].e['1'].id, 'signal_send');
  assert.equal(steps.step_2.SC.onStart.ST['1'].e['1'].args['1'], 'TTFL');
  assert.equal(steps.step_2.SC.onStart.ST['1'].e['1'].args['2'], 'v1 on i=2 d=0 n=4 k=0 m=1 g=1');
  assert.equal(steps.step_3.SC.onStart.ST['1'].e['1'].args['2'], 'v1 off');
  assert.equal(first.security.level, 3);
  assert.equal(first.sizes.stepCount, 3);

  const second = await buildCampaign(manifest, { out });
  assert.equal(first.exportHash, second.exportHash);
  assert.equal(encoded, await readFile(join(out, 'campaign.t3e.txt'), 'utf8'));
  await buildCampaign(manifest, { out, verifyOnly: true });
  await writeFile(join(out, 'campaign.t3e.txt'), '!stale\n', 'utf8');
  await assert.rejects(buildCampaign(manifest, { out, verifyOnly: true }), /stale/);
});

test('campaign builder rejects malformed signal payloads and missing steps', async () => {
  const base = JSON.parse(await readFile(manifest, 'utf8'));
  const dir = await mkdtemp(resolve('.test-output/campaign-invalid-'));

  const badSignal = { ...base, quest: { ...base.quest, steps: base.quest.steps.map((step, index) => index === 1 ? { ...step, signal: 'on' } : step) } };
  await writeFile(join(dir, 'campaign.json'), JSON.stringify(badSignal), 'utf8');
  await assert.rejects(buildCampaign(join(dir, 'campaign.json'), { out: join(dir, 'out') }), /v1/);

  const noSteps = { ...base, quest: { ...base.quest, steps: [] } };
  await writeFile(join(dir, 'campaign.json'), JSON.stringify(noSteps), 'utf8');
  await assert.rejects(buildCampaign(join(dir, 'campaign.json'), { out: join(dir, 'out') }), /steps/);
});
