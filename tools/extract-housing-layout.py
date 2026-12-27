"""Experimental, offline WPP text -> editor layout. No game/process/network access.

Parses create-object snapshots, not a share code or a raw .pkt file. Protocol
field provenance is pinned in docs/ITEM-GAME-HOUSING-EXTRACTION.md. All outputs
remain unverified candidates until compared with the live scene.
"""
from pathlib import Path
import argparse
import hashlib
import json
import math
import re
import sys

UPSTREAM = '1a72288ca3fab3363b99965d5e9782b99cd6803b'
LIMIT = 2048
HEADER = re.compile(r'^(ServerToClient|ClientToServer):\s+(\w+)\b')
BLOCK = re.compile(r'^\[(\d+)\] UpdateType: (\w+)\s*$')
FIELD = re.compile(r'^\[(\d+)\] (.*?): (.*)$')
NUMBER = r'[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?'
TRANSFORMS = {'AttachParentGUID', 'PositionLocalSpace', 'RotationLocalSpace', 'ScaleLocalSpace', 'AttachmentFlags'}


class LayoutError(ValueError):
    pass


def guid(value):
    if value in ('0', '0x0', 'None', 'NONE'):
        return None
    found = re.search(r'(?:Full:\s*)?(0x[0-9A-Fa-f]+)\b', value)
    if not found:
        raise LayoutError('GUID must include the full hexadecimal value')
    number = int(found[1], 16)
    if number.bit_length() > 128:
        raise LayoutError('GUID exceeds 128 bits')
    return f'{number:032X}' if number else None


def scalar(value):
    if not re.fullmatch(NUMBER, value):
        raise LayoutError('invalid finite scalar')
    n = float(value)
    if not math.isfinite(n):
        raise LayoutError('non-finite scalar')
    return n


def vector(value, axes='XYZ'):
    pattern = r'\s+'.join(axis + r':\s*(' + NUMBER + r')' for axis in axes)
    m = re.fullmatch(pattern, value)
    if not m:
        raise LayoutError('invalid vector/quaternion')
    return tuple(scalar(v) for v in m.groups())


def unit(q):
    n = math.sqrt(sum(v*v for v in q))
    if not .99 <= n <= 1.01:
        raise LayoutError('quaternion is not approximately unit length')
    return tuple(v/n for v in q)


def multiply(a, b):
    x,y,z,w = a; X,Y,Z,W = b
    return (w*X+x*W+y*Z-z*Y, w*Y-x*Z+y*W+z*X,
            w*Z+x*Y-y*X+z*W, w*W-x*X-y*Y-z*Z)


def rotate(q, p):
    return multiply(multiply(q, (*p, 0)), (-q[0],-q[1],-q[2],q[3]))[:3]


def euler(q):
    # Rz(yaw) Ry(pitch) Rx(roll), matching model-scene-tools.lua, radians.
    x,y,z,w = q
    r00 = 1-2*(y*y+z*z); r10 = 2*(x*y+w*z); r20 = 2*(x*z-w*y)
    r21 = 2*(y*z+w*x); r22 = 1-2*(x*x+y*y)
    pitch = math.asin(max(-1, min(1, -r20)))
    if abs(math.cos(pitch)) < 1e-7:
        return (0, pitch, math.atan2(-2*(x*y-w*z), 1-2*(x*x+z*z)))
    return (math.atan2(r21, r22), pitch, math.atan2(r10, r00))


