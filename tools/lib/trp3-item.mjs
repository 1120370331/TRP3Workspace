import { readFile, realpath } from 'node:fs/promises';
import { resolve, relative, isAbsolute } from 'node:path';

function assert(ok, message) { if (!ok) throw new Error(message); }

export async function readLocal(base, name) {
  assert(typeof name === 'string' && !isAbsolute(name), 'Source path must be relative');
  const canonicalBase = await realpath(base), full = await realpath(resolve(base, name));
  const rel = relative(canonicalBase, full);
  assert(rel && !rel.startsWith('..') && !isAbsolute(rel), `Source escapes item directory: ${name}`);
  const bytes = await readFile(full);
  assert(!(bytes[0]===0xef&&bytes[1]===0xbb&&bytes[2]===0xbf), `Unexpected UTF-8 BOM: ${name}`);
  const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  assert(!text.startsWith('\ufeff'), `Unexpected UTF-8 BOM: ${name}`);
  // TRP3's outer workflow compiler escapes LF but leaves CR inside quoted
  // script arguments. Canonicalize every input (entry, modules and engine)
  // before hashing/bundling so Windows checkouts remain importable.
  return text.replace(/\r\n?/g, '\n');
}

const securityMap = { script:[1,'SEC_REASON_SCRIPT'], secure_macro:[1,'SEC_REASON_MACRO'], document_show:[3], text:[3], run_workflow:[3] };
export function scanSecurity(rootId, root) {
  let minimum = 3; const details = {};
  function visit(id, object) {
    for (const wf of Object.values(object.SC || {})) for (const step of Object.values(wf.ST || {})) {
      if (!['list','delay'].includes(step.t)) throw new Error('This builder only emits list/delay steps');
      for (const effect of step.e || []) {
        const known = securityMap[effect.id]; assert(known, `Unknown effect: ${effect.id}`);
        minimum = Math.min(minimum, known[0]);
        if (known[0] < 3) (details[known[1]] ||= []).push(id);
      }
    }
    // Match the pinned upstream iterateObject's child-ID convention exactly.
    for (const group of ['IN','QE','ST']) for (const [id, child] of Object.entries(object[group] || {})) visit(id, child);
  }
  visit(rootId, root); return { securityLevel:minimum, details };
}
