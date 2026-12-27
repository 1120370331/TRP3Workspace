"""Independent architectural geometry. Only the decor tables belong in game imports."""
import bpy, math, random
from math import sin, cos, tau, pi, sqrt
from mathutils import Vector, Matrix
import finish

def coll(scene,name):
    c=bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c

class Blocks:
    def __init__(self):
        self.vertices=[];self.faces=[];self.indices=[];self.mats=[]
    def face(self,verts,mat):
        if mat not in self.mats:self.mats.append(mat)
        self.faces.append(verts); self.indices.append(self.mats.index(mat))
    def prism(self,a,b,mat):
        n=len(a); start=len(self.vertices)
        self.vertices.extend(a); self.vertices.extend(b)
        self.face(list(range(start,start+n))[::-1],mat)
        self.face(list(range(start+n,start+2*n)),mat)
        for k in range(n):
            i,j=start+k,start+(k+1)%n
            self.face((i,j,j+n,i+n),mat)
    def box(self,p,dim,mat):
        x,y,z=p;a,b,c=[v*.5 for v in dim]
        self.prism(*[[(x-a,y-b,h),(x+a,y-b,h),(x+a,y+b,h),(x-a,y+b,h)] for h in (z-c,z+c)],mat)
    def column(self,x,y,start,end,radius,mat,n=12):
        ring=[(x+radius*cos(tau*(i+.5)/n),y+radius*sin(tau*(i+.5)/n)) for i in range(n)]
        self.prism(*[[(a,b,h) for a,b in ring] for h in (start,end)],mat)
    def profile(self,pts,axis,center,depth,mat):
        # Polygon in xz, extruded towards -Y, or yz extruded towards X.
        def section(t):return [(x,t,z) if axis=="Y" else (t,x,z) for x,z in pts]
        step=depth*.5*(1 if axis=="X" else -1)
        self.prism(section(center-step),section(center+step),mat)
    def beam(self,a,b,width,height,mat):
        a,b=Vector(a),Vector(b)
        normal=(b-a).normalized()
        axis=Vector((0,0,1)) if abs(normal.z)<.98 else Vector((0,1,0))
        u=normal.cross(axis).normalized()*width/2
        v=normal.cross(u).normalized()*height/2
        self.prism(*[[p-u-v,p+u-v,p+u+v,p-u+v] for p in (a,b)],mat)
    def ring(self,x,y,z,r,thick,depth,mat,axis="Y",n=96):
        for i in range(n):
            a,b=[tau*t/n for t in (i,i+1)]
            pts=[(radius*cos(t),radius*sin(t)) for t,radius in ((a,r),(a,r+thick),(b,r+thick),(b,r))]
            if axis=="Z":
                self.prism(*[[(x+u,y+v,h) for u,v in pts] for h in (z-depth/2,z+depth/2)],mat)
            else:self.profile([(x+u,z+v) for u,v in pts],"Y",y,depth,mat)
    def build(self,name,c,bevel=0,parent=None):
        data=bpy.data.meshes.new(name)
        data.from_pydata(self.vertices,[],self.faces)
        for mat in self.mats:data.materials.append(mat)
        data.polygons.foreach_set("material_index",self.indices)
        data.update()
        ob=bpy.data.objects.new(name,data);c.objects.link(ob)
        ob.parent=parent
        if bevel:
            mod=ob.modifiers.new("磨损边角","BEVEL");mod.width=bevel;mod.segments=2;mod.use_clamp_overlap=False
            mod.harden_normals=True
        return ob

def path(name,points,mat,r,c,closed=False):
    curve=bpy.data.curves.new(name,"CURVE");curve.dimensions="3D"
    curve.resolution_u=2;curve.bevel_depth=r;curve.bevel_resolution=2
    curve.use_fill_caps=True
    line=curve.splines.new("POLY");line.points.add(len(points)-1)
    for p,v in zip(line.points,points):p.co=(*v,1)
    line.use_cyclic_u=closed
    obj=bpy.data.objects.new(name,curve);c.objects.link(obj);obj.data.materials.append(mat)
    return obj

