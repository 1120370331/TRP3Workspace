"""静潮礼拜堂 · editable decor, in local housing coordinates, +Y points to the sea."""
from math import sin, cos, radians, degrees, atan2, hypot


def design(build):
    rooms = [
        dict(name="静潮礼拜堂", id=11, pos=[0, 0, 0], rot=[0, 0, 0], floor=1),
        dict(name="西 · 静祷室", id=7, pos=[-23.005, 0, 0], rot=[0, 0, 0], floor=1),
        dict(name="东 · 司祭室", id=7, pos=[23.005, 0, 0], rot=[0, 0, 0], floor=1),
    ]
    objects, zones = [], []
    def add(k,x,y,z=0,yaw=0,scale=1,rx=0,ry=0,dyes=(0,0,0)):
        objects.append(dict(id=k, room=room, pos=[round(n,5) for n in (x,y,z)],
                            rot=[round(n,5) for n in (rx,ry,yaw)],scale=round(scale,6),dyes=list(dyes)))
        zones.append(area)

    room=0
    sides=(-1,1)
    area="01 · 风门"
    for sign in sides:
        a=radians(63)
        add(1438,sign*(3.8-1.89*cos(a)),-17.28+1.89*sin(a),.02,
            -90-sign*63,1.27,dyes=(7,18,0))

    area="02 · 石阶与讲道台"
    for i in range(5):
        # A clear 0.58 run between successive edges; the dais is the sixth rise.
        scale=1.47-i*.046
        add(2104,0,.13+.58*i+scale*.525,(i+1)*.25-.95*scale,90,scale)
    for sign in sides:
        add(2105,sign*2.005,5.135,.831,0,.833)
    add(7694,0,4.13,1.575,90,.825)
    add(19229,0,4.16,1.965,90,.55)
    for sign in sides:
        add(7575,sign*3.20,4.22,1.53,-90,.89)

    area="03 · 深渊池"
    add(11383,0,11.93,-2.125,45,1.22)
    add(15756,3.26,11.93,.038,0,1.17,ry=-90)

    for sign in sides:
        area="04 · 西上行廊" if sign<0 else "05 · 东上行廊"
        center=sign*8.31
        for i in range(2):
            add(23709,center,2.10+4.968*i,.038+1.96*i,-90,1,dyes=(33,0,0))
            # Actual stair treads end at local X=-3.982. The backing projects
            # another .62 beyond that point and cannot serve as a landing.
            add(2104,center,6.40+i*4.968,1.217+i*1.96,90,.83)
        for col in (8.31,13.59):
            add(2105,sign*col,14.398,3.102,0,1.084)
            for edge in sides:
                add(23560,sign*col+edge*2.13,12.23,-.01,0,.91,dyes=(33,0,0))
        # Sloping stone parapets flanking each stair. Both halves meet at mid-flight.
        for edge in sides:
            u=center+edge*2.36
            for i in range(2):
                add(2104,u,4.135+i*4.968,1.01+i*1.96,0,1.055,rx=degrees(atan2(1.96,4.968)))
            add(4023,u,1.64,.015,0,.83)
            add(4023,u,11.65,3.98,0,.76)
        add(2104,sign*5.91,14.45,3.94,0,1.07)
        add(2104,sign*13.54,11.97,3.94,90,1.06)
        add(2538,sign*13.43,15.42,3.985,-90,1.16)

    area="06 · 会众席"
    for i in range(5):
        y=-12.30 + i*2.37
        for sign in sides:
            add(859,sign*4.26,y,.08,90,1.21)
    area="07 · 中殿列柱"
    for sign in sides:
        for y in (-16,-11,-6,-1):
            for j in range(2):
                add(23560,sign*7.85,y,j*3.45,scale=.96,dyes=(33,0,0))

    room=1
    area="08 · 西静祷室"
    add(11380,-2.9,0,.055,0,1.27)
    for sign in sides:
        add(859,.60,sign*1.69,.07,180,.89)
        add(2538,-1.52,sign*4.35,.047,sign*-90,1.02)
    room=2
    area="09 · 东司祭室"
    for x in (-2.2,2.2):
        add(8984,x,4.6,.02,-90,.97)
    add(9042,3.56,-3.78,.044,90,1.04)
    add(9039,.70,-.20,.036,180,1.24)
    add(9053,2.37,-.20,.08,180,1.25)
    add(14622,.78,-.32,1.173,0,.70)
    add(1907,.56,.53,1.174,0,.68)
    add(2538,-.85,-4.08,.04,90,1.18)
    return dict(format="wow-housing-plan/1",build=build,entry=0,rooms=rooms,links=[[0,1],[0,2]],
                limits=[0,0,0],objects=objects), zones