def parse(text):
    records = {}; errors = []; packets = 0; moves = 0; direction = opcode = ''
    current = None; map_id = None; packet_number = 0; dirty = set(); destroyed = set()

    def finish():
        nonlocal current
        if current is None:
            return
        record = current; current = None
        if record['type'] == 'Values':
            if record.get('guid'):
                dirty.add(record['guid'])
            else:
                errors.append('update block without readable Object Guid')
            return
        if not record['type'].startswith('CreateObject'):
            errors.append('unsupported object update type: '+record['type']); return
        if not record['housing']:
            return
        key = record.get('guid')
        if not key:
            errors.append('housing object missing Object Guid'); return
        if key not in records and len(records) >= LIMIT:
            raise LayoutError('more than 2048 housing objects')
        records[key] = record; dirty.discard(key); destroyed.discard(key)

    for line_no, raw in enumerate(text.splitlines(), 1):
        line = raw.strip(); header = HEADER.match(line)
        if header:
            finish(); direction, opcode = header.groups(); packet_number += 1; map_id = None
            if direction == 'ServerToClient' and opcode == 'SMSG_UPDATE_OBJECT': packets += 1
            if opcode in ('CMSG_HOUSING_DECOR_MOVE','CMSG_HOUSING_DECOR_PLACE'): moves += 1
            continue
        if direction != 'ServerToClient' or opcode != 'SMSG_UPDATE_OBJECT':
            continue
        if re.search(r'Exception|not fully read|Error|Unable to parse', line, re.I):
            errors.append(f'WPP parse error at line {line_no}'); continue
        if line.startswith('MapID:'):
            value = line.partition(':')[2].strip()
            m = re.fullmatch(r'.*\((\d+)\)|([0-9]+)', value)
            if not m: errors.append(f'unknown MapID format at line {line_no}')
            else: map_id = int(m[1] or m[2])
            continue
        if line.startswith('(Destroyed)') and 'ObjectGUID:' in line:
            try: destroyed.add(guid(line.split('ObjectGUID:',1)[1].strip()))
            except LayoutError as e: errors.append(f'line {line_no}: {e}')
            continue
        if line.startswith('(OutOfRange)') and 'ObjectGUID:' in line:
            # Losing visibility is not deletion; retain the last full snapshot.
            continue
        block = BLOCK.match(line)
        if block:
            finish(); current = dict(index=block[1], type=block[2], fields={}, housing=False,
                                     mapID=map_id, packet=packet_number, line=line_no, issues=[])
            continue
        m = FIELD.match(line)
        if not m or current is None or m[1] != current['index']:
            continue
        key, value = m[2], m[3]
        if 'EntityFragmentID' in key and re.search(r'F(?:Housing|MeshObject|MirroredPosition)', value):
            current['housing'] = True
        if key == 'Object Guid':
            try: current['guid'] = guid(value)
            except LayoutError as e: current['issues'].append(str(e))
            continue
        # Restrict paths: nested pet/door data must never overwrite object transforms.
        if key.startswith('(PositionData) ') and key[15:] in TRANSFORMS:
            key = key[15:]
        if key not in TRANSFORMS | {'FileDataID','IsWMO','IsRoom','DecorGUID','RoomGUID','HouseGUID'}:
            continue
        fields = current['fields']
        if key in fields and fields[key] != value:
            current['issues'].append('conflicting '+key)
        fields[key] = value
    finish()
    for key in destroyed: records.pop(key, None)
    for key in dirty:
        if key in records: records[key]['issues'].append('incremental update after snapshot; fresh complete snapshot required')
    return records, dict(updatePackets=packets, ignoredMoveRequests=moves, errors=errors)


