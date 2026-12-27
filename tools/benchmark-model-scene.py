"""Native-call and actor-scan counts in the real Lua engine with a WoW API double.

This measures avoided work, not client FPS or GPU cost. --engine-dir can point
to a saved directory containing model-scene.lua and model-scene-tools.lua.
"""
from pathlib import Path
import argparse
import hashlib
import importlib.util
import json

ROOT = Path(__file__).resolve().parents[1]


def measure(engine_dir):
    spec = importlib.util.spec_from_file_location('studio_checks', ROOT / 'examples/blender-studio/tests/test_studio.py')
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    h = module.StudioTests()
    h.setUp()
    hashes = {}
    for name in ('model-scene-tools', 'model-scene'):
        source = (engine_dir / f'{name}.lua').read_text('utf-8')
        hashes[name] = hashlib.sha256(source.encode()).hexdigest()
        h.lua.execute(source)(h.E, h.lua.globals())
    h.start('''return function(ctx)return {onStart=function()
local models={}
for i=1,32 do models[i]={id="model_"..i,name="Model "..i,source={kind="creatureDisplayID",id=28449},
 position={x=0,y=i,z=0},rotation={x=0,y=0,z=0},scale=1,animation=0,poseTime=0,equipment={}}end
local scene=ctx.modelScene.create();scene.setInteractive(true)
assert(scene.setDocument({schema=1,title="Benchmark",width=800,height=500,
 camera={x=-80,y=0,z=20,yaw=0,pitch=-.2,roll=0,fov=.65},
 background={color={.12,.16,.20},fileID=0},filter={tint={1,1,1},exposure=1,desaturation=0},models=models}))
end}end''')
    h.advance(.2)
    result = h.lua.execute('''
local stage=session.modelScene;assert(stage.status().ready==32)
local calls={};local originals={};local Frame=getmetatable(stage.frame)
for _,name in ipairs({"SetColorTexture","SetLightAmbientColor","SetDesaturation","SetPaused","SetSize","SetModelByCreatureDisplayID"})do
 local key=name;originals[key]=Frame[key];calls[key]=0
 Frame[key]=function(...)calls[key]=calls[key]+1;return originals[key](...)end
end
local doc=E.util.copy(stage.document)
for i=1,20 do doc.title="Rename "..i;assert(stage.setDocument(doc));stage.setViewport(stage.viewport);stage.setInteractive(true)end
local pairsOriginal=pairs;local visits=0
pairs=function(t)
 local iterator,state,key=pairsOriginal(t)
 if t~=stage.actors then return iterator,state,key end
 return function(s,k)local nextKey,value=iterator(s,k);if nextKey~=nil then visits=visits+1 end;return nextKey,value end,state,key
end
for i=1,120 do stage.updateResources()end
pairs=pairsOriginal
for name,fn in pairs(originals)do Frame[name]=fn end
return E.JSON.encode({nativeCalls=calls,idleActorVisits=visits,models=32,documentEdits=20,idleFrames=120})
''')
    h.lua.execute('session.stop("benchmark",{save=false})')
    return dict(moduleHashes=hashes, **json.loads(result))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine-dir', type=Path, default=ROOT / 'framework/item-game')
    args = parser.parse_args()
    print(json.dumps(dict(environment='Lua 5.1 / WoW API double; not client FPS or GPU timing', **measure(args.engine_dir.resolve())), indent=2))
