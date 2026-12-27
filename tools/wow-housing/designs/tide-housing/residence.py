"""One retail 12.1.5 design. IDs are HouseRoom and HouseDecor record IDs only."""
from math import degrees,atan2

# Main first for opening the interactive plan, entry is the existing house entrance.
ROOMS=[
    ("静潮主殿",12,0,0,0,1,"main"),
    ("原宅入口",46,0,-27,90,1,"entry"),
    ("西 · 静祷室",1,-36,0,0,1,"west"),
    ("东 · 司祭室",1,36,0,0,1,"east"),
    ("西 · 左楼梯间",10,-36,24,90,1,"stairsL"),
    ("东 · 右楼梯间",50,36,24,90,1,"stairsR"),
    ("西 · 守潮室",7,-36,6,0,2,"upper"),
    ("东 · 经卷室",7,36,6,0,2,"upper"),
]
LINKS=[[1,0],[0,2],[0,3],[2,4],[3,5],[4,6],[5,7]]
BASE_COUNT=296  # The first 13 construction sections retain their step numbers.
EXCLUDED_DECOR={7571,7572,7573,7575,7576}  # No Silver Hand or Sanctum of Light furnishings.
STEPS=[
    (1,"原宅入口","保留系统入口，面向可扩建的一侧。","从门厅向北进入主殿，保留原宅门。"),
    (0,"静潮主殿","接大型方形房，屋脊沿进门方向。","地板选石板，墙面选粗犷岩石，顶选拱顶。东西墙各留宽门。"),
    (2,"西侧静祷室","面向讲台，左侧墙正中接小型方形房。","从主殿进入后，北墙留给左楼梯。"),
    (3,"东侧司祭室","面向讲台，右侧墙正中接小型方形房。","从主殿进入后，北墙留给右楼梯。"),
    (4,"西侧左楼梯","接西侧室北墙。入口朝南，选择向上。","用系统楼梯间，二层出口朝南。"),
    (5,"东侧右楼梯","接东侧室北墙。入口朝南，选择向上。","用系统楼梯间，二层出口朝南。"),
    (6,"二层西守潮室","切到二楼，在西楼梯南侧接微小方形房。","落在西静祷室上方。门朝北。"),
    (7,"二层东经卷室","切到二楼，在东楼梯南侧接微小方形房。","落在东司祭室上方。门朝北。")
]

