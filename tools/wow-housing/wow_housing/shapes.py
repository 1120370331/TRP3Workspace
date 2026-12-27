"""Original, deliberately schematic meshes. All sizes except room bounds are estimates."""
import math
import bpy
from .plan import DECOR, DYES, ROOMS, outline


def material(color):
    name = "WHP · " + color
    mat = bpy.data.materials.get(name)
    if not mat:
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = tuple((int(color[n:n + 2], 16) / 255) ** 2.2 for n in (0, 2, 4)) + (1,)
        mat.roughness = 0.68
    return mat


class Shape:
    def __init__(self):
        self.vertices, self.faces, self.slots = [], [], []

    def solid(self, poly, z, h, slot=0, taper=1):
        n = len(poly)
        start = len(self.vertices)
        cx, cy = (sum(p[k] for p in poly) / n for k in (0, 1))
        self.vertices.extend((x, y, z) for x, y in poly)
        self.vertices.extend((cx+(x-cx)*taper, cy+(y-cy)*taper, z+h) for x, y in poly)
        self.faces.append(tuple(reversed(range(start, start+n))))
        self.faces.append(tuple(range(start+n, start+2*n)))
        for k in range(n):
            i, j = start + k, start + (k+1) % n
            self.faces.append((i, j, j+n, i+n))
        self.slots.extend([slot] * (n + 2))

    def box(self, x, y, z, w, d, h, slot=0):
        a, b = w / 2, d / 2
        self.solid([(x-a, y-b), (x+a, y-b), (x+a, y+b), (x-a, y+b)], z, h, slot)

    def round(self, x, y, z, r, h, slot=0, taper=1, n=12):
        self.solid([(x + r * math.cos(i*math.tau/n), y + r * math.sin(i*math.tau/n))
                    for i in range(n)], z, h, slot, taper)

    def build(self, name, palette, factor=1):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(x * factor for x in v) for v in self.vertices], [], self.faces)
        for color in palette:
            mesh.materials.append(material(color))
        mesh.polygons.foreach_set("material_index", self.slots)
        mesh.update()
        return mesh


def floor(key):
    s = Shape()
    s.solid(outline(key), -.12, .12)
    return s.build("WHP · " + ROOMS[key]["name"], ["86a476" if key == 18 else "d1bfa4"])


