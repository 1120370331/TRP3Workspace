"""Material studies for architectural stills, separate from the game dye manifest."""
import math
import bpy


def base(name,rgb,rough=.6,metal=0.,emission=0.):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.diffuse_color=(*rgb,1)
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Roughness"].default_value=rough
    p.inputs["Metallic"].default_value=metal
    if emission:
        p.inputs["Emission Color"].default_value=(*rgb,1)
        p.inputs["Emission Strength"].default_value=emission
    return m


def node(m,kind,x,y):
    obj=m.node_tree.nodes.new("ShaderNode"+kind)
    obj.location=(x,y)
    return obj


def stone(name,c,rough=.55,grain=.012):
    m=base(name,c,rough)
    link=m.node_tree.links.new
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    coords=node(m,'TexCoord',-1120,0)
    tex=node(m,'TexNoise',-875,180)
    tex.inputs['Scale'].default_value=1.7
    tex.inputs['Detail'].default_value=6
    tex.inputs['Roughness'].default_value=.73
    tex.inputs['Distortion'].default_value=.32
    link(coords.outputs['Object'],tex.inputs['Vector'])
    ramp=node(m,'ValToRGB',-630,200)
    for i,fact in enumerate((.58,1.34)):
        e=ramp.color_ramp.elements[i]
        e.position=.28+.44*i
        e.color=(*(v*fact for v in c),1.)
    link(tex.outputs[0],ramp.inputs[0])
    link(ramp.outputs[0],p.inputs['Base Color'])
    fine=node(m,'TexNoise',-875,-160)
    fine.inputs['Scale'].default_value=30.
    fine.inputs['Detail'].default_value=3
    fine.inputs['Roughness'].default_value=.65
    link(coords.outputs['Object'],fine.inputs[0])
    normal=node(m,'Bump',-390,-190)
    normal.inputs['Strength'].default_value=.47
    normal.inputs['Distance'].default_value=grain
    link(fine.outputs[0],normal.inputs['Height'])
    link(normal.outputs['Normal'],p.inputs['Normal'])
    return m


def stone_set():
    colors=[(.192,.205,.214),(.17,.183,.199),(.222,.237,.251),(.18,.198,.205),(.165,.18,.188),(.201,.219,.225)]
    return dict(
        tile=[stone("冷灰石砖 · %02d"%i,c,.345,.009) for i,c in enumerate(colors)],
        edge=stone("过道压边 · 青黑石",(.049,.059,.071),.25,.006),
        grout=base("深色灰缝",(.018,.022,.027),.86),
        wall=stone("墙身 · 铅灰岩",(.096,.107,.122),.76,.023),
        dark=stone("拱肋 · 深板岩",(.06,.069,.077),.63,.015),
        reveal=stone("石刻 · 贝灰石",(.186,.196,.201),.52,.014),
        pale=stone("祭台 · 银灰石",(.325,.346,.357),.39,.008),
        silver=base("暗银",(.24,.273,.295),.3,.72),
        iron=base("铅铁",(.021,.026,.033),.4,.66),
        window=base("海雾透光",(.62,.78,.9),.42,0,2.45),
        wax=base("灯芯 · 象牙白",(.99,.84,.63),.34,0,9.0),
    )


def grade_game(scene):
    # Retain UVs, graphic detail and the physical silhouette. Colour grading is local
    # to the presentation file. Material copies do not change the source catalog.
    done=set()
    for o in scene.objects:
        k=o.get("whp_decor")
        if not k or o.data in done:continue
        done.add(o.data)
        for j,src in enumerate(o.data.materials):
            m=src.copy()
            m.name="静潮 · "+src.name
            o.data.materials[j]=m
            p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            if not p:continue
            link=m.node_tree.links.new
            inp=p.inputs['Base Color']
            if not inp.links:continue
            tex=inp.links[0].from_socket
            hsv=node(m,'HueSaturation',-220,320)
            hsv.inputs['Saturation'].default_value=.055 if k not in (11383,15756,11380) else .22
            hsv.inputs['Value'].default_value={2104:.64,2105:.68,859:1.05,1438:.84,23560:1.15,
                23709:1.42,19229:1.10,15756:.26,7694:1.28,7575:1.15}.get(k,.87)
            link(tex,hsv.inputs["Color"])
            link(hsv.outputs["Color"],inp)
            p.inputs['Roughness'].default_value=.41 if k not in (23560,859) else .55
            if k in (7575,1438,4023):p.inputs['Metallic'].default_value=.52
            if k==19229:
                link(hsv.outputs["Color"],p.inputs["Emission Color"])
                p.inputs["Emission Strength"].default_value=.38
            if k in (15756,11383) and p.inputs["Alpha"].links:
                link(hsv.outputs['Color'],p.inputs['Emission Color'])
                p.inputs['Emission Strength'].default_value=.12
            # Workbench may use these flat colours for a diagram.
            value={2104:.45,2105:.41,859:.103,23560:.15,23709:.214,19229:.68,
                   11383:.249,7694:.20,7575:.37,15756:.064}.get(k,.162)
            m.diffuse_color=(value*.86,value*.95,value,1)


def tide_material():
    m=base("深渊 · 水下渐暗",(.006,.039,.053),.14,0.)
    link=m.node_tree.links.new
    p=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    co=node(m,'TexCoord',-1380,140)
    tex=node(m,'TexNoise',-1120,-170)
    tex.inputs['Scale'].default_value=3.75
    tex.inputs['Detail'].default_value=4
    tex.inputs['Roughness'].default_value=.55
    tex.inputs['Distortion'].default_value=.22
    link(co.outputs['Object'],tex.inputs[0])
    wave=node(m,'TexWave',-1120,-525)
    wave.wave_type='RINGS';wave.rings_direction='Z'
    wave.inputs['Scale'].default_value=1.38
    wave.inputs['Distortion'].default_value=1.85
    wave.inputs['Detail'].default_value=2.4
    link(co.outputs['Object'],wave.inputs[0])
    ripple=node(m,'Math',-900,-280);ripple.operation='MULTIPLY_ADD'
    link(wave.outputs[0],ripple.inputs[0]);ripple.inputs[1].default_value=.17
    link(tex.outputs[0],ripple.inputs[2])
    normal=node(m,'Bump',-380,-158)
    normal.inputs['Strength'].default_value=.55
    normal.inputs['Distance'].default_value=.033
    link(ripple.outputs[0],normal.inputs['Height']);link(normal.outputs[0],p.inputs['Normal'])
    distance=node(m,'VectorMath',-1060,250);distance.operation="LENGTH"
    link(co.outputs['Object'],distance.inputs[0])
    amount=node(m,'Math',-850,210);amount.operation="MULTIPLY"
    link(distance.outputs['Value'],amount.inputs[0]);amount.inputs[1].default_value=1/3.6
    col=node(m,'ValToRGB',-565,280)
    col.color_ramp.elements[0].color=(.0005,.002,.004,1)
    col.color_ramp.elements[1].color=(.007,.029,.045,1)
    col.color_ramp.elements.new(.44).color=(.0006,.003,.006,1)
    col.color_ramp.elements.new(.90).color=(.009,.045,.062,1)
    link(amount.outputs[0],col.inputs[0])
    link(col.outputs[0],p.inputs['Base Color']);link(col.outputs[0],p.inputs['Emission Color'])
    p.inputs['Emission Strength'].default_value=1.15
    spec=node(m,'Math',-300,-565);spec.operation='MULTIPLY'
    link(amount.outputs[0],spec.inputs[0]);spec.inputs[1].default_value=.125
    link(spec.outputs[0],p.inputs['Specular IOR Level'])
    return m