def design(refit=None):
    rooms=[dict(name=n,id=k,pos=[x,y,12*(f-1)],rot=[0,0,yaw],floor=f,kit=kit) for n,k,x,y,yaw,f,kit in ROOMS]
    items=[]
    zones=[]
    def add(k,x,y,z=0,yaw=0,scale=1,rx=0,ry=0,tint=0,prior=None):
        if k in EXCLUDED_DECOR:
            raise ValueError(f"Excluded decor {k} in {area}")
        if refit is not None and prior is not None:
            refit[len(items)+1]=prior
        items.append(dict(id=k,room=room,pos=[round(v,4) for v in (x,y,z)],
                          rot=[round(t,4) for t in (rx,ry,yaw)],scale=round(scale,5),dyes=[tint,0,0]))
        zones.append(area)

    room=0
    sides=(-1,1)
    area="主殿 · 海窗与深渊池"
    add(28578,0,21.72,4.59,scale=.69,rx=90)
    add(9253,0,21.23,4.02,-90,1.29)
    add(11383,0,15.43,.03,45,1.18)
    add(15756,3.00,15.43,2.12,0,1.08,ry=-90)
    for side in sides:
        for x in (5.64,13.04,20.52):
            add(23560,side*x,22.62,0,scale=1.88,tint=31)
        add(9141,side*7.95,23.49,2.58,-90,.74,prior=4040)
        for x in (10.74,15.63,17.98):
            add(12210,side*x,23.48,5.34,-90,1.07,prior=4040)
        add(12163,side*5.46,18.67,.035,-90,1.23)
    area="主殿 · 高台基础"
    for x in (-4.22,0,4.22):
        add(2105,x,6.31,.957,0,.85)
        for y in (4.67,7.87):
            add(2104,x,y,.012,90,.85)
    for x in (-4.72,-1.575,1.575,4.72):
        add(23709,x,1.07,.024,-90,.811,tint=31)
    area="主殿 · 布道讲坛"
    add(7694,0,5.63,1.716,90,.88)
    add(2529,0,5.63,3.026,90,.61,ry=8,prior=19229)
    for side in sides:
        add(26387,side*4.40,5.26,1.744,-90*side,.82,prior=7575)
        add(2538,side*4.31,7.67,1.68,-90,.86)
        add(12163,side*6.61,1.53,.03,-90,.95)

    for side,area in [(-1,"西上行廊 · 台阶与平台"),(1,"东上行廊 · 台阶与平台")]:
        center=side*9.75
        for i in range(2):
            add(23709,center,3.05+4.968*i,.038+1.96*i,-90,1,tint=31)
            add(2104,center,7.35+i*4.968,1.217+i*1.96,90,.83)
        for column in (9.75,14.99,20.23):
            add(2105,side*column,15.35,3.102,0,1.084)
            for off in sides:
                for y in (13.18,17.51):
                    add(23560,side*column+off*2.10,y,0,0,.92,tint=31)
        for edge in sides:
            x=center+edge*2.41
            for i in range(2):
                for level in range(i*2+2):
                    add(2104,x,5.115+i*4.968,1.01+i*1.96-level*.895,0,1.054,rx=degrees(atan2(1.96,4.968)))
            for y,z in ((2.62,0),(7.55,1.97),(12.51,3.94)):
                add(9037,x,y,z+.21,0,.81,prior=4023)
        for x in (14.8,19.89):
            add(2104,side*x,12.96,3.94,90,1.025)
        for x in (9.85,14.94,20.03):
            add(2104,side*x,17.74,3.94,90,1.025)
        add(2104,side*7.38,15.35,3.94,0,1.045)
        add(2104,side*22.53,15.35,3.94,0,1.045)
        add(2538,side*16.97,16.15,3.96,-90,1.31)
    area="主殿 · 祷告长廊"
    for row in range(6):
        y=-18.65+2.90*row
        for side in sides:
            for x in (4.47,9.05):
                add(859,side*x,y,.077,90,1.23)
    area="主殿 · 双侧列柱"
    for side in sides:
        for y in (-21,-16.58,-12.16,-7.74,-3.32):
            x=12.64*side
            add(23560,x,y,.01,0,1.14,tint=31)
            add(23560,x,y,4.09,0,1.10,tint=31)
            for dy in (-.57,.57):
                add(1796,x,y+dy,.02,90,.80)
        for y in (-20.5,-15.7,-10.9,-6.1,6.3,10.50):
            add(12210,side*23.44,y,3.22,180 if side==1 else 0,1.60,prior=1747)
        for y in (-18.18,-8.5,8.4):
            add(9142,side*22.59,y,2.33,180 if side==1 else 0,1.19)
        add(2538,side*19.74,-15.18,.062,90 if side<0 else -90,1.3)
        add(2538,side*19.74,-10.30,.062,90 if side<0 else -90,1.3)
        add(12163,side*4.08,-21.89,.06,90,1.22)
    # Actual catalog item for adjusting interior ambience.
    add(14583,19.91,-19.27,.05,130,.86)

    for room,side in ((2,-1),(3,1)):
        area=rooms[room]['name']
        yaw=0 if side==-1 else 180
        for y in (-7.5,-2.53,2.53,7.5):
            add(12210,side*11.48,y,3.16,yaw,1.52,prior=1747)
        for x in (-7.57,7.57):
            add(12210,x,-11.45,3.10,90,1.38,prior=1747)
        for z in range(2):
            for x in (-8.74,-5.87,5.87,8.74):
                add(1796,x,3.27,.016+1.395*z,90,1)
        for x in (-4.03,4.03):
            add(23560,x,3.27,0,0,1.21,tint=31)
            add(12163,x,1.91,.04,0,.74,prior=7575)
        if side<0:
            add(11380,-6.25,-3.78,.07,0,1.48)
            for y in (-5.99,-1.58):
                add(859,-1.87,y,.065,180,1.05)
                add(2538,-8.58,y,.045,0,.89)
            add(9253,-10.60,-3.78,2,0,1.18)
            for x in (3.24,7.41):add(2538,x,-8.07,.063,90,1.08)
        else:
            for x in (-4.52,-1.32,1.88,5.08):
                add(8984,x,-10.25,.017,90,1)
            for x in (-2.6,2.6):
                add(9039,x,-4.65,.018,90,1.33)
                add(9053,x,-6.47,.074,90,1.28)
                add(14623,x-.23,-4.78,1.21,90,.83,prior=14622)
                add(26485,x+.65,-4.12,1.207,90,.90,prior=1907)
            for y in (-6,0):add(9042,9.67,y,.046,180,1.1)
    for room in (4,5):
        area=rooms[room]["name"]
        for y in (-4.3,4.3):add(9142,-10.86,y,2.21,0,1)
    for room,side in ((6,-1),(7,1)):
        area=rooms[room]['name']
        add(12210,0,-5.42,3.01,90,1.53,prior=1747)
        for x in (-3.74,3.74):
            add(12163,x,-3.68,.05,90,.82,prior=7575)
        if side<0:
            add(11380,0,-1.86,.036,90,1.21)
            for x in (-2.55,2.55):add(2538,x,-.31,.04,0 if x<0 else 180,1.1)
        else:
            add(8984,4.18,-.27,0,180,1.17)
            add(8984,-4.18,-.27,0,0,1.17)
            add(9039,0,-1.48,.03,90,1.25)
            add(9053,0,-3.12,.072,90,1.29)
            add(26485,0,-1.53,1.148,90,1.63,prior=14622)
    assert len(items)==BASE_COUNT
    room=0
    area="增补 · 仪式中轴"
    # Keep at least 3.4 units clear between the paired lanterns.
    for y in (-15.23,-7.28):
        add(944,0,y,.043,0,1.93,prior=7573)
    for sign in sides:
        for y in (-19.43,-13.63,-7.83,-4.93):
            add(18620,sign*1.98,y,.016,-90,.70)
        add(11380,sign*7.78,-21.83,.08,90,1.04)
        for y in (-16.58,-7.74):
            add(9142,sign*12.64,y-1.07,4.64,-90,.94)

    for sign,area in [(-1,"增补 · 西唱诗席"),(1,"增补 · 东唱诗席")]:
        # The outside bays frame the dais. Keep the transverse passage at Y=0 open.
        x=17.43*sign
        # Overlap the bevels slightly to close the seam under the centre aisle.
        for dx in (-2.0,2.0):
            add(2105,x+dx,9.88,.025,0,.818)
        for i in range(5):
            add(23553,x+4.05-1.62*i,6.67,.008,0,.81,tint=31)
        for dx in (-2.04,2.04):
            add(11891,x+dx,9.59,.644,-90,.85)
        # Centre access to the back tier, between the two shorter front benches.
        for dx in (-2.30,2.30):
            add(11891,x+dx,5.93,0,-90,.70)
        add(7694,x,3.97,.094,90,.77)
        add(2529,x,3.97,1.236,90,.53,ry=8,prior=19229)
        for dx in (-3.72,3.72):
            add(18620,x+dx,4.71,.012,-90,1.13)
        add(26387,x-3.30*sign,11.03,.802,-28*sign,.96)
        add(26387,x+3.29*sign,11.03,.802,28*sign,.96)

    area="增补 · 高廊报时船钟"
    for sign in sides:
        add(2538,sign*12.92,16.15,3.96,-90,1.02)
        add(9166,sign*20.56,15.69,4.05,-90,1.12)
        for dx in (-1,1):
            add(18620,sign*20.56+dx*1.26,14.83,3.98,-90,.84)
        for x in (13.04,5.64):
            add(9142,sign*x,21.12,5.52,-90,1.12)

    area="增补 · 海员追思廊与守夜炉"
    for sign in sides:
        x=19.45*sign
        add(1445,x,-12.74,.035,0,.81)
        add(9040,x,-6.94,.043,-90,1.02,prior=7571)
        add(26485,x,-6.80,1.009,-90,1.80,prior=18620)
        add(9054,sign*6.25,-12,5.83,0,.84,prior=18620)
        add(1880,sign*17.96,-22.59,.026,90,.90,prior=7576)
        for dx in (-1,1):
            add(9045,sign*17.96+dx*1.84,-21.36,.015,0,1.16,prior=18620)
        for xx in (10.68,14.70):
            add(9043,sign*xx,-22.28,.024,90,.97)

    area="增补 · 池畔守夜席"
    for sign in sides:
        add(2538,sign*4.33,10.33,.053,90+sign*36,1.00)
        for yy in (11.94,15.4):
            add(18620,sign*5.89,yy,.018,-90,.82)

    room=2
    area="增补 · 静祷室海玻璃占卜台"
    add(498,-6.25,-3.78,.009,0,1.23)
    for sign in sides:
        x=6.65*sign
        add(14635,x,9.34,.084,-90,1.23,prior=7576)
        add(26371,x,9.34,1.76,-90,1.34,prior=18620)
        add(9049,x,11.46,3.66,-90,1.14,prior=18620)
        add(859,x,5.82,.075,90,.98)
    add(859,2.46,-4.07,.073,180,1.09)
    add(859,6.23,-4.07,.073,180,1.09)
    add(9142,-10.79,0,3.60,0,1.08)

    room=3
    area="增补 · 司祭室藏书与誊写"
    for sign in sides:
        for xx in (4.74,7.86):
            add(8984,sign*xx,10.39,.018,-90,.99)
        x=6.29*sign
        add(8986,x,6.20,.008,0,1.18,tint=31)
        add(9053,x,7.79,.073,-90,1.24)
        add(2529,x,6.29,.932,-90,.83)
        add(18620,x+sign*1.26,6.33,.941,0,.59)
        add(944,sign*2.6,-4.64,.05,90,.98)
        add(9142,sign*4.52,-11.49,5.79,90,1.04)
    for room in (4,5):
        area=rooms[room]["name"]+" · 船钟"
        for y in (-7.51,7.51):
            add(9253,-11.40,y,2.74,0,1.05)
            add(9166,-9.28,y,.096,0,1.07)
    return dict(format="wow-housing-plan/1",build="12.1.5.70961",entry=1,rooms=rooms,
                links=LINKS,limits=[5975,350,134],objects=items),zones
