"""Light, water and static camera studies. These are local Blender scene elements."""
import math,random
import bpy
from mathutils import Vector
from math import pi,sin,cos,tau
import finish
from stonework import Blocks,coll,path

def water_surface(name,c,material,verts,faces,origin=(0,0,0)):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    for poly in data.polygons:poly.use_smooth=True
    data.materials.append(material)
    obj=bpy.data.objects.new(name,data);c.objects.link(obj)
    obj.location=origin
    return obj


def build_sea(scene,c,m):
    water=finish.tide_material()
    # A concave surface, dark toward the central drop, with small interference waves.
    n=180; count=95
    coords=[(0,0,-.2)]; faces=[]
    for i in range(count):
        r=(i+1)*3.66/count
        for j in range(n):
            t=j*tau/n
            x,y=r*cos(t),r*sin(t)
            z=-.205*math.exp(-r*r*1.42)+.009*sin(r*15+t*2)+.008*sin(x*7.3+y*5)+.0045*cos(x*8-y*13.5)
            coords.append((x,y,z))
            p=i*n+j+1; q=i*n+((j+1)%n)+1
            if not i:faces.append((0,p,q))
            else:faces.append((p-n,p,q,q-n))
    water_surface("深渊池 · 黑潮水面",c,water,coords,faces,(0,11.93,.76))
    ring=Blocks()
    ring.ring(0,11.93,.705,3.49,.39,.47,m["dark"],axis='Z',n=128)
    ring.ring(0,11.93,.924,3.47,.054,.067,m["silver"],axis='Z',n=128)
    ring.ring(0,11.93,.502,3.83,.24,.32,m["wall"],axis='Z',n=128)
    ring.ring(0,11.93,.165,4.04,.31,.33,m["dark"],axis='Z',n=128)
    ring.build("沉井 · 三级环石",c)
    # Open water beyond the round aperture, with a distant fog bank.
    surf=finish.base("风浪 · 外海",(.017,.042,.058),.235,.44)
    nodes=surf.node_tree.nodes
    link=surf.node_tree.links.new
    p=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
    p.inputs["Emission Color"].default_value=(.042,.074,.095,1)
    p.inputs["Emission Strength"].default_value=.8
    coord=finish.node(surf,"TexCoord",-850,40)
    nw=finish.node(surf,"TexNoise",-620,40);nw.inputs['Scale'].default_value=1.8;nw.inputs['Detail'].default_value=6
    link(coord.outputs["Object"],nw.inputs[0])
    nm=finish.node(surf,"Bump",-305,40);nm.inputs["Strength"].default_value=.35;nm.inputs['Distance'].default_value=.065
    link(nw.outputs[0],nm.inputs['Height']);link(nm.outputs[0],p.inputs["Normal"])
    verts=[];faces=[]
    for j in range(185):
        for i in range(180):
            x=(i-90)*.43;y=j*.54+19
            h=.084*(y-19)+.061*sin(.44*x+1.9*y)+.11*cos(1.22*y+.65*sin(x*.5))+.026*sin(2.65*x+2.62*y)
            verts.append((x,y,h))
            if j and i:
                idx=j*180+i
                faces.append((idx-181,idx-180,idx,idx-1))
    water_surface("海面 · 远景",c,surf,verts,faces)
    sky=finish.base("远海 · 阴云",(.3,.4,.46))
    sky.node_tree.nodes.clear()
    co=finish.node(sky,"TexCoord",-1000,0)
    noise=finish.node(sky,"TexNoise",-535,230);noise.inputs['Scale'].default_value=.054
    noise.inputs['Detail'].default_value=6;noise.inputs['Roughness'].default_value=.68
    stretch=finish.node(sky,'VectorMath',-785,180);stretch.operation='MULTIPLY'
    stretch.inputs[1].default_value=(.49,1.,1.59)
    ramp=finish.node(sky,"ValToRGB",-275,220)
    ramp.color_ramp.elements[0].color=(.28,.39,.48,1);ramp.color_ramp.elements[0].position=.32
    ramp.color_ramp.elements[1].color=(.82,.88,.91,1);ramp.color_ramp.elements[1].position=.69
    glow=finish.node(sky,"Emission",0,190);glow.inputs["Strength"].default_value=4.15
    out=finish.node(sky,"OutputMaterial",260,190)
    link=sky.node_tree.links.new
    link(co.outputs['Object'],stretch.inputs[0]);link(stretch.outputs[0],noise.inputs[0])
    link(noise.outputs[0],ramp.inputs[0]);link(ramp.outputs[0],glow.inputs[0]);link(glow.outputs[0],out.inputs[0])
    panel=Blocks();panel.box((0,121,12),(220,2,175),sky);panel.build("远景 · 云幕",c)


