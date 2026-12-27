"""Lossless visual roundtrips and adversarial bounded decoder checks, Lua 5.1."""
from pathlib import Path
import json
import math
import random
import sys
import unittest

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.local-tools/python'))
from lupa.lua51 import LuaRuntime

def scene(count=1, equipment=False):
    models=[]
    for i in range(count):
        models.append(dict(id=f'editor_{i}',name='人物或布景',source=dict(kind='creatureDisplayID',id=28449+(i%2 if equipment else 0)),
            position=dict(x=i%8/3,y=(i//8)*.25,z=0),rotation=dict(x=0,y=0,z=math.pi/7 if i%2 else 0),scale=.01 if i==0 else 1,
            animation=0,poseTime=.125,equipment=[dict(slot=s,appearanceID=12345+s,secondaryAppearanceID=0,illusionID=0) for s in range(1,20)] if equipment else []))
    return dict(schema=1,title='画面 · 世界',width=800,height=500,camera=dict(x=-8.123456789012345,y=-2,z=3,yaw=.65,pitch=-.42,roll=0,fov=.65),
                background=dict(color=[.12,.16,.20],fileID=0),filter=dict(tint=[1,1,1],exposure=1,desaturation=0),models=models)

def runtime():
    lua=LuaRuntime(unpack_returned_tuples=True);lua.execute('E={}')
    for name in ['core','scene-document','snapshot-codec','snapshot-pack']:
        lua.execute((ROOT/f'framework/item-game/{name}.lua').read_text('utf-8'))(lua.globals().E,lua.globals())
    return lua

class SnapshotCodecTests(unittest.TestCase):
    def setUp(self):
        self.lua=runtime();self.E=self.lua.globals().E

    def roundtrip(self, data):
        original=self.E.JSON.decode(json.dumps(data,ensure_ascii=False), self.E.SCENE_DATA_LIMIT)
        encoded,stats=self.E.snapshotCodec.encode(original)
        self.assertIsInstance(encoded,str)
        decoded=self.E.snapshotCodec.decode(encoded)
        self.assertFalse(isinstance(decoded,tuple),str(decoded))
        expected=json.loads(json.dumps(data))
        for i,m in enumerate(expected['models'],1):m['id']=f'photo_{i}';m['name']=''
        actual=json.loads(self.E.JSON.encode(decoded))
        if not expected['models']:expected['models']={}
        for m in expected['models'] if isinstance(expected['models'],list) else []:
            if not m['equipment']:m['equipment']={}
        self.assertEqual(actual,expected)
        self.assertLess(len(encoded),stats.jsonBytes)
        self.assertEqual(self.E.snapshotCodec.encode(original)[0],encoded)
        return encoded,stats

    def test_lossless_floats_including_subnormals_and_shared_prototypes(self):
        for number in [0,.1,-.2,math.pi,1/3,1e-200,math.ulp(0.0),-math.ulp(0.0),999.9999999999999]:
            data=scene();data['models'][0]['position']['x']=number
            data['models'][0]['scale']=.010000000000000002
            self.roundtrip(data)
        self.roundtrip(scene(32,True));self.roundtrip(scene(0))

    def test_tampering_truncation_and_unknown_versions_are_rejected(self):
        payload,_=self.roundtrip(scene(32,True))
        bad=[payload[:i] for i in [0,1,2,3,4,len(payload)//2,len(payload)-1]]
        mid=len(payload)//2;bad += [payload[:mid]+('a' if payload[mid]!='a' else 'b')+payload[mid+1:], 'S9z'+payload[3:],payload+'!!!!','S2r'+'a'*81001]
        for text in bad:
            result=self.E.snapshotCodec.decode(text)
            self.assertIsInstance(result,tuple);self.assertIsNone(result[0])
        rng=random.Random(421)
        for _ in range(100):
            text='S2z'+''.join(rng.choice('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()') for _ in range(rng.randrange(3,100)))
            result=self.E.snapshotCodec.decode(text)
            self.assertIsInstance(result,tuple);self.assertIsNone(result[0])

    def test_visual_identical_editor_metadata_deduplicates(self):
        a=scene(4);b=json.loads(json.dumps(a))
        for i,m in enumerate(b['models']):m['id']=f'renamed_{i}';m['name']='不同编辑名称'
        self.assertEqual(self.roundtrip(a)[0],self.roundtrip(b)[0])

    def test_2048_unique_models_roundtrip_and_2049_is_rejected(self):
        data=scene(2048)
        for i,model in enumerate(data['models']):model['source']={'kind':'fileID','id':700000+i}
        self.roundtrip(data)
        self.assertIsNone(self.E.validateSceneDocument(self.E.JSON.decode(json.dumps(scene(2049)), self.E.SCENE_DATA_LIMIT))[0])

if __name__=='__main__':unittest.main(verbosity=2)
