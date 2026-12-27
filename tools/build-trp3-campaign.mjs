#!/usr/bin/env node
// Build a TRP3: Extended campaign (剧本) that drives the tentacle filter.
//
// A campaign is a CA root object owning quests (QU) whose steps (ST) can run
// workflows. This builder emits one quest with plain text steps plus steps that
// send the TTFL signal ("signal_send" effect) to the campaign runner's current
// target, so a DM can advance steps instead of typing slash commands.
import { readFile, writeFile, mkdir, rename } from 'node:fs/promises';
import { resolve, dirname, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { createHash } from 'node:crypto';
import luaparse from 'luaparse';
import { encodeExport, decodeExport, serializeAce } from './lib/trp3-codec.mjs';

const digest = value => createHash('sha256').update(value).digest('hex');
function assert(ok, message) { if (!ok) throw new Error(message); }

const EFFECT_SECURITY = {
    signal_send: 3, text: 3, run_workflow: 3, document_show: 3,
    script: 1, secure_macro: 1,
};
const SECURITY_REASONS = { script: 'SEC_REASON_SCRIPT', secure_macro: 'SEC_REASON_MACRO' };

function scanCampaignSecurity(rootId, root) {
    let minimum = 3;
    const details = {};
    function visit(id, object) {
        for (const workflow of Object.values(object.SC || {})) {
            for (const step of Object.values(workflow.ST || {})) {
                for (const effect of step.e || []) {
                    assert(EFFECT_SECURITY[effect.id] !== undefined, `Unknown campaign effect: ${effect.id}`);
                    minimum = Math.min(minimum, EFFECT_SECURITY[effect.id]);
                    const reason = SECURITY_REASONS[effect.id];
                    if (reason) (details[reason] ||= []).push(id);
                }
            }
        }
        for (const group of ['IN', 'QE', 'ST']) {
            for (const [childId, child] of Object.entries(object[group] || {})) visit(childId, child);
        }
    }
    visit(rootId, root);
    return { securityLevel: minimum, details };
}

function stepObject(text, signal, initial) {
    const step = {
        TY: 'ST',
        MD: { MO: 'NO' },
        BA: { TX: text },
    };
    if (initial) step.BA.IN = true;
    if (signal) {
        step.SC = {
            onStart: {
                ST: {
                    '1': { t: 'list', e: [{ id: 'signal_send', args: ['TTFL', signal] }] },
                },
            },
        };
        step.LI = { OS: 'onStart' };
    }
    return step;
}

function validateCampaign(root) {
    assert(root.TY === 'CA', 'Campaign root must be TY=CA');
    const quests = root.QE;
    assert(quests && Object.keys(quests).length > 0, 'Campaign needs at least one quest');
    for (const [questId, quest] of Object.entries(quests)) {
        assert(quest.TY === 'QU', `Quest ${questId} must be TY=QU`);
        const steps = quest.ST;
        assert(steps && Object.keys(steps).length > 0, `Quest ${questId} needs steps`);
        let initial = 0;
        for (const [stepId, step] of Object.entries(steps)) {
            assert(step.TY === 'ST', `Step ${questId}.${stepId} must be TY=ST`);
            assert(typeof step.BA?.TX === 'string' && step.BA.TX.length > 0, `Step ${questId}.${stepId} needs text`);
            if (step.BA.IN) initial += 1;
            for (const [workflowId, wf] of Object.entries(step.SC || {})) {
                assert(wf.ST?.['1'], `Workflow ${workflowId} in ${stepId} needs entry node 1`);
                for (const node of Object.values(wf.ST)) {
                    for (const effect of node.e || []) {
                        if (effect.id === 'script') luaparse.parse(effect.args[0], { luaVersion: '5.1' });
                        if (effect.id === 'signal_send') {
                            assert(effect.args[0] === 'TTFL', 'Only the TTFL signal id is supported');
                            assert(typeof effect.args[1] === 'string' && effect.args[1].startsWith('v1 '), 'Signal payload must be a v1 string');
                        }
                    }
                }
            }
            if (step.LI?.OS) assert(step.SC?.[step.LI.OS], `Dangling LI.OS in ${stepId}`);
        }
        assert(initial === 1, `Quest ${questId} must have exactly one initial step (BA.IN)`);
    }
    assert(root.QE && Object.values(root.QE).some(quest => quest.BA?.IN), 'Campaign needs an initial quest (BA.IN)');
}

export async function buildCampaign(manifestPath, options = {}) {
    const manifestPathResolved = resolve(manifestPath);
    const base = dirname(manifestPathResolved);
    const manifest = JSON.parse(await readFile(manifestPathResolved, 'utf8'));
    for (const key of ['slug', 'rootId', 'name', 'description', 'icon', 'publisher', 'createdAt', 'objectVersion', 'releaseVersion', 'target', 'quest']) {
        assert(manifest[key] !== undefined && manifest[key] !== '', `Missing campaign.${key}`);
    }
    assert(/^[a-zA-Z0-9]+$/.test(manifest.rootId), 'Root ID must be alphanumeric');
    assert(Number.isInteger(manifest.target.extendedBuild) && manifest.target.extendedDisplayVersion, 'Target profile required');
    const quest = manifest.quest;
    assert(Array.isArray(quest.steps) && quest.steps.length > 0, 'quest.steps required');

    const steps = {};
    quest.steps.forEach((step, index) => {
        const id = 'step_' + (index + 1);
        steps[id] = stepObject(step.text, step.signal || null, index === 0);
    });

    const root = {
        TY: 'CA',
        MD: {
            MO: 'NO', V: manifest.objectVersion, CB: manifest.publisher, SB: manifest.publisher,
            CD: manifest.createdAt, SD: options.savedAt || manifest.savedAt || manifest.createdAt,
            tV: manifest.target.extendedBuild, dV: manifest.target.extendedDisplayVersion, LO: 'zhCN',
        },
        BA: {
            NA: manifest.name,
            RA: manifest.rating || '1 - 100',
            DE: manifest.description,
            IC: manifest.icon,
        },
        QE: {
            quest_1: {
                TY: 'QU',
                MD: { MO: 'NO' },
                BA: {
                    NA: quest.name || manifest.name,
                    IC: quest.icon || 'achievement_quests_completed_07',
                    DE: quest.description || manifest.description,
                    PR: true,
                    IN: true,
                },
                ST: steps,
                OB: {},
            },
        },
        HA: [],
    };
    validateCampaign(root);
    Object.assign(root, scanCampaignSecurity(manifest.rootId, root));

    const tuple = [manifest.target.extendedBuild, manifest.rootId, root, manifest.target.extendedDisplayVersion];
    const encoded = encodeExport(tuple);
    assert(encoded.length < 500000, 'Short export exceeds 500,000 characters');
    const typed = decodeExport(encoded, true);
    assert(typed instanceof Map, 'Typed round trip failed');
    const rootRoundTrip = typed.get(3);
    assert(rootRoundTrip.get('TY') === 'CA', 'Campaign type corrupted');
    assert(rootRoundTrip.get('QE').get('quest_1').get('TY') === 'QU', 'Quest type corrupted');
    const stepRoundTrip = rootRoundTrip.get('QE').get('quest_1').get('ST');
    assert(stepRoundTrip instanceof Map, 'Steps corrupted');

    const report = {
        format: 'TRP3 Extended short export',
        builder: 'tools/build-trp3-campaign.mjs',
        candidateStatus: 'requires-in-game-verification',
        slug: manifest.slug,
        rootId: manifest.rootId,
        name: manifest.name,
        publisher: manifest.publisher,
        createdAt: manifest.createdAt,
        objectVersion: manifest.objectVersion,
        releaseVersion: manifest.releaseVersion,
        target: manifest.target,
        sourceHash: digest(JSON.stringify(manifest)),
        objectHash: digest(serializeAce(root)),
        exportHash: digest(encoded),
        sizes: { exportCharacters: encoded.length, stepCount: Object.keys(steps).length },
        security: { level: root.securityLevel, details: root.details },
        checks: { structuralValidation: true, typedRoundTrip: true, signalPayloadValidated: true },
        inGameVerified: false,
    };

    const out = resolve(options.out || join(base, 'dist'));
    if (options.verifyOnly) {
        const current = (await readFile(join(out, 'campaign.t3e.txt'), 'utf8')).trim();
        assert(current === encoded, 'Existing campaign build is stale');
        return report;
    }
    await mkdir(out, { recursive: true });
    const outputs = {
        'campaign.t3e.txt': encoded + '\n',
        'campaign.decoded.json': JSON.stringify({ exportTuple: decodeExport(encoded), summary: report }, null, 2) + '\n',
        'campaign-report.json': JSON.stringify(report, null, 2) + '\n',
    };
    for (const [name, text] of Object.entries(outputs)) await writeFile(join(out, name + '.tmp'), text, 'utf8');
    for (const name of Object.keys(outputs)) await rename(join(out, name + '.tmp'), join(out, name));
    return report;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
    const [manifestPath, ...args] = process.argv.slice(2);
    if (!manifestPath) {
        console.error('Usage: node tools/build-trp3-campaign.mjs <campaign.json> [--out dir] [--verify-only] [--saved-at timestamp]');
        process.exitCode = 1;
    } else {
        const options = {};
        try {
            for (let i = 0; i < args.length; i++) {
                if (args[i] === '--verify-only') options.verifyOnly = true;
                else if (['--out', '--saved-at'].includes(args[i])) {
                    assert(args[i + 1], 'Missing option value');
                    options[{ '--out': 'out', '--saved-at': 'savedAt' }[args[i]]] = args[++i];
                } else throw new Error(`Unknown option ${args[i]}`);
            }
            const report = await buildCampaign(manifestPath, options);
            console.log(JSON.stringify({
                slug: report.slug, rootId: report.rootId, objectVersion: report.objectVersion,
                exportCharacters: report.sizes.exportCharacters, steps: report.sizes.stepCount,
                security: report.security, checks: report.checks,
            }, null, 2));
        } catch (err) {
            console.error(err.message);
            process.exitCode = 1;
        }
    }
}