def paving(room,w,c,stone,prng,main=False):
    """Split joints in the side fields, continuous ashlar courses on the central axis."""
    batch=Blocks()
    border=stone['edge']
    mats=stone['tile']
    def field(xa,xb,nx,ny,offset=True,light=False):
        dx=(xb-xa)/nx;dy=w/ny
        for i in range(ny):
            x=xa
            for j in range(nx+1):
                end=min(xb,xa+(j+1-(.5 if offset and i%2 else 0))*dx)
                if end-x>.01:
                    batch.box(((x+end)*.5,-w/2+(i+.5)*dy,-.069+prng.uniform(-.001,.001)),
                        (end-x-.031,dy-.031,.138),prng.choice([mats[0],mats[2],mats[5]] if light else mats))
                x=end
    if main:
        field(-1.71,1.71,2,30,False,True)
        for side in (-1,1):
            for i in range(20):
                batch.box((side*1.81,-w/2+(i+.5)*w/20,-.065),(.18,w/20-.012,.13),border)
                batch.box((side*1.937,-w/2+(i+.5)*w/20,-.065),(.047,w/20-.01,.13),stone['silver'])
            x0,x1=sorted((side*1.985,side*w/2))
            field(x0,x1,9,38)
    else:field(-w/2,w/2,7,11)
    floor=batch.build("冷灰错缝石砖 · "+room.name,c,.011,room)
    room.data.materials.clear();room.data.materials.append(stone['grout'])
    room.data.name="楼板 · "+room.name
    for v in room.data.vertices:v.co.z-=.043
    room.data.update()
    return floor

def arch(center,z,width,height,n=26):
    # Two circular arcs meet under a ridge. Only the upper half of the opening.
    a=width/2
    r=(height**2+a*a)/(2*a)
    limit=math.asin(height/r)
    if height<a:
        return [(center-a*cos(pi*i/(2*n)),z+height*sin(pi*i/(2*n))) for i in range(2*n+1)]
    left=[(center-a+r*(1-cos(limit*i/n)),z+r*sin(limit*i/n)) for i in range(n+1)]
    return left+[(2*center-x,y) for x,y in reversed(left[:-1])]

def archband(b,axis,pos,center,z,width,h,band,depth,mat):
    outer=arch(center,z,width+band*2,h+band)
    inner=arch(center,z,width,h)
    for i in range(len(inner)-1):
        b.profile([inner[i],inner[i+1],outer[i+1],outer[i]],axis,pos,depth,mat)

def port(b,axis,pos,center,z,span,h,depth,m,top=11):
    # Solid spandrel above the arched opening.
    coords=arch(center,z,span,h)
    b.profile(coords+[(center+span/2,top),(center-span/2,top)],axis,pos,depth,m)

