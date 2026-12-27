"""Produce one offline guide. Only retail rooms and catalog pieces are illustrated."""
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
import csv,io,json,base64
from residence import design,STEPS,BASE_COUNT
here=Path(__file__).resolve().parent
refit={}
p,zones=design(refit)
src=here.parents[3]/'.test-output/house-ref/retail-core.zip'
with ZipFile(src) as f:parts={n:f.read(n) for n in f.namelist()}
data=json.loads(parts['plan.json'])
assert len(data['rooms'])==len(p['rooms']) and data['links']==p['links']
for a,b in zip(data['rooms'],p['rooms']):
    assert dict(a,rot=b['rot'])==b and max(abs(x-y)for x,y in zip(a['rot'],b['rot']))<.0001
assert len(data['objects'])==len(p['objects'])
for a,b in zip(data['objects'],p['objects']):
    assert a['id']==b['id'] and a['room']==b['room'] and a['dyes']==b['dyes']
    assert max(abs(a['pos'][i]-b['pos'][i]) for i in range(3))<.0001
to=io.StringIO(newline="")
writer=csv.writer(to)
table=list(csv.reader(io.StringIO(parts["摆放步骤.csv"].decode("utf-8-sig"))))
writer.writerow(["分区",*table[0]])
for zone,fields in zip(zones,table[1:],strict=True):writer.writerow([zone,*fields])
parts["分区施工表.csv"]=to.getvalue().encode("utf-8-sig")
for src,dest in [('rooms.csv','原生房型顺序.csv'),('decor.csv','室内家具核验.csv'),('README.md','游戏内施工说明.md')]:
    parts[dest]=(here/src).read_bytes()
for filename,label,count in [("Additions","仅增补",len(zones)-BASE_COUNT),("Replacements","仅替换",15),
                             ("Tidesages","仅海贤改装",len(refit)),("Tidesages-Base","仅海贤基础改装",sum(n<=BASE_COUNT for n in refit))]:
    with ZipFile(here/f"Stilltide-{filename}.zip") as changes:
        assert changes.read(f"WHP1-{label}摆放.txt").decode().count(";")==count
        for name in changes.namelist():
            parts[label+"/"+name]=changes.read(name)

def photo(name):
    return 'data:image/png;base64,'+base64.b64encode((here/('wow_'+name+'.png')).read_bytes()).decode()
views=[("gallery","海贤主殿",0),("before","基础俯视",0),("after","增补后俯视",0),
       ("remembrance","海员追思廊",0),("hearth","守夜炉",0),("oratory","海玻璃占卜台",2),("voyage","航海日志",3),
       ("choir","两翼唱诗席",0),("bell","高廊船钟",0),("transept","高台侧廊",0),("archive","司祭誊写桌",3),
       ("prayer","从入口看主殿",0),("aisle","祷告长廊",0),("rostrum","主教布道台",0),("basin","高台后的深渊池",0),
       ("rear","回望长椅",0),("side","西侧静祷室",2),("vestry","东侧司祭室",3),("stairs","西侧左楼梯间",4),
       ("upper","二楼经卷室",7),("foyer","原宅入口",1)]
