#!/usr/bin/env node
import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { build as buildGame } from './build-item-game.mjs';
import { build as buildItem } from './build-trp3-item.mjs';
import { buildCampaign } from './build-trp3-campaign.mjs';

async function buildProject(dir, options, skipWithoutManifest = false) {
  const files = await readdir(dir);
  if (!files.includes('item.json')) {
    if (skipWithoutManifest) return;
    throw new Error(`Missing ${join(dir, 'item.json')}`);
  }
  const path = join(dir, 'item.json');
  const manifest = JSON.parse(await readFile(path, 'utf8'));
  const builder = manifest.content !== undefined ? buildGame : buildItem;
  const result = await builder(path, options);
  const status = options.verifyOnly ? 'Verified' : 'Built';
  console.log(`${status} ${join(dir, 'dist/item.t3e.txt')} (${result.rootId} v${result.objectVersion}, ${result.sizes.exportCharacters} chars, ${result.sizes.macroBytes} macro bytes)`);
  if (files.includes('campaign.json')) {
    const campaign = await buildCampaign(join(dir, 'campaign.json'), options);
    console.log(`${status} ${join(dir, 'dist/campaign.t3e.txt')} (${campaign.rootId} v${campaign.objectVersion})`);
  }
}

try {
  const options = {};
  const flags = { '--update-lock': 'updateLock', '--frozen-lockfile': 'frozenLockfile', '--verify-only': 'verifyOnly' };
  let target;
  for (const arg of process.argv.slice(2)) {
    if (Object.hasOwn(flags, arg)) options[flags[arg]] = true;
    else if (!target && (!arg.startsWith('-') || arg === '--all')) target = arg;
    else throw new Error(`Unexpected argument: ${arg}`);
  }
  if (options.updateLock && (options.verifyOnly || options.frozenLockfile)) {
    throw new Error('Cannot update a lock during verification or a frozen build');
  }
  if (target === '--all') {
    for (const base of ['examples', 'items']) {
      const entries = await readdir(base, { withFileTypes: true });
      for (const entry of entries.sort((a, b) => a.name.localeCompare(b.name))) {
        if (entry.isDirectory()) await buildProject(join(base, entry.name), options, true);
      }
    }
  } else {
    await buildProject(target ?? 'examples/performance-lab', options);
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