def lighting(scene,m):
    lights=coll(scene,"C1 · 光照与薄雾")
    def area(name,loc,aim,size,power,rgb=(.73,.86,1),height=None):
        d=bpy.data.lights.new(name,'AREA');d.shape='DISK' if not height else 'RECTANGLE'
        d.energy=power;d.color=rgb;d.size=size
        if height:d.size_y=height
        o=bpy.data.objects.new(name,d);lights.objects.link(o);o.location=loc
        o.rotation_euler=(Vector(aim)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
        return o
    def point(loc,power,size=1,rgb=(.85,.94,1)):
        d=bpy.data.lights.new("反射光","POINT");d.energy=power;d.color=rgb;d.shadow_soft_size=size
        o=bpy.data.objects.new("反射光",d);lights.objects.link(o);o.location=loc
    # Broad sky, crossing lights and a deliberately quiet front fill.
    scene.world=bpy.data.worlds.new("北海 · 云层")
    scene.world.use_nodes=True
    next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.26,.346,.42,1)
    next(n for n in scene.world.node_tree.nodes if n.type=='BACKGROUND').inputs[1].default_value=.48
    area("海眼 · 天光",(0,18.76,6.39),(0,1,1.7),7.08,4800,(.61,.83,1))
    area("讲坛 · 顶光",(-1,3,10.4),(0,4,1.5),4.3,1420,(.96,.975,1))
    area("长廊 · 反光",(0,-5,8.65),(0,-6,0),6.7,980)
    area("门口 · 柔光",(0,-17.48,4),(0,1,3),4.65,530)
    area("后排 · 漫反射",(0,-8,3),(0,-8,10),6,580)
    area("拱顶泛光",(0,6,4.7),(0,10,10),4,740)
    area("深渊 · 微光",(0,11.93,1.04),(0,11.93,5),4.2,320,(.19,.46,.6))
    area("深渊 · 天光",(4.6,14.73,3.6),(0,11.93,.3),2.6,119,(.52,.78,1))
    for side in (-1,1):
        for y in (-14.75,-10.50,-6.25,6.25,10.50,14.75):
            area("长窗",(side*16.98,y,5.31),(0,y+1,1.2),1.66,1010,(.67,.845,1),5.2)
        area("侧堂天光",(side*27.87,0,4.2),(side*22,0,1),2.9,610,(.85,.88,1),3.8)
        area("侧堂补光",(side*22.8,0,5.9),(side*22.8,0,0),3.2,660)
        area("耳室漫反射",(side*19,0,3.45),(side*25,0,2),4.2,480)
        area("阶道轮廓",(side*9.2,12.0,9.2),(side*8.3,4.1,1),3.1,775)
        area("柱廊侧光",(side*11,-12.8,6.5),(side*4,-7,1),3.4,1100)
        area("柱廊侧光",(side*12,-2,6.6),(side*5,0,1),4.3,1430)
        area("诗班席天光",(side*10.5,16.75,7.7),(side*11,12.2,3.9),6.4,720,height=3.7)
        point((side*3.2,4.2,4.35),46,.28,(1,.81,.66))
        point((side*3.2,3.8,2.2),11,.47,(.86,.88,.95))
    # The candle-holder's actual wick positions supply tiny points of warmth.
    flame=Blocks()
    for o in scene.objects:
        if o.get("whp_decor")==7575:
            pts=[v.co for v in o.data.vertices if v.co.z>2.26 and v.co.z>2.95-.97*math.hypot(v.co.x,v.co.y)]
            picks=[]
            for p in sorted(pts,key=lambda p:-p.z):
                if all((p.xy-q.xy).length>.183 for q in picks):
                    picks.append(p)
            for q in picks:
                x,y,z=o.matrix_world @ q
                flame.column(x,y,z,z+.097,.024,m["wax"],7)
    if flame.vertices:flame.build("祷灯焰",lights)
    # Maintain strong silhouettes while allowing the far end to recede.
    fog=bpy.data.materials.new('含盐薄雾');fog.use_nodes=True
    nt=fog.node_tree;nt.nodes.clear()
    volume=finish.node(fog,'VolumeScatter',0,0)
    volume.inputs['Density'].default_value=.00145
    volume.inputs['Color'].default_value=(.71,.84,.99,1)
    volume.inputs['Anisotropy'].default_value=.25
    output=finish.node(fog,'OutputMaterial',270,0)
    nt.links.new(volume.outputs[0],output.inputs['Volume'])
    box=Blocks();box.box((0,0,5.45),(35,35,11.1),fog)
    o=box.build("薄雾范围",lights);o.display_type='WIRE'
    return lights


def cameras(scene):
    c=coll(scene,"C2 · 建筑摄影机")
    def aim(name,origin,target,lens,ortho=None):
        data=bpy.data.cameras.new(name);data.lens=lens
        if ortho:data.type='ORTHO';data.ortho_scale=ortho
        o=bpy.data.objects.new(name,data);c.objects.link(o);o.location=origin
        o.rotation_euler=(Vector(target)-Vector(origin)).to_track_quat('-Z','Y').to_euler()
        data.display_size=.56;data.clip_end=400
        return o
    shots={
        'nave':aim("01 · 推门望向讲坛",(0,-15.32,2.24),(0,4.5,4.25),19.5),
        'threshold':aim("00 · 入口石道",(0,-16.74,3.57),(0,4.6,3.10),21),
        'pulpit':aim("02 · 布道台与上行廊",(-5.26,-4.65,2.83),(.42,5.24,3.17),24),
        'pool':aim("03 · 主教身后的深渊",(0,5.45,6.03),(0,11.78,.73),21.5),
        'loft':aim("04 · 高廊回望",(7.69,13.62,6.69),(-1.35,3.4,1.65),21),
        'west':aim("05 · 静祷室",(-18.45,-1.93,2.67),(-24.25,.25,1.93),20),
        'east':aim("06 · 司祭室",(18.04,-1.26,2.01),(24.7,1.46,1.8),21),
        'plan':aim("07 · 全宅俯视",(0,0,52),(0,0,0),42,62),
        'axon':aim("08 · 剖轴测",(12,-42,41),(0,0,2.53),39,70),
    }
    scene.camera=shots['nave']
    return shots
