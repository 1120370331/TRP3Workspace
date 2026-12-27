"""Reduce pinned RoomComponent tables to the housing fittings used in this plan."""
import csv,json,sys
from pathlib import Path
root=Path(__file__).resolve().parents[2]
cache=Path(sys.argv[1])
build="12.1.5.70961"
def rows(name):
    with (cache/(build+name+"zhCN")).open(encoding="utf-8-sig") as file:
        return list(csv.DictReader(file))
options={int(r["ID"]):r for r in rows("RoomComponentOption")}
rooms={int(r['ID']):int(r['RoomWmoDataID']) for r in rows('HouseRoom')}
styles={
    "main":(12,{36:343,37:371,39:371,40:364}),
    "entry":(46,{206:366}),
    "west":(1,{27:351,29:373,64:365}),
    "east":(1,{27:351,26:373,64:365}),
    "stairsL":(10,{52:342,56:432}),
    "stairsR":(50,{219:342,218:825}),
    "upper":(7,{}),
}
# Component 3 uses an ordinary central opening; the upper chamber faces north.
north=next(r for r in rows("RoomComponent") if int(r["RoomWmoDataID"])==rooms[7]
           and float(r['OffsetPos_1'])>5 and int(r["Type"])==1)
styles['upper'][1][int(north['ID'])]=366
defs={3:329,4:314,5:345,6:352,7:323,8:355,12:327,13:315,14:354,
      20:324,25:338,26:436,27:437,43:313,44:347,46:325}
frames={371:741,373:743,343:740,351:742,366:738,342:744}
surfaces={int(r['ID']):[r['Name_lang'],int(r['TextureFileDataID'])] for r in rows("RoomComponentTexture") if int(r['ID']) in (3,24,61)}
def components(rid,overrides,up=False):
    out=[]
    for r in rows("RoomComponent"):
        if int(r["RoomWmoDataID"])!=rooms[rid]:continue
        cid,fil,typ=map(int,(r["ID"],r["MeshStyleFilterID"],r["Type"]))
        if up and fil!=6:continue
        opt=overrides.get(cid,defs.get(fil))
        assert opt and int(options[opt]["MeshStyleFilterID"])==fil,(rid,cid,fil,opt)
        if opt in frames:assert r["ConnectionType"]=="1",cid
        pos=[round(float(r['OffsetPos_'+str(i)]),3) for i in range(3)]
        if up:pos[2]+=12
        if typ==3 and rid in (10,50):pos[2]=19
        for oid in [opt]+([frames[opt]] if opt in frames else []):
            model=int(options[oid]["ModelFileDataID"])
            assert model>0
            role="door" if oid!=opt else "pier" if fil==46 else {1:"wall",2:"floor",3:"ceiling",4:"stairs"}[typ]
            out.append(dict(role=role,option=oid,component=cid,file=model,pos=pos,yaw=round(float(r['OffsetRot_2']))))
    return out
kits={}
for style,(rid,overrides) in styles.items():
    parts=components(rid,overrides)
    # Express the rotated main hall in an entry-aligned frame (+Y toward the lectern).
    if rid==12:
        for p in parts:
            x,y,z=p['pos']
            p['pos']=[-y,x,z]
            p['yaw']+=90
    if rid in (10,50):
        # StartToEnd includes the intermediate decks. Add the top landing's standard wall segments.
        parts+=components(1,{26:351},True)
    kits[style]=dict(room=rid,parts=parts)
catalog=json.loads((root/'wow_housing/catalog.json').read_bytes())
allowed={int(r['ID']) for r in rows('HouseDecor') if int(r['Flags'])&2 and not int(r['Flags']) & (64|128)}
assert all(k in allowed for k in (859,11383,15756))
out=dict(build=build,surfaces=surfaces,kits=kits)
(root/'wow_housing/room_kits.json').write_text(json.dumps(out,ensure_ascii=False,indent=1)+"\n",'utf8')
print({k:len(v['parts']) for k,v in kits.items()})
