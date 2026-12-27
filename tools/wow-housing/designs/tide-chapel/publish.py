"""Combine the native planning bundle with camera views. Contains no raw meshes."""
import base64
import csv
import io
import json
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

HOME = Path(__file__).resolve().parent
WORK = HOME.parents[3] / ".test-output" / "house-ref"
views=[
    ("nave","祷告长廊","深色靠背长椅分列中轴两侧，左右各五排，全部朝向海窗前的讲坛。"),
    ("threshold","推门入堂","双扉向内打开约 63°。中间的冷灰长砖对缝铺设，两侧错缝。"),
    ("pulpit","主教讲坛","五级石阶接上高台，台面约高 1.48。主教站在经书后方，烛光只留在台上。"),
    ("west","西侧静祷室","从横廊向左，低长椅朝向静水盆，三扇高窗提供漫射光。"),
    ("east","东侧司祭室","从横廊向右，书柜、桌椅和衣柜供布道前整装与备经。"),
    ("loft","观礼廊回望","讲台左右各有两段梯道，中段接一块平台，上至约 3.94 高的观礼廊。"),
    ("pool","深渊池","绕过讲台才看见池心。把暮色留在水下，让水面反射窗外的海天线。"),
    ("plan","全堂平面","下方为入口。点图上的位置可切换视角。左右两条上行廊均在主殿内部。"),
    ("axon","剖轴测","移去外墙与顶盖，查看高台、水池、两条上行廊及两侧小室的关系。")
]

def uri(path):
    return "data:image/png;base64,"+base64.b64encode(path.read_bytes()).decode("ascii")

with ZipFile(WORK/"chapel-core.zip") as z:
    parts={k:z.read(k) for k in z.namelist()}
data=json.loads(parts["plan.json"])
renders=[dict(key=k,title=t,caption=h,src=uri(HOME/(k+'.png'))) for k,t,h in views]
doc=parts["复刻图.html"].decode()
header='<a class="return-views" href="#views">礼拜堂图册</a>'
doc=doc.replace('<span class="subhead">复刻蓝图</span>',header)
doc=doc.replace('<title>家宅手记 · 复刻蓝图</title>','<title>静潮礼拜堂 · 图册与复刻蓝图</title>')
doc=doc.replace('<header><div class="bar">',(HOME/'views.html').read_text('utf8')+'\n<header><div class="bar">')
doc=doc.replace('openRoom(0);\n</script>','openRoom(0);\n</script>\n<script>\n'+
                (HOME/'views.js').read_text("utf8").replace("/*VIEWS*/",json.dumps(renders,ensure_ascii=False))+
                '\n</script>')
assert '/*VIEWS*/' not in doc and 'const photographs=' in doc
parts["复刻图.html"]=doc.encode()
(HOME/"TideChapel.html").write_text(doc,encoding="utf8",newline="\n")
(HOME/"items.csv").write_bytes(parts["家具清单.csv"])
(HOME/"layout.json").write_bytes(parts["plan.json"])
table=list(csv.reader(io.StringIO(parts["摆放步骤.csv"].decode("utf-8-sig"))))
out=io.StringIO(newline="")
writer=csv.writer(out)
writer.writerow(["施工分区",*table[0]])
for zone,line in zip(data["areas"],table[1:],strict=True):
    writer.writerow([zone,*line])
parts["分区施工表.csv"]=out.getvalue().encode("utf-8-sig")
parts["设计说明.md"]=(HOME/'README.md').read_bytes()
with ZipFile(HOME/"TideChapel.wowplan.zip","w",ZIP_DEFLATED,compresslevel=5) as z:
    for name,content in parts.items():z.writestr(name,content)
print("Package",len(parts),"files",len(data["objects"]),"pieces",len(renders),"views")