def proxy(key, colors):
    tag = "WHP-%s-%s" % (key, "-".join(map(str, colors)))
    cached = bpy.data.meshes.get(tag)
    if cached and cached.get("whp_proxy") == tag:
        return cached
    entry = DECOR[key]
    name, sub = entry["name"], set(entry["sub"])
    s = Shape()
    box, cyl = s.box, s.round
    palette = ["99603e", "563932", "377673", "dfad55", "ebd8ae", "629061", "ffd47c"]
    if any(word in name for word in ("精灵", "辛多雷", "银月城")):
        palette[:3] = ["a64940", "643538", "397789"]
    if "石" in name:
        palette[:2] = ["8b8e8a", "575764"]

    def legs(w, d, h):
        for x in (-w/2+.08, w/2-.08):
            for y in (-d/2+.08, d/2-.08):
                box(x, y, 0, .11, .11, h, 1)

    if 1 in sub:
        w = 2.1 if any(word in name for word in ("长椅", "沙发", "双人")) else .9
        legs(w, .9, .62)
        box(0, 0, .61, w, .9, .14)
        box(0, 0, .75, w-.08, .82, .12, 2)
        if "凳" not in name:
            box(0, .39, .74, w, .12, .95)
            box(0, .31, 1, w-.21, .06, .5, 2)
            box(0, .39, 1.66, w+.08, .16, .1, 3)
    elif 2 in sub or 53 in sub:
        legs(1.7, 2.8, .38)
        box(0, 0, .35, 1.8, 2.9, .25)
        box(0, 0, .6, 1.7, 2.7, .22, 4)
        box(0, -.36, .8, 1.74, 2, .09, 2)
        box(0, .95, .82, 1.22, .49, .17, 4)
        box(0, 1.43, .4, 1.88, .16, 1.15, 1)
    elif 5 in sub:
        if "圆" in name:
            cyl(0, 0, 0, .65, .12, 1)
            cyl(0, 0, .12, .22, 1.03, 0)
            cyl(0, 0, 1.15, 1.2, .15, 0, n=24)
        else:
            w = 3.5 if "长桌" in name else 2.65
            legs(w-.1, 1.2, 1.15)
            box(0, 0, 1.05, w-.15, 1.16, .14, 1)
            box(0, 0, 1.15, w, 1.35, .15)
            box(0, 0, 1.3, .54, 1.37, .012, 2)
    elif 6 in sub and "箱" not in name or "书架" in name or "书柜" in name:
        box(0, .29, 0, 1.68, .08, 2.8, 1)
        for x in (-.8, .8):
            box(x, 0, 0, .12, .68, 2.8)
        for i in range(5):
            box(0, 0, .68*i, 1.72, .7, .1)
            if i < 4:
                for j in range(6):
                    box(-.62+j*.175, -.015, .68*i+.1, .16, .45, .35+(i+j)%3*.07, 2+(i+j)%4)
    elif 14 in sub or "毯" in name:
        if "圆" in name:
            for i, c in enumerate((1, 3, 2, 3, 2)):
                cyl(0, 0, i*.009, [2.3, 2.21, 2.12, .62, .51][i], .01, c, n=32)
        else:
            for i, c in enumerate((1, 3, 2)):
                box(0, 0, i*.01, 3.5-i*.22, 5.5-i*.22, .012, c)
    elif "壁炉" in name:
        for x in (-1, 1):
            box(x, 0, 0, .44, .9, 1.85)
        box(0, 0, 1.85, 2.78, 1.05, .25, 1)
        box(0, .35, 0, 2, .2, 1.85, 1)
        cyl(0, -.05, 0, .43, .95, 6, .07)
    elif sub & {3, 8, 12} or "画作" in name:
        h = 3 if 3 in sub else 2
        box(0, 0, 0, 1.65, .16, h, 1)
        box(0, -.1, .12, 1.44, .07, h-.24, 2)
        if 8 in sub:
            box(0, -.15, .12, .08, .08, h-.24, 3)
            box(0, -.15, h/2, 1.44, .08, .08, 3)
    elif sub & {25, 26, 27, 28, 52}:
        tree = 25 in sub
        if not tree:
            cyl(0, 0, 0, .32, .53, 0, 1.31)
            cyl(0, 0, .48, .46, .1, 3)
        cyl(0, 0, .05, .23 if tree else .075, 2 if tree else .8, 1, .8)
        for i in range(3):
            cyl(0, 0, (1.2+i*.82) if tree else (.5+i*.27), (1.58-i*.29) if tree else (.72-i*.15),
                1.85 if tree else .62, 5 if i % 2 == 0 else 2, .04, 8)
    elif sub & {16, 17, 18, 19, 21} or "灯" in name:
        z = 1.8 if 16 in sub else 0
        if z:
            cyl(0, 0, 0, .48, .16, 1)
            cyl(0, 0, .15, .09, z, 1)
        cyl(0, 0, z, .33, .12, 1)
        cyl(0, 0, z+.12, .26, .47, 6, 1, 8)
        cyl(0, 0, z+.59, .4, .24, 3, .2, 8)
        if 18 in sub:
            cyl(0, 0, z+.83, .05, 1.4, 1)
    elif "柱" in name:
        cyl(0, 0, 0, .55, 4.6, 0, 1, 8)
        for z in (0, 4.4):
            box(0, 0, z, 1.3, 1.3, .32, 1)
    elif sub & {4, 9, 10} or "墙" in name:
        box(0, 0, 0, 3, .34, 3)
        for z in (0, 2.89):
            box(0, 0, z, 3.06, .42, .13, 1)
    elif 13 in sub or "瓶" in name:
        cyl(0, 0, 0, .3, .38, 2, .8)
        cyl(0, 0, .38, .24, .19, 3, .42)
        cyl(0, 0, .57, .1, .12, 2)
    else:
        box(0, 0, 0, 1.25, .92, .9)
        for z in (.06, .76):
            box(0, 0, z, 1.3, .97, .09, 1)
        box(0, -.49, .6, .18, .06, .22, 3)
    for i, dye in enumerate(colors):
        if dye:
            palette[i] = DYES[dye]["color"]
    mesh = s.build(tag, palette, (1, .46, .8, 1, 1.22, 1.6)[entry["size"]])
    mesh["whp_proxy"] = tag
    return mesh
