"""Compare indexed/unindexed spatial queries on the same Lua scene. Not WoW FPS."""
from pathlib import Path
import sys,json,hashlib,statistics
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.local-tools/python'))
from lupa.lua51 import LuaRuntime
results={}
for enabled in [False,True]:
    lua=LuaRuntime(unpack_returned_tuples=True);lua.execute('E={}')
    for name in ['core','math3d','spatial3d','world3d','scene3d']:
        lua.execute((ROOT/f'framework/item-game/{name}.lua').read_text('utf-8'))(lua.globals().E,lua.globals())
    lua.execute('''
M=E.math3d;s=E.newScene3D({maxNodes=512,maxFaces=4096})
for i=1,400 do s.create("box"..i,{mesh=E.boxMesh(),position=M.vec((i-1)%20*5,0,math.floor((i-1)/20)*5),collider=true})end
s.worldPoint("box1",M.vec())
function probe(i)
 local x,z=(i%18)*5,(math.floor(i/18)%18)*5
 local b={min=M.vec(x-2,-.2,z-.2),max=M.vec(x-1,.2,z+.2)}
 local start=os.clock();local h=s.sweepAABB(b,M.vec(4,0,0));local ms=(os.clock()-start)*1000
 return ms,h and h.id or "",s.stats().scene3DQueryCandidates or s.stats().scene3DNodes
end
''')
    if enabled:lua.execute('s.setSpatialIndex(4);s.worldPoint("box1",M.vec())')
    samples=[];ids=[];counts=[]
    for i in range(600):
        ms,hit,count=lua.globals().probe(i);ids.append(hit)
        if i>=20:samples.append(ms);counts.append(count)
    results['indexed' if enabled else 'fullScan']={'meanMs':statistics.mean(samples),'p95Ms':sorted(samples)[int(len(samples)*.95)],
        'meanCandidates':statistics.mean(counts),'resultHash':hashlib.sha256('|'.join(ids).encode()).hexdigest()}
assert results['indexed']['resultHash']==results['fullScan']['resultHash']
print(json.dumps({'environment':'Lua 5.1 mock-free geometry benchmark; not WoW FPS','nodes':400,'queries':600,'warmupQueries':20,'sameResults':True,
 'sourceHashes':{n:hashlib.sha256((ROOT/f'framework/item-game/{n}.lua').read_text('utf-8').encode()).hexdigest() for n in ['scene3d','spatial3d','world3d']},'results':results},indent=2))