def architecture(scene,rooms):
    prng=random.Random(972)
    sides=(-1,1)
    m=finish.stone_set()
    floor=coll(scene,"B1 · 石砖地面")
    facade=coll(scene,"B2 · 外墙与海窗")
    structure=coll(scene,"B3 · 立柱与石作")
    roof=coll(scene,"B4 · 肋拱顶 ｜ 鸟瞰时隐藏")
    sea=coll(scene,"B5 · 水面与海平线")
    pavements=[paving(r,35 if i==0 else 11,floor,m,prng,i==0) for i,r in enumerate(rooms)]
    wall=Blocks();frames=Blocks();piers=Blocks();ribs=Blocks();deck=Blocks()
    coal=m['dark'];gray=m['wall'];trim=m['reveal'];iron=m['iron']
    # Door on the -Y end of the stone nave and two side chamber entrances.
    for side in (-1,1):
        wall.box((side*10.68,-17.81,5.6),(13.66,.61,11.4),gray)
        for y in (-9.89,9.89):
            wall.box((side*17.825,y,5.6),(.64,15.23,11.4),gray)
            wall.box((side*17.44,y,.48),(.24,15.23,.96),coal)
            wall.box((side*17.4,y,1.02),(.31,15.23,.135),trim)
        for y in (-2.54,2.54):
            frames.box((side*17.66,y,2.11),(1.25,.59,4.22),coal)
            frames.box((side*17.66,y,4.09),(1.45,.75,.23),trim)
        port(wall,"X",side*17.82,0,4.15,4.56,2.49,.65,gray,11.15)
        archband(frames,"X",side*17.74,0,4.15,4.5,2.46,.48,1.21,coal)
        archband(frames,"X",side*17.68,0,4.15,4.88,2.65,.085,1.44,trim)
        # Isolated, quieter rooms; doorway faces an open transverse path.
        for sy in (-1,1):
            wall.box((side*23.005,sy*5.76,3.5),(11.15,.52,7.2),gray)
            wall.box((side*23.005,sy*5.44,.45),(11,.23,.9),coal)
        wall.box((side*28.73,0,3.5),(.45,11.99,7.2),gray)
        for offset in (-1.04,0,1.04):
            # narrow windows in the two oratories
            w=.62 if offset else .83
            pane=arch(offset,4.93,w,.85)
            wall.profile(pane+[(offset+w/2,1.66),(offset-w/2,1.66)],"X",side*28.46,.065,m['window'])
        for y in (-14.75,-10.5,-6.25,6.25,10.5,14.75):
            panel=arch(y,6.52,2.36,2.8)
            wall.profile(panel+[(y+1.18,1.88),(y-1.18,1.88)],"X",side*17.43,.105,m['window'])
            for s2 in (-1,1):
                frames.box((side*17.32,y+s2*1.32,4.16),(.375,.32,4.73),coal)
            frames.box((side*17.29,y,5.58),(.16,.089,7.50),iron)
            frames.box((side*17.29,y,4.91),(.16,2.55,.106),iron)
            frames.box((side*17.35,y,1.73),(.5,3.3,.24),trim)
            archband(frames,"X",side*17.36,y,6.52,2.35,2.8,.32,.5,coal)
        # Deep stone buttresses along both side aisles.
        for y in (-16.93,-12.62,-8.38,-4.12,4.12,8.38,12.62,16.93):
            piers.box((side*17.07,y,5.44),(.91,.81,10.89),coal)
            piers.box((side*16.59,y,5.44),(.19,.39,10.89),trim)
        frames.box((side*3.99,-17.57,2.64),(.69,1.14,5.28),coal)
        # Lifted gallery and the stone cheeks under each rising handrail.
        x=8.31*side
        for j in (-1,1):
            xx=x+j*2.36
            deck.profile([(1.62,-.05),(11.94,-.05),(11.94,4.13),(1.62,.06)],"X",xx,.86,gray)
            piers.box((xx,1.7,.49),(1.05,1.05,.98),coal)
        for xx in (6.18,10.67,16.14):
            piers.box((side*xx,12.27,1.89),(.98,1.01,3.78),coal)
            piers.box((side*xx,12.27,3.13),(1.21,1.29,.32),trim)
        for xx in (8.425,13.405):
            w=3.56 if xx<9 else 4.55
            port(deck,"Y",12.22,side*xx,1.14,w,1.94,.62,gray,3.75)
            archband(deck,"Y",12.16,side*xx,1.14,w,1.94,.24,.94,coal)
        # A repeated slit of cold daylight behind the observation walk.
        for x in (7.17,8.79,12.75,14.37):
            xx=x*side; w=.99
            panel=arch(xx,8.13,w,1.32)
            wall.profile(panel+[(xx+w/2,5.03),(xx-w/2,5.03)],"Y",17.43,.07,m["window"])
            frames.box((xx,17.28,7.28),(.065,.13,4.47),iron)
            for u in (-.6,.6):
                frames.box((xx+u,17.21,6.59),(.17,.38,3.19),coal)
            archband(frames,"Y",17.2,xx,8.13,w,1.32,.20,.44,coal)
        for x in (5.73,10.84,16.35):
            piers.box((side*x,17.,5.43),(.73,.99,10.86),coal)
            piers.box((side*x,16.5,5.43),(.46,.33,10.86),trim)
        # Four stout stone piers per side, faceted shafts and restrained mouldings.
        for y in (-16,-11,-6,-1):
            x=side*7.85
            piers.column(x,y,.01,6.01,.773,gray,12)
            for dx,dy in ((.71,0),(-.71,0),(0,.71),(0,-.71)):
                piers.column(x+dx,y+dy,.54,5.62,.179,trim)
            for h,r,t,mat in [(0,1.06,.28,coal),(.28,.96,.19,trim),(.47,.9,.39,coal),
                               (.86,.924,.113,trim),(5.29,.9,.14,trim),(5.43,.95,.31,coal),
                               (5.74,1.03,.11,trim),(5.85,1.08,.21,coal)]:
                piers.column(x,y,h,h+t,r,mat)
        for y in (-13.5,-8.5,-3.5):
            x=side*7.85
            port(ribs,"X",x,y,5.85,3.62,3.43,.66,gray)
            archband(ribs,"X",x,y,5.85,3.62,3.43,.32,1.34,coal)
            archband(ribs,"X",x,y,5.85,3.91,3.59,.093,1.56,trim)
        for y in (-15.9,-10.9,-5.9,-.9):
            archband(ribs,"Y",y,side*12.5,5.76,8.68,4.36,.42,.73,coal)
    # Portal overhead, clear width 7.7.
    port(wall,"Y",-17.79,0,5.12,7.78,4.76,.64,gray,11.23)
    archband(frames,"Y",-17.76,0,5.12,7.48,4.75,.48,1.33,coal)
    # Barrel vault with crossing ribs.
    for y in (-16,-11,-6,-1):
        archband(ribs,"Y",y,0,5.83,14.81,4.62,.48,.75,coal)
        archband(ribs,"Y",y,0,5.83,15.1,4.77,.073,.91,trim)
    for y in (5,11,16.9):
        archband(ribs,"Y",y,0,6.72,20.97,3.87,.34,.73,coal)
        for sign in sides:
            piers.column(sign*10.82,y,.01,6.96,.5,gray)
            piers.column(sign*10.82,y,6.56,6.85,.65,trim)
    for x in (-15.6,-7.84,7.84,15.6):
        ribs.box((x,-9.25,10.36),(.73,16.5,1.23),coal)
    ribs.box((0,0,11.42),(36,36,.85),gray)
    for side in (-1,1):
        ribs.box((side*23.005,0,7.13),(11.45,11.45,.36),gray)
    for i in range(3):
        for s in (-1,1):
            pts=[(s*x,-13.5+i*5+x*2.5/7.85,5.89+4.78*sqrt(max(0,1-(x/7.85)**2)))
                 for x in [7.85*cos(pi*k/56) for k in range(57)]]
            path("交叉石肋",pts,coal,.115,roof)
    # Continuous rear wall carved around a single circular aperture.
    zc,r=5.68,4.06
    for side in sides:
        wall.box((side*(r+17.9)/2,17.915,5.60),(17.9-r,.82,11.5),gray)
    for sign in (-1,1):
        outline=[(r*cos(pi*i/80),zc+sign*r*sin(pi*i/80)) for i in range(81)]
        end=11.35 if sign>0 else -.15
        outline+=[(-r,end),(r,end)]
        if sign<0:outline.reverse()
        wall.profile(outline,"Y",17.914,.82,gray)
    for rr,t,depth,y,mat in [(4.03,.76,1.46,17.85,coal),(3.97,.22,.28,17.02,trim),
                             (4.24,.38,.14,17.08,gray),(4.64,.15,.38,17.,trim),
                             (4.04,.06,.105,16.83,m['silver'])]:
        wall.ring(0,y,zc,rr,t,depth,mat)
    for i in range(48):
        a1,a2=[tau*(i+f)/48 for f in (.026,.974)]
        quad=[(rr*cos(a),zc+rr*sin(a)) for a,rr in [(a1,4.22),(a1,4.64),(a2,4.64),(a2,4.22)]]
        wall.profile(quad,"Y",16.977,.14,trim if i%4==0 else gray)
    # A single four-point bearing in place of repeated decorative panes.
    wall.ring(0,17.78,zc,3.71,.06,.14,iron)
    wall.ring(0,17.78,zc,.97,.055,.14,iron)
    wall.ring(0,17.78,zc,.185,.073,.16,iron,n=40)
    for i in range(4):
        t=pi*i*.5
        def ray(x,y):
            return x*cos(t)-y*sin(t),zc+y*cos(t)+x*sin(t)
        wall.profile([ray(.21,-.125),ray(r,-.031),ray(r,.031),ray(.21,.125)],'Y',17.78,.135,iron)
        wall.profile([ray(.13,.16),ray(.20,.09),ray(.925,.925)],'Y',17.78,.135,iron)
    # Door trims, a low shadow line along the steps and dark reveal at the foot of the rail.
    for i in range(5):
        deck.box((0,.14+.58*i,(i+1)*.25-.044),((1.47-i*.046)*4.84,.044,.024),m['edge'])
    for side in sides:
        for edge in (-1,1):
            xx=side*8.31+edge*2.36
            deck.beam((xx,1.63,.90),(xx,11.61,4.84),1.065,.114,coal)
        for y in (-4.8,4.8):
            frames.box((side*27.92,y,3.5),(.69,.65,7.0),coal)
        for y in (-5.42,5.42):
            frames.box((side*23.005,y,1.0),(10.95,.21,.16),trim)
        for y in (-1.54,1.54):
            frames.box((side*28.36,y,3.36),(.42,.13,3.75),coal)
        frames.box((side*28.3,0,1.58),(.56,3.4,.17),trim)
    # The walk around the dais remains clear on both sides.
    for j in (-1,1):
        deck.box((3.93*j,4.9,.45),(.44,4.35,.9),gray)
    deck.box((0,5.02,.41),(8.14,4.19,.84),gray)
    # Entry sill and an extended masonry threshold.
    deck.box((0,-18.05,-.18),(8.32,1.34,.37),coal)
    wall.build("厚墙 · 海眼窗",facade)
    frames.build("门楣与窗套",facade,.023)
    piers.build("束柱 · 基座与柱头",structure,.024)
    deck.build("台基 · 拱券与梯腹",structure,.016)
    ribs.build("中殿穹顶",roof)
    return m,sea,pavements,[facade,structure,roof]
