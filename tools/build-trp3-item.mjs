#!/usr/bin/env node
// Build a plain Total RP 3: Extended item (no ItemGame runtime) from a manifest
// and Lua sources, then round-trip the short export through the existing codec.
//
// A native script runs directly in TRP3E. Only UI bundles need the macro and delay.
import { readFile, writeFile, mkdir, rename, rm } from 'node:fs/promises';
import { resolve, dirname, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { createHash } from 'node:crypto';
import luaparse from 'luaparse';
import { encodeExport, decodeExport, serializeAce } from './lib/trp3-codec.mjs';
import { makeBootstrap } from './lib/item-game-bootstrap.mjs';
import { compileLua } from './lib/lua-compile.mjs';
import { scanSecurity, readLocal } from './lib/trp3-item.mjs';

const digest = value => createHash('sha256').update(value).digest('hex');
function assert(ok, message) { if (!ok) throw new Error(message); }
function luaString(value) {
  return '"' + String(value).replace(/[\\"\x00-\x1f\x7f]/g, c => '\\' + c.charCodeAt(0).toString().padStart(3, '0')) + '"';
}
function document(name, text) {
  return { TY: 'DO', MD: { MO: 'NO' }, BA: { NA: name }, BT: true, PA: [{ TX: text }], SC: {}, LI: {}, HA: [] };
}

function validateRoot(root) {
  function visit(object, id) {
    for (const key of ['OU', 'OD']) if (object.LI?.[key]) assert(object.SC?.[object.LI[key]], `Dangling LI.${key} in ${id}`);
    if (object.US?.SC) assert(object.SC?.[object.US.SC], `Dangling use workflow in ${id}`);
    for (const [workflowID, workflow] of Object.entries(object.SC || {})) {
      assert(workflow.ST?.['1'], `Workflow ${workflowID} in ${id} is missing entry node 1`);
      for (const [nodeID, step] of Object.entries(workflow.ST)) {
        assert(['list', 'delay'].includes(step.t), `Workflow ${workflowID}.${nodeID} has an unsupported node type`);
        if (step.n) assert(workflow.ST[step.n], `Workflow ${workflowID}.${nodeID} points to a missing successor`);
        if (step.t === 'delay') assert(Number.isFinite(step.d) && step.d > 0 && step.d <= 60, `Invalid delay in ${workflowID}.${nodeID}`);
      }
    }
    for (const [childID, child] of Object.entries(object.IN || {})) {
      assert(!childID.includes(' '), 'Inner ID must not contain a space');
      visit(child, childID);
    }
  }
  visit(root, 'root');
}

function validateLua(root) {
  const check = (code, what) => {
    assert(!code.includes('\r'), `${what} must use canonical LF line endings`);
    luaparse.parse(code, { luaVersion: '5.1' });
  };
  function visit(object) {
    for (const workflow of Object.values(object.SC || {})) {
      for (const step of Object.values(workflow.ST)) {
        for (const effect of step.e || []) {
          if (effect.id === 'script') check(effect.args[0], 'script effect');
          if (effect.id === 'secure_macro') check(effect.args[0].replace(/^\/run /, ''), 'secure macro');
        }
      }
    }
    Object.values(object.IN || {}).forEach(visit);
  }
  visit(root);
}

export async function build(manifestPath, options = {}) {
  manifestPath = resolve(manifestPath);
  const base = dirname(manifestPath);
  const manifest = JSON.parse(await readFile(manifestPath, 'utf8'));
  const required = ['slug', 'rootId', 'name', 'description', 'icon', 'publisher', 'createdAt', 'objectVersion', 'releaseVersion', 'target'];
  for (const key of required) assert(manifest[key] !== undefined && manifest[key] !== '', `Missing manifest.${key}`);
  assert(/^[a-zA-Z0-9]+$/.test(manifest.rootId), 'Root ID must be alphanumeric and stable');
  assert(/^[^\s]+-[^\s-]+$/.test(manifest.publisher), 'publisher must be a character-realm ID');
  assert(Number.isInteger(manifest.objectVersion) && manifest.objectVersion > 0, 'objectVersion must be a positive integer');
  assert(Number.isInteger(manifest.target?.extendedBuild) && manifest.target.extendedDisplayVersion, 'An explicit TRP3E target profile is required');
  assert(typeof manifest.entry === 'object' && manifest.entry?.source, 'entry.source is required');
  // Existing installer-based manifests predate the mode field.
  const mode = manifest.entry.mode ?? 'ui';
  assert(['script', 'ui'].includes(mode), 'entry.mode must be script or ui');
  assert(mode !== 'script' || !Object.keys(manifest.modules || {}).length, 'A native script uses a single entry file');
  const profile = options.profile || manifest.build?.profile || 'release';
  assert(['release', 'development'].includes(profile), 'profile must be release or development');

  const entrySource = await readLocal(base, manifest.entry.source);
  const modules = [];
  for (const [name, path] of Object.entries(manifest.modules || {}).sort(([a], [b]) => a.localeCompare(b))) {
    assert(/^[a-zA-Z][a-zA-Z0-9_]*$/.test(name), `Invalid module name: ${name}`);
    const source = await readLocal(base, path);
    assert(!/\brequire\s*\(/.test(source), `Module ${name} must not call require()`);
    modules.push({ name, path, source });
  }
  assert(!/\brequire\s*\(/.test(entrySource), 'Entry source must not call require()');

  const helpText = manifest.helpText || `${manifest.name}\n\n${manifest.description}`;
  const stateKey = manifest.stateKey ?? `TRP3_Item_${manifest.rootId}`;
  assert(/^TRP3_[A-Za-z0-9_]+$/.test(stateKey), 'Invalid UI state key');
  const label = manifest.name;
  const sourceHash = digest(JSON.stringify({ manifest, entrySource, modules: modules.map(m => [m.name, m.source]) }));
  const debugBundle = mode === 'script' ? entrySource : `-- Generated by build-trp3-item; sourceHash ${sourceHash}
local G=args._G
if type(G)~="table" then effect("text",args,${luaString(`[${label}] 未获得 GUI 能力：请从 TRP3 背包右键使用道具，并在安全提示里允许本道具的脚本与短宏。`)},1) return end
local M={}
M.ROOT=${luaString(manifest.rootId)}
M.BUILD=${luaString(sourceHash)}
M.state=G.${stateKey}
if type(M.state)~="table" then M.state={} G.${stateKey}=M.state end
${modules.map(({ name, source }) => `-- module: ${name}
do local install=(function()
${source}
end)(); if type(install)~="function" then G.error("module ${name} must return a function") end; install(M,G) end`).join('\n')}
-- entry: ${manifest.entry.source}
do local install=(function()
${entrySource}
end)(); if type(install)~="function" then G.error("entry must return a function") end; install(M,G) end
local ok,err=G.pcall(M.boot,args)
if not ok then effect("text",args,${luaString(`[${label}] 启动失败：`)}..G.tostring(err),1) end
`;
  const compilation = compileLua(debugBundle, { minify: profile === 'release' });
  const bundle = compilation.code;

  const bootstrap = mode === 'ui' ? makeBootstrap(manifest.rootId) : null;
  const script = { t: 'list', e: [{ id: 'script', args: [bundle] }] };
  const steps = bootstrap ? {
    '1': { t: 'list', e: [{ id: 'secure_macro', args: [bootstrap.macro] }], n: '2' },
    '2': { t: 'delay', d: bootstrap.delay, n: '3' },
    '3': script,
  } : { '1': script };

  const root = {
    TY: 'IT',
    MD: {
      MO: 'EX', V: manifest.objectVersion, CB: manifest.publisher, SB: manifest.publisher,
      CD: manifest.createdAt, SD: options.savedAt || manifest.savedAt || manifest.createdAt,
      tV: manifest.target.extendedBuild, dV: manifest.target.extendedDisplayVersion, LO: 'zhCN',
    },
    BA: {
      NA: manifest.name, DE: manifest.description, IC: manifest.icon, US: true, VA: 0, WE: 0,
      ...(manifest.quality !== undefined ? { QA: manifest.quality } : {}),
      ...(manifest.showReleaseVersion ? { LE: `版本：${manifest.releaseVersion}` } : {}),
    },
    US: { SC: 'onUse', AC: manifest.actionText || '使用' },
    LI: { OU: 'onUse' },
    HA: [],
    SC: {
      onUse: { ST: steps },
      wf_help: { ST: { '1': { t: 'list', e: [{ id: 'document_show', args: [manifest.rootId + ' help'] }] } } },
    },
    IN: { help: document('使用说明', helpText) },
  };
  validateRoot(root);
  Object.assign(root, scanSecurity(manifest.rootId, root));
  validateLua(root);

  const tuple = [manifest.target.extendedBuild, manifest.rootId, root, manifest.target.extendedDisplayVersion];
  const encoded = encodeExport(tuple);
  assert(encoded.length < 500000, 'Short export exceeds 500,000 characters');
  const typed = decodeExport(encoded, true);
  assert(typed instanceof Map, 'Typed round trip failed');
  const rootRoundTrip = typed.get(3);
  assert(rootRoundTrip.get('SC').get('onUse').get('ST').has('1'), 'Workflow key type corrupted');
  assert(!rootRoundTrip.get('SC').get('onUse').get('ST').has(1), 'Workflow nodes must remain string keys');
  assert(rootRoundTrip.get('SC').get('onUse').get('ST').get(bootstrap ? '3' : '1').get('e').get(1).get('args').get(1) === bundle, 'Lua source bytes changed');

  const sizes = {
    sourceBytes: Buffer.byteLength(bundle),
    unminifiedSourceBytes: Buffer.byteLength(debugBundle),
    exportCharacters: encoded.length,
    macroCharacters: bootstrap?.macro.length ?? 0,
    macroBytes: bootstrap?.macroBytes ?? 0,
    macroLimit: 255,
  };
  const budget = manifest.build?.budgets || {};
  if (profile === 'release') {
    if (budget.sourceBytes !== undefined) assert(sizes.sourceBytes <= budget.sourceBytes, `Source budget exceeded: ${sizes.sourceBytes} > ${budget.sourceBytes}`);
    if (budget.exportCharacters !== undefined) assert(sizes.exportCharacters <= budget.exportCharacters, `Export budget exceeded: ${sizes.exportCharacters} > ${budget.exportCharacters}`);
  }

  const report = {
    format: 'TRP3 Extended short export',
    builder: 'tools/build-trp3-item.mjs',
    candidateStatus: 'requires-in-game-verification',
    slug: manifest.slug,
    rootId: manifest.rootId,
    name: manifest.name,
    publisher: manifest.publisher,
    createdAt: manifest.createdAt,
    objectVersion: manifest.objectVersion,
    releaseVersion: manifest.releaseVersion,
    target: manifest.target,
    profile,
    sourceHash,
    objectHash: digest(serializeAce(root)),
    exportHash: digest(encoded),
    toolchain: { node: process.versions.node, zlib: process.versions.zlib, luaparse: luaparse.version },
    sources: { entry: { path: manifest.entry.source, hash: digest(entrySource) }, modules: modules.map(m => ({ name: m.name, path: m.path, hash: digest(m.source) })) },
    sizes,
    bootstrap: bootstrap
      ? { workflowOrder: ['secure_macro', 'delay', 'script'], delaySeconds: bootstrap.delay, injectionTimeoutSeconds: bootstrap.timeout }
      : { workflowOrder: ['script'] },
    security: { level: root.securityLevel, details: root.details },
    checks: { structuralValidation: true, lua51Syntax: true, securityScan: true, typedRoundTrip: true, sourceByteEquality: true, canonicalLuaLineEndings: true, minifiedASTEquality: profile === 'release' },
    inGameVerified: false,
  };

  const out = resolve(options.out || join(base, 'dist'));
  if (options.verifyOnly) {
    const current = (await readFile(join(out, 'item.t3e.txt'), 'utf8')).trim();
    assert(current === encoded, 'Existing build is stale');
    return report;
  }
  await mkdir(out, { recursive: true });
  const outputs = {
    'item.t3e.txt': encoded + '\n',
    'item.decoded.json': JSON.stringify({ exportTuple: decodeExport(encoded), summary: report }, null, 2) + '\n',
    'build-report.json': JSON.stringify(report, null, 2) + '\n',
    'item.generated.lua': bundle,
    'item.debug.lua': debugBundle,
    ...(bootstrap ? { 'bootstrap-macro.txt': bootstrap.macro + '\n' } : {}),
  };
  for (const [name, text] of Object.entries(outputs)) await writeFile(join(out, name + '.tmp'), text, 'utf8');
  for (const name of Object.keys(outputs)) await rename(join(out, name + '.tmp'), join(out, name));
  if (!bootstrap) await rm(join(out, 'bootstrap-macro.txt'), { force: true });
  return report;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const [manifestPath, ...args] = process.argv.slice(2);
  if (!manifestPath) {
    console.error('Usage: node tools/build-trp3-item.mjs <item.json> [--profile release|development] [--out path] [--verify-only] [--saved-at timestamp]');
    process.exitCode = 1;
  } else {
    const options = {};
    try {
      for (let i = 0; i < args.length; i++) {
        if (args[i] === '--verify-only') options.verifyOnly = true;
        else if (['--out', '--profile', '--saved-at'].includes(args[i])) {
          assert(args[i + 1], 'Missing option value');
          options[{ '--out': 'out', '--profile': 'profile', '--saved-at': 'savedAt' }[args[i]]] = args[++i];
        } else throw new Error(`Unknown option ${args[i]}`);
      }
      const report = await build(manifestPath, options);
      console.log(JSON.stringify({
        slug: report.slug, rootId: report.rootId, objectVersion: report.objectVersion, profile: report.profile,
        sourceBytes: report.sizes.sourceBytes, exportCharacters: report.sizes.exportCharacters,
        macroBytes: report.sizes.macroBytes, security: report.security, checks: report.checks,
      }, null, 2));
    } catch (err) {
      console.error(err.message);
      process.exitCode = 1;
    }
  }
}