def convert(text, client_build, evidence_kind='unverified-capture', origin=None):
    if evidence_kind not in ('unverified-capture','synthetic-fixture'):
        raise LayoutError('invalid evidence kind')
    if not isinstance(client_build, int) or client_build <= 0:
        raise LayoutError('client build is required')
    records, stats = parse(text)
    report = dict(format='trp3-housing-extraction-report/1', upstreamCommit=UPSTREAM,
                  clientBuild=client_build, evidenceKind=evidence_kind, inputSha256=hashlib.sha256(text.encode()).hexdigest(),
                  completeHouse=False, liveVerified=False, objects=[], **stats)
    errors = report['errors']
    if not records: errors.append('no complete housing create-object records; share codes/manifests/move requests alone are insufficient')
    maps = {r['mapID'] for r in records.values()}
    if None in maps or len(maps) != 1: errors.append('one explicit map is required; split multi-map captures first')
    if client_build < 69214 or client_build >= 70340:
        errors.append('prototype field adapter is limited to 12.1.0 builds 69214..70339')
    aliases = {key:key for key in records}
    for key, r in records.items():
        try:
            alias = guid(r['fields'].get('DecorGUID','0'))
            if alias:
                if alias in aliases and aliases[alias] != key: raise LayoutError('ambiguous DecorGUID mapping')
                aliases[alias] = key
        except LayoutError as e: r['issues'].append(str(e))
    local = {}; models = []
    for key, r in records.items():
        f = r['fields']; row = dict(objectGUID=key, packet=r['packet'], line=r['line'], issues=r['issues'], fields=f)
        report['objects'].append(row)
        try:
            missing = TRANSFORMS - f.keys()
            if missing: raise LayoutError('missing '+', '.join(sorted(missing)))
            if scalar(f['AttachmentFlags']) != 0: raise LayoutError('nonzero attachment flags are not calibrated')
            pos = vector(f['PositionLocalSpace']); rot = unit(vector(f['RotationLocalSpace'],'XYZW')); scale = scalar(f['ScaleLocalSpace'])
            if not .00001 < scale <= 10000: raise LayoutError('invalid local scale')
            parent = guid(f['AttachParentGUID'])
            if parent and parent not in aliases: raise LayoutError('missing parent '+parent)
            local[key] = (pos,rot,scale,aliases.get(parent))
            if 'FileDataID' not in f: raise LayoutError('missing model FileDataID; catalog IDs are not substitutes')
            file_id = scalar(f['FileDataID'])
            if file_id != int(file_id) or not 0 < file_id <= 2147483647: raise LayoutError('invalid FileDataID')
            if f.get('IsWMO') != 'False': raise LayoutError('WMO or unknown model kind is not supported by this prototype')
        except LayoutError as e: row['issues'].append(str(e))
        errors.extend(f'{key}: {issue}' for issue in row['issues'])
    resolved = {}; visiting = set()

    def world(key, depth=0):
        if key in resolved: return resolved[key]
        if key in visiting or depth > 64: raise LayoutError('cyclic/deep attachment hierarchy')
        visiting.add(key); p,q,s,parent = local[key]
        if parent:
            P,Q,S = world(parent,depth+1)
            d = rotate(Q,tuple(v*S for v in p)); p=tuple(P[i]+d[i] for i in range(3))
            q=unit(multiply(Q,q)); s*=S
        if not all(math.isfinite(v) for v in (*p,*q,s)):
            raise LayoutError('non-finite composed transform')
        visiting.remove(key); resolved[key]=(p,q,s); return resolved[key]

    if not errors:
        try:
            for key in records: world(key)
            # One common translation preserves all relationships; never scale/pack to fit.
            offset = tuple(origin) if origin is not None else (0,0,0)
            if len(offset) != 3 or not all(math.isfinite(x) for x in offset): raise LayoutError('invalid origin')
            report['origin']=list(offset)
            for key, r in records.items():
                p,q,s=resolved[key]; p=tuple(p[i]-offset[i] for i in range(3)); angles=euler(q)
                if any(not math.isfinite(v) or abs(v)>1000 for v in p): raise LayoutError('positions exceed editor range; provide one explicit common --origin')
                if not .01 <= s <= 100: raise LayoutError('world scale exceeds editor range')
                f=r['fields']; models.append(dict(id='layout_'+hashlib.sha256(key.encode()).hexdigest()[:24],name='提取模型 '+f['FileDataID'],
                    source=dict(kind='fileID',id=int(scalar(f['FileDataID']))), position=dict(zip('xyz',p)),rotation=dict(zip('xyz',angles)),
                    scale=s,animation=0,poseTime=0,equipment=[]))
        except (LayoutError, KeyError) as e: errors.append(str(e))
    report['status']='blocked' if errors else 'candidate'
    report['modelCount']=len(models) if not errors else 0
    report['limitations']=['Not proof of complete-house coverage.', 'Quaternion/native-model axis calibration requires live comparison.',
                           'Only static M2 create snapshots with zero attachment flags; no WMO rooms, dyes, lights, pets or incremental updates.']
    if errors: return None, report
    points=[m['position'] for m in models]
    center=tuple(sum(p[k] for p in points)/len(points) for k in 'xyz')
    radius=max(2,max(math.dist(tuple(p[k] for k in 'xyz'),center) for p in points))
    distance=min(8000,max(10,radius*3)); yaw=.65; pitch=-.42
    scene=dict(schema=1,title='模拟布局验证' if evidence_kind=='synthetic-fixture' else '待实机核对的提取布局',width=800,height=500,
        camera=dict(x=center[0]-math.cos(yaw)*math.cos(pitch)*distance,y=center[1]-math.sin(yaw)*math.cos(pitch)*distance,
                    z=center[2]-math.sin(pitch)*distance,yaw=yaw,pitch=pitch,roll=0,fov=.65),
        background=dict(color=[.23,.23,.23],fileID=0),filter=dict(tint=[1,1,1],exposure=1,desaturation=0),models=models)
    document=dict(format='trp3-housing-layout/1',evidenceKind=evidence_kind,completeHouse=False,scene=scene)
    if len(json.dumps(document,ensure_ascii=False).encode())>1048576:
        report['status']='blocked';errors.append('layout exceeds 1 MiB');return None,report
    return document,report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input',type=Path,help='WPP parsed text (not raw .pkt/.bin)')
    parser.add_argument('--output-dir',type=Path,required=True,help='New/empty directory; never overwrite an older candidate')
    parser.add_argument('--client-build',type=int,required=True)
    parser.add_argument('--evidence-kind',choices=['unverified-capture','synthetic-fixture'],default='unverified-capture')
    parser.add_argument('--origin',type=float,nargs=3)
    args=parser.parse_args()
    try:
        if args.input.suffix.lower() in ('.pkt','.bin'): raise LayoutError('Run the matching WPP parser first; this tool reads its text output.')
        if args.input.stat().st_size>64*1024*1024: raise LayoutError('input exceeds 64 MiB; select a bounded capture interval')
        if args.output_dir.exists() and any(args.output_dir.iterdir()): raise LayoutError('output directory must be empty')
        document,report=convert(args.input.read_text('utf-8-sig'),args.client_build,args.evidence_kind,args.origin)
        args.output_dir.mkdir(parents=True,exist_ok=True)
        (args.output_dir/'report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        if document:
            (args.output_dir/'layout.json').write_text(json.dumps(document,ensure_ascii=False,separators=(',',':'))+'\n',encoding='utf-8')
        print(json.dumps(dict(status=report['status'],models=report['modelCount'],errors=report['errors'],liveVerified=False),ensure_ascii=False))
        return 0 if document else 2
    except (OSError, UnicodeError, LayoutError) as e:
        print(str(e),file=sys.stderr); return 2


if __name__=='__main__':
    sys.exit(main())