gallery=[dict(id=k,img=photo(k),label=label,room=i) for k,label,i in views]
extra="""
<style>
#manual{margin:20px 0;display:flex;gap:16px;flex-wrap:wrap;align-items:center;justify-content:space-between;padding:14px 20px;background:#e1e7e7;border:1px solid #b0c0c4;border-radius:7px}
#manual code{padding:4px 9px;background:#233e4a;color:#eff7fc;border-radius:4px;font-size:15px}
#manual a{text-decoration:none;color:#204956;font-weight:bold}
#manual .primary{background:#244f5e}
.collecting #manual{display:none}
#construction{width:1120px;max-width:96vw;text-align:left;background:#f6f7f5;color:#1d3441}
#construction h2{font-size:22px;margin:4px 0 14px}
#construction .split{display:grid;grid-template-columns:minmax(0,1.85fr) minmax(285px,1fr);gap:19px}
#construction img{width:100%;display:block;border-radius:5px;aspect-ratio:1.6;object-fit:contain;background:#162330}
#construction p,#construction small{font-size:13px;line-height:1.65;text-align:left}
#buildSequence button{display:block;text-align:left;width:100%;padding:7px 11px;margin-bottom:5px;background:white;border:1px solid #d8dfdf}
#buildSequence button:hover{background:#e6ecee}
#buildSequence small{display:block}
#photos{display:flex;gap:4px;flex-wrap:wrap;padding-top:10px}
#photos button{font-size:13px;padding:5px 8px}
#photos button[data-plan]{border:1px solid #82a4ae}
#photos button[aria-pressed=true]{background:#234a56;color:white}
#construction #viewNote{color:#183f4d;background:#e3ecee;border-left:3px solid #547e8a;margin:10px 0;padding:7px 11px}
#construction h3{font-size:15px;margin:0 0 10px}
#construction .close{float:right;border:1px solid #c8d7df}
@media(max-width:900px){#construction .split{display:block}}
@media print{#manual,#construction{display:none}}
</style>
<div id="manual">
 <div><b>海贤教团 · 静潮礼拜堂</b>　游戏内输入 <code>/wplan chapel</code> 选择房型和施工分区</div>
 <button id="showChanges">对比增补前后</button>
 <button class="primary" id="showRooms">房型顺序与住宅预览</button>
</div>
<dialog id="construction">
<button class="close" onclick="this.parentElement.close()">关闭 ×</button>
<h2>海贤教团 · 静潮礼拜堂</h2>
<div class="split">
<div>
<img id="nativeView" alt="原生房间和目录家具预览">
<div id="photos"></div>
<p id="viewNote" aria-live="polite"></p>
<button class="primary" id="toRoom">查看这间房的家具</button>
<p>预览使用正式服 12.1.5 客户端模型与原始纹理。实际染色、照明和特效以游戏内为准。</p>
</div><div>
<h3>施工顺序 · 点选房间查看清单</h3>
<div id="buildSequence"></div>
<p>已搭完无旗版的 418 件家具，可在 <b>/wplan chapel</b> 选择「海贤改装 84 件」。先按改装表收起旧家具，其余 334 件不动。</p>
<p>主殿和两间侧室用拱顶、石板地面和粗犷岩石墙。高台旁短梯通往观礼台，侧室北门的楼梯间通往二楼。</p>
</div>
</div>
</dialog>
"""
script="""
(()=>{
  const images=/*PHOTOS*/, order=/*STEPS*/;
  const dlg=$("construction");
  const notes={
    gallery:"祷告长廊上方悬着船索吊灯。顺着石板中轴望去，海贤图腾守在台阶两侧，讲坛背后是蓝玻璃海窗与普罗德摩尔锚。",
    before:"海贤版前 296 件。对照「增补后俯视」，看高台两翼、长椅外侧和两间侧室的变化。",
    after:"海贤版共 418 件。高台两翼设阶梯唱诗席，长椅外侧设追思廊。西室占卜，东室誊录，两边的北门均能上楼。",
    choir:"每翼四张银色达拉然长椅，前排中央留出登上后排的走道。谱架与两盏海玻璃灯柱标出唱诗区。",
    remembrance:"石座朝向摆放瓶中船的船壳桌。沿两侧追思廊走到尽头，海贤壁炉前的青铜灯为失航者长明。",
    hearth:"两座守夜炉分立主殿南墙两端。炉楣的触须与讲台前的海贤图腾相呼应。",
    oratory:"提拉加德纹章下，海玻璃小球安放在漩涡仪式底座上。两组占卜台之间留出通往西楼梯的走道。",
    voyage:"东侧司祭室的船壳桌上摆着航海卷轴和瓶中船。跨过隔墙，后方是海贤书柜和誊写席。",
    archive:"藏书柜前各设一张誊写桌，摊开的书和灯笼都放在桌上，中央通往东楼梯间。",
    bell:"上观礼台后，沿高廊可以走到船钟前，回身俯瞰主殿。",
    basin:"池沿两侧增设守夜席。由主教讲台绕行至此，深渊效果由冥想池与横置的渊门组合而成。"
  };
  let photo=0;
  function visit(i){
    dlg.close();openRoom(i);changeTab("gallery");
    if(location.hash==="#collection")location.hash="blueprint";
  }
  function show(i){
    photo=i;
    $("nativeView").src=images[i].img;
    $("nativeView").alt=images[i].label;
    const id=images[i].id;
    $("viewNote").textContent=notes[id]||"冷灰石板中轴通向主教讲台，深渊池藏在台后。点击「基础俯视」和「增补后俯视」可以对照两版布局。";
    $("toRoom").textContent=id==="before"||id==="after"?"查看新版主殿清单":"查看这间房的家具";
    [...$("photos").children].forEach((b,k)=>b.setAttribute("aria-pressed",k===i));
  }
  images.forEach((v,i)=>{
    const b=button(v.label,()=>show(i));
    if(v.id==="before"||v.id==="after")b.dataset.plan=v.id;
    $("photos").append(b);
  });
  order.forEach(([room,label,direction,note],i)=>{
    const r=rooms[room],b=button("",()=>visit(room));
    b.append(create("b","",(i+1)+"　"+r.floor+"F · "+label+"　"+r.cost+" 点"),create("small","",r.title+" · "+direction));
    b.title=note;$("buildSequence").append(b);
  });
  $("showRooms").onclick=()=>{show(photo);dlg.showModal();dlg.scrollTop=0};
  $("showChanges").onclick=()=>{photo=images.findIndex(v=>v.id==="after");$("showRooms").click()};
  $("toRoom").onclick=()=>visit(images[photo].room);
  if(location.hash==="#changes")$("showChanges").click();
  else if(!location.hash||location.hash==="#rooms")$("showRooms").click();
})();
"""
html=parts['复刻图.html'].decode()
# Reuse locally recorded stock when upgrading this exact plan in the same browser.
editions=[
    "e5f97012d5756a909050bbafae45d8922bcd202f9a5e709e44595b29de331481", # 0.5.2
    "9ffa29591cd01e59fd365ddee088cb29daa026a707365900fbdf25d97aeffc7f", # 0.5.1
    "5104414f3d32b63ee90dd2c4663baab343c7358abc67e0da1570e86ffc49e75f", # 0.5.0
]
fallback="".join(f'??localStorage.getItem("whp-collection-1/{key}")' for key in editions)
for old,new in [
    ("const last=JSON.parse(localStorage.getItem(key));",
     f'const last=JSON.parse(localStorage.getItem(key){fallback});'),
    ('<select id="placeRange"><option value="room">当前房间</option>',
     '<select id="placeRange"><option value="room">当前房间</option><option value="refit">海贤改装 84 件</option><option value="additions">仅增补 122 件</option>'),
    ('$("placeRange").value==="room"?visible:steps',
     f'$("placeRange").value==="room"?visible:$("placeRange").value==="refit"?{json.dumps(list(refit))}.map(n=>steps[n-1]):$("placeRange").value==="additions"?steps.slice({BASE_COUNT}):steps')
]:
    assert html.count(old)==1,old
    html=html.replace(old,new)
html=html.replace("<main>","<main>"+extra,1).replace("openRoom(0);\n</script>","openRoom(0);\n"+script.replace("/*STEPS*/",json.dumps(STEPS,ensure_ascii=False)).replace("/*PHOTOS*/",json.dumps(gallery,ensure_ascii=False))+"\n</script>")
assert 'const images=[' in html
parts['复刻图.html']=html.encode()
(here/'Stilltide.html').write_bytes(parts['复刻图.html'])
(here/'layout.json').write_bytes(parts['plan.json'])
with ZipFile(here/'Stilltide.wowplan.zip','w',ZIP_DEFLATED,compresslevel=4) as f:
    for k,v in parts.items():f.writestr(k,v)
print(len(parts),len(html),len(gallery))
