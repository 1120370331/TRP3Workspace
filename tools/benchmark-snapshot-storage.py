"""Reproducible snapshot storage sizes; not WoW performance data."""
from pathlib import Path
import copy
import json
import runpy

ROOT=Path(__file__).resolve().parents[1]
fixture=runpy.run_path(str(ROOT/'tests/test_snapshot_codec.py'))
lua=fixture['runtime']();engine=lua.globals().E
template=json.loads((ROOT/'examples/blender-studio/dist/snapshot-reader.json').read_text('utf-8'))
build=json.loads((ROOT/'examples/blender-studio/dist/build-report.json').read_text('utf-8'))
cases=[]
for name,count,equipment in [('single',1,False),('repeated_32',32,False),('equipped_32',32,True)]:
    document=fixture['scene'](count,equipment)
    packed,stats=engine.snapshotCodec.encode(engine.JSON.decode(json.dumps(document,ensure_ascii=False)))
    definition=copy.deepcopy(template['definition'])
    definition['BA']['NA']='三维截图 · '+document['title']
    definition['IN']={'image':dict(TY='DO',MD=dict(MO='NO'),BA=dict(NA='画面数据'),BT=True,PA=[dict(TX=packed)],SC={},LI={},HA=[])}
    cases.append(dict(case=name,models=count,jsonSceneBytes=stats.jsonBytes,binarySceneBytes=stats.binaryBytes,storedSceneBytes=stats.payloadBytes,
        sceneReductionPercent=round((1-stats.payloadBytes/stats.jsonBytes)*100,1),standaloneDefinitionJsonBytes=len(json.dumps(definition,ensure_ascii=False,separators=(',',':')).encode('utf-8'))))
print(json.dumps(dict(candidateSourceHash=build['sourceHash'],readerSourceBytes=template['sourceBytes'],
    note='Scene payload sizes exclude the reader. Root-definition JSON sizes include reader and scene, but exclude outer TRP3 database tables and per-instance receipts. Visual numbers are lossless; editor IDs/names are omitted.',cases=cases),ensure_ascii=False,indent=2))
