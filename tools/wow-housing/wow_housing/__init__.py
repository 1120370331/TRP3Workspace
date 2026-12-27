# SPDX-License-Identifier: GPL-3.0-or-later
from collections import Counter
from functools import lru_cache
import math
from pathlib import Path
from zipfile import BadZipFile

import bpy
from bpy.props import (BoolProperty, CollectionProperty, EnumProperty, FloatProperty, FloatVectorProperty,
                       IntProperty, PointerProperty, StringProperty)
from bpy.types import Mesh, Object, Operator, Panel, PropertyGroup
from bpy_extras.io_utils import ExportHelper, ImportHelper
from mathutils import Matrix, Vector

from . import illustrate, plan, preview, scene, sources, studio, studio_format as wire

SEARCH = lru_cache(maxsize=24)(plan.find)
PAGE = 6
ERRORS = (ValueError, OSError, BadZipFile, RuntimeError, KeyError, TypeError, RecursionError, OverflowError)


class WHP_Preferences(bpy.types.AddonPreferences):
    bl_idname = __package__
    local_models: BoolProperty(name="使用本机魔兽模型", default=True)
    game_dir: StringProperty(name="魔兽目录", subtype="DIR_PATH", default=preview.detect_root())
    texture_cap: EnumProperty(name="贴图长边", default="1024",
                              items=[(str(i), str(i), "") for i in (256, 512, 1024, 2048)])

    def draw(self, context):
        self.layout.prop(self, "local_models")
        self.layout.prop(self, "game_dir")
        self.layout.prop(self, "texture_cap")


def reset_page(self, context):
    self.page = 0


def is_room(self, obj):
    return obj.get("whp_room") in plan.ROOMS


class WHP_PG_binding(PropertyGroup):
    mesh: PointerProperty(type=Mesh)


class WHP_PG_link(PropertyGroup):
    a: PointerProperty(type=Object)
    b: PointerProperty(type=Object)


class WHP_PG_hidden(PropertyGroup):
    obj: PointerProperty(type=Object)


class WHP_PG_settings(PropertyGroup):
    studio_title: StringProperty(name="布景标题", default="Blender 布景")
    studio_background: IntProperty(name="背景 FileDataID", min=0)
    studio_color: FloatVectorProperty(name="底色", subtype="COLOR", min=0, max=1, default=(.23,)*3)
    studio_kind: EnumProperty(name="模型类型", items=[("fileID", "FileDataID", "M2 模型文件"),
                                                    ("creatureDisplayID", "DisplayID", "生物显示 ID")])
    studio_id: IntProperty(name="模型 ID", min=1, default=198115)
    studio_geometry: BoolProperty(name="包含建筑和自建网格", default=True,
        description="将 WMO、房间组件、普通网格按三角面和原生贴图导出为静态布景")
    studio_faces: IntProperty(name="每种自建网格面数", min=12, max=6000, default=512)
    studio_texture: IntProperty(name="贴图 FileDataID", min=0, description="0 使用材质自带的魔兽贴图或底色")
    entry: PointerProperty(name="入口房间", type=Object, poll=is_room)
    destination: PointerProperty(name="另一端", type=Object, poll=is_room)
    links: CollectionProperty(type=WHP_PG_link)
    hidden: CollectionProperty(type=WHP_PG_hidden)
    level: IntProperty(name="新房楼层", default=1, min=-32768, max=32767)
    height: FloatProperty(name="参考层高", default=7, min=.1)
    direction: EnumProperty(name="扩建方向", items=[("E", "东 +X", ""), ("W", "西 -X", ""),
                                                      ("N", "北 +Y", ""), ("S", "南 -Y", "")])
    room: PointerProperty(name="目标房间", type=Object, poll=is_room)
    room_type: EnumProperty(name="房型", default="7",
                            items=[(str(k), r["name"], f"房间预算 {r['cost']}") for k, r in plan.ROOMS.items()])
    query: StringProperty(name="搜索", description="中英文名称、风格、家具 / 物品 / 模型 ID", update=reset_page)
    sub: EnumProperty(name="分类", update=reset_page,
                      items=[("0", "全部分类", "")] + [(str(k), v, "") for k, v in plan.SUB.items()])
    previous: BoolProperty(name="仅 12.1.5", description="只显示 12.1.5.70961 常规条目", default=True, update=reset_page)
    extra: BoolProperty(name="含待核实", description="包含带 0x80 标记的具名记录，可能无法在游戏内取得", update=reset_page)
    dyeable: BoolProperty(name="可染色", update=reset_page)
    cursor: BoolProperty(name="在 3D 游标处添加", description="关闭时放在目标房间中心")
    page: IntProperty(min=0)
    key: IntProperty(default=494)
    dye: EnumProperty(name="染料", items=[("0", "还原本槽", "")] +
                      [(str(k), v["name"], str(k)) for k, v in plan.DYES.items()])
    step: FloatProperty(name="网格间隔", default=.25, min=.001, max=100)
    indoor: IntProperty(name="室内上限", min=0)
    outdoor: IntProperty(name="室外上限", min=0)
    room_budget: IntProperty(name="房间上限", min=0)
    stock: StringProperty(options={"HIDDEN"})
    bindings: CollectionProperty(type=WHP_PG_binding)


def inventory(p):
    return plan.inventory_from_text(p.stock) if p.stock else {}


def target(context):
    r = context.scene.whp.room
    plan.require(r is not None and r.name in context.scene.objects and is_room(None, r), "请先选择目标房间或地块")
    return r


class Command:
    bl_options = {"REGISTER", "UNDO"}

    @classmethod
    def poll(cls, context):
        return context.mode == "OBJECT"

    def execute(self, context):
        try:
            self.run(context, context.scene.whp)
        except ERRORS as exc:
            self.report({"ERROR"}, str(exc))
            return {"CANCELLED"}
        return {"FINISHED"}


class WHP_OT_room(Command, Operator):
    bl_idname = "whp.room"
    bl_label = "在游标处添加房间"
    bl_description = "按游标位置加上指定楼层的高度偏移，生成近似地面"

    def run(self, context, p):
        location = context.scene.cursor.location.copy()
        if p.room_type != "18":
            location.z += (p.level - 1) * p.height
        scene.activate(context, scene.create_room(context.scene, int(p.room_type), location))


class WHP_OT_connect(Command, Operator):
    bl_idname = "whp.connect"
    bl_label = "规划房间通道"
    action: EnumProperty(items=[(k, k, "") for k in ("ADD", "REMOVE", "EXTEND", "LEVEL", "DEMO", "SOLO", "SHOW")])
    index: IntProperty()

    def run(self, context, p):
        if self.action == "DEMO":
            open_design(context, scene.townhouse())
            return
        if self.action == "REMOVE":
            p.links.remove(self.index)
            return
        if self.action in ("SOLO", "SHOW"):
            layer = context.view_layer
            for item in p.hidden:
                if item.obj and item.obj.name in layer.objects:
                    item.obj.hide_set(False, view_layer=layer)
            p.hidden.clear()
            if self.action == "SOLO":
                matches = []
                for o in list(layer.objects):
                    room = o if "whp_room" in o else o.parent if "whp_decor" in o or "whp_fixture" in o else None
                    if not room or "whp_room" not in room:
                        continue
                    if room.whp_floor == self.index and room["whp_room"] != 18:
                        if room == o:
                            matches.append(room)
                    elif not o.hide_get(view_layer=layer):
                        p.hidden.add().obj = o
                for item in p.hidden:
                    item.obj.hide_set(True, view_layer=layer)
                p.level = self.index
                if matches and p.room not in matches:
                    p.room = matches[0]
            return
        a = target(context)
        rooms, rows, pairs, _ = scene.room_data(context.scene)
        i = rooms.index(a)
        if self.action == "LEVEL":
            plan.require(a["whp_room"] != 18, "室外不分楼层")
            a.location.z += (p.level - a.whp_floor) * p.height
            a.whp_floor = p.level
            return
        if self.action == "EXTEND":
            key = int(p.room_type)
            plan.check_link(rows + [dict(id=key, floor=p.level)], i, len(rows))
            axis = 0 if p.direction in ("E", "W") else 1
            sign = 1 if p.direction in ("E", "N") else -1
            position = a.matrix_world.translation.copy()
            extent = max(sign*(a.matrix_world @ Vector(v))[axis] for v in a.bound_box)
            position[axis] = sign * (extent + plan.ROOMS[key]["size"][axis]/2)
            position.z += (p.level - a.whp_floor) * p.height
            b = scene.create_room(context.scene, key, position)
            scene.activate(context, b)
        else:
            b = p.destination
            plan.require(b in rooms, "请选择通道另一端")
            j = rooms.index(b)
            plan.check_link(rows, i, j)
            plan.require([i, j] not in pairs and [j, i] not in pairs, "已有通道")
        edge = p.links.add()
        edge.a, edge.b = a, b


class WHP_OT_pick(Command, Operator):
    bl_idname = "whp.pick"
    bl_label = "查看家具"
    key: IntProperty()
    add: BoolProperty(default=False)

    def run(self, context, p):
        plan.require(self.key in plan.DECOR, "未知家具")
        p.key = self.key
        if self.add:
            r = target(context)
            position = r.matrix_world.inverted() @ context.scene.cursor.location if p.cursor else (0, 0, 0)
            step = max((o.whp_step for o in scene.furniture(context.scene)), default=0) + 1
            obj = scene.create_piece(context.scene, r, self.key, position, step)
            scene.activate(context, obj)
            if preview.enabled():
                preview.show_textures(context)


class WHP_OT_page(Operator):
    bl_idname = "whp.page"
    bl_label = "翻页"
    index: IntProperty()

    def execute(self, context):
        context.scene.whp.page = self.index
        return {"FINISHED"}


class WHP_OT_edit(Command, Operator):
    bl_idname = "whp.edit"
    bl_label = "调整所选家具"
    action: EnumProperty(items=[(k, k, "") for k in ("MOVE", "SNAP", "GROUND", "DYE", "ROTATE", "RESET")])
    channel: IntProperty(min=0, max=2)

    def run(self, context, p):
        selected = [o for o in context.selected_objects if o.get("whp_decor") in plan.DECOR]
        plan.require(selected, "请先选中家具")
        if self.action == "MOVE":
            r = target(context)
            inverse = r.matrix_world.inverted()
        if self.action == "DYE":
            selected = [o for o in selected if self.channel in plan.catalog(p.previous)[o["whp_decor"]]["slots"]]
            plan.require(selected, "所选家具没有该染色槽")
        for o in selected:
            if self.action == "MOVE":
                local = inverse @ o.matrix_world
                o.parent = r
                o.matrix_parent_inverse = Matrix.Identity(4)
                o.matrix_basis = local
            elif self.action == "SNAP":
                o.location = [round(v / p.step) * p.step for v in o.location]
            elif self.action == "GROUND":
                o.location.z = 0
            elif self.action == "ROTATE":
                o.rotation_euler.z += math.pi / 2
            elif self.action == "RESET":
                o.scale = (1,) * 3
            elif self.action == "DYE":
                dyes = list(o["whp_dyes"])
                dyes[self.channel] = int(p.dye)
                o["whp_dyes"] = dyes
                if o.data.get("whp_proxy"):
                    o.data = scene.mesh_for(context.scene, o["whp_decor"], dyes)
        if self.action == "DYE":
            self.report({"INFO"}, f"已更新 {len(selected)} 件家具的染色计划")


class WHP_OT_mesh(Command, Operator):
    bl_idname = "whp.mesh"
    bl_label = "更新目录模型"
    bl_description = "使用当前普通网格的局部数据，替换本场景同 ID 家具的预览。原物体不列入清单"
    clear: BoolProperty(default=False)

    def run(self, context, p):
        name = str(p.key)
        if self.clear:
            idx = p.bindings.find(name)
            if idx >= 0:
                p.bindings.remove(idx)
        else:
            o = context.active_object
            plan.require(o and o.type == "MESH" and "whp_decor" not in o and "whp_room" not in o,
                         "请选中自行准备的普通网格物体")
            binding = p.bindings.get(name) or p.bindings.add()
            binding.name = name
            binding.mesh = o.data
        for o in scene.furniture(context.scene):
            if o["whp_decor"] == p.key:
                o.data = scene.mesh_for(context.scene, p.key, o["whp_dyes"])


class WHP_OT_refresh(Command, Operator):
    bl_idname = "whp.refresh"
    bl_label = "更新场景模型"
    bl_description = "按当前目录与模型设置更新全部家具体，保留位置、角度和缩放"

    def run(self, context, p):
        objects = list(scene.furniture(context.scene))
        meshes = [scene.mesh_for(context.scene, o["whp_decor"], o["whp_dyes"]) for o in objects]
        for o, mesh in zip(objects, meshes):
            o.data = mesh
        if preview.enabled():
            preview.show_textures(context)
        self.report({"INFO"}, f"已更新 {len(objects)} 件家具")


class WHP_OT_exchange(Command, Operator):
    bl_idname = "whp.exchange"
    bl_label = "家宅数据交换"
    kind: EnumProperty(items=[(k, k, "") for k in ("WHP1", "ADT", "TRP3", "STOCK", "BUDGET", "CLEAR")])

    def run(self, context, p):
        wm = context.window_manager
        if self.kind == "CLEAR":
            p.stock = ""
        elif self.kind == "BUDGET":
            p.indoor, p.outdoor, p.room_budget = plan.budget_text(wm.clipboard)
            self.report({"INFO"}, "已同步室内、室外及房间上限")
        elif self.kind == "STOCK":
            data = plan.inventory_from_text(wm.clipboard)
            p.stock = wm.clipboard.strip()
            self.report({"INFO"}, f"已覆盖库存快照，共 {len(data)} 种")
        else:
            data = scene.snapshot(context)
            plan.require(data["objects"], "请先添加家具")
            if self.kind == "TRP3":
                wm.clipboard = scene.studio_text(data)
            elif self.kind == "WHP1":
                wm.clipboard = plan.guide_text(data)
            else:
                wm.clipboard = plan.adt_text(plan.counts(data, {}))
            self.report({"INFO"}, self.kind + " 已复制，非暴雪分享码")


class WHP_OT_export(Command, Operator, ExportHelper):
    bl_idname = "whp.export"
    bl_label = "导出复刻包"
    filename_ext = ".zip"
    pictures: BoolProperty(name="渲染家具缩略图和房间预览", default=True)
    merchants: BoolProperty(name="附上 Home Bound 商人坐标（若已安装）", default=True)
    filter_glob: StringProperty(default="*.zip", options={"HIDDEN"})

    def run(self, context, p):
        bounds = []
        data = scene.snapshot(context, bounds)
        try:
            studio = {"TRP3-layout.json": scene.studio_text(data)}
        except ValueError as exc:
            studio = {"TRP3-未生成预览.txt": str(exc)}
        art = illustrate.pictures(context.scene) if self.pictures else None
        prefs = preview.preferences()
        vendors = []
        if self.merchants and prefs:
            vendors = sources.merchants(prefs.game_dir, plan.entries(data), {o["id"] for o in data["objects"]})
        plan.write_bundle(self.filepath, data, inventory(p), bounds, studio, art, vendors)
        graph = plan.structure(data["rooms"], data["links"], data["entry"])
        warnings = [f"{label}超出 {n-limit}" for label, n, limit in
                    zip(plan.LIMIT_LABELS, plan.budgets(data), data["limits"]) if limit and n > limit]
        if graph["disconnected"]:
            warnings.append(f"{len(graph['disconnected'])} 间未连通")
        if warnings:
            self.report({"WARNING"}, "已导出草案 · " + " / ".join(warnings))
            return
        self.report({"INFO"}, f"已导出 {len(data['objects'])} 件家具及复刻图")


def open_design(context, data):
    # Always isolate imports from existing user work and inventory.
    old = context.window.scene
    new = bpy.data.scenes.new("家宅 · " + data["rooms"][0]["name"])
    try:
        room = scene.populate(new, data)
        context.window.scene = new
        scene.activate(context, room)
        if preview.enabled():
            preview.show_textures(context)
    except Exception:
        context.window.scene = old
        for o in list(new.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.scenes.remove(new)
        raise


class WHP_OT_import(Command, Operator, ImportHelper):
    bl_idname = "whp.load"
    bl_label = "在新场景打开复刻包"
    filter_glob: StringProperty(default="*.zip;*.json", options={"HIDDEN"})

    def run(self, context, p):
        open_design(context, plan.read_plan(self.filepath))


class WHP_OT_example(Command, Operator):
    bl_idname = "whp.example"
    bl_label = "打开示例 · 壁炉茶室"
    bl_description = "创建独立的示例场景，不删除当前场景"

    def run(self, context, p):
        open_design(context, scene.example())


class WHP_OT_new(Command, Operator):
    bl_idname = "whp.new"
    bl_label = "新建设计"
    bl_description = "以所选房型新建独立场景，保留原场景"

    def run(self, context, p):
        key = int(p.room_type)
        open_design(context, dict(format=plan.FORMAT, build=plan.DATA["previous" if p.previous else "build"],
                                  rooms=[dict(id=key, name=plan.ROOMS[key]["name"], pos=[0]*3, rot=[0]*3)],
                                  objects=[]))
        context.scene.whp.room_type = str(key)


def export_scene(context, operator):
    stats = {}
    text = studio.snapshot(context, stats)
    operator.report({"INFO"}, f"{stats['models']} 个原生模型 · {stats['meshes']} 个布景 · "
                    f"{stats['faces']} 面 · 简化 {stats['reduced']} 种 · {len(text.encode())} 字节")
    return text


class WHP_OT_studio(Command, Operator):
    bl_idname = "whp.studio"
    bl_label = "摄影工坊"
    action: StringProperty()

    def run(self, context, p):
        target, obj = context.scene, context.active_object
        if self.action == "COPY":
            context.window_manager.clipboard = export_scene(context, self)
        elif self.action == "CHECK":
            export_scene(context, self)
        elif self.action in ("STATIC", "NATIVE"):
            wire.require(obj and obj.type == "MESH", "请选择网格物体")
            obj["trp3_static"] = self.action == "STATIC"
            obj["trp3_texture"] = p.studio_texture if obj["trp3_static"] else 0
        elif self.action == "PASTE":
            report_scene(self, context, wire.decode(context.window_manager.clipboard))
        elif self.action == "ADD":
            m = dict(source=dict(kind=p.studio_kind, id=p.studio_id), name=f"{p.studio_kind} {p.studio_id}",
                     position=scene.studio_xyz(target.cursor.location), rotation=dict(x=0, y=0, z=0),
                     animation=0, poseTime=0, scale=1, equipment=[])
            new = studio.load_model(target, m, {})
            scene.activate(context, new)
            preview.show_textures(context)
            if not new.data:
                self.report({"WARNING"}, "缺少可用本机模型，已用线框占位，游戏按原 ID 加载")
        elif self.action == "BIND":
            wire.require(obj and obj.type in ("MESH", "EMPTY") and
                         not any(k in obj for k in ("whp_room", "whp_decor", "whp_fixture", "trp3_id")),
                         "请选择未绑定的普通网格或空物体")
            obj["trp3_kind"], obj["trp3_id"] = p.studio_kind, p.studio_id
        elif self.action == "UNBIND":
            wire.require(obj and "trp3_id" in obj, "请选择已绑定物体")
            for key in ("id", "kind", "preview", "equipment", "animation", "pose", "name", "label"):
                if "trp3_"+key in obj:
                    del obj["trp3_"+key]
        elif self.action == "CAMERA":
            wire.require(obj and obj.type == "CAMERA", "请选中摄像机")
            target.camera = obj
        elif self.action == "VIEW":
            view = context.space_data.region_3d
            wire.require(view.view_perspective == "PERSP", "请先切换到用户透视视图")
            c = dict(studio.DEFAULT_CAMERA)
            c["fov"] = 2 * math.atan(1 / view.window_matrix[1][1])
            wire.camera(c)
            cam = studio.make_camera(target, "摄影机位", c)
            cam.matrix_world = view.view_matrix.inverted()
            target.camera = cam
            scene.activate(context, cam)
            view.view_perspective = "CAMERA"
        elif self.action == "BACKGROUND":
            wire.require(target.camera, "请先设置主摄像机")
            wire.require(not p.studio_background or preview.enabled(), "请先启用本机魔兽模型")
            try:
                studio.set_background(target)
            except studio.PREVIEW_ERRORS as exc:
                raise ValueError(f"无法加载背景贴图 · {exc}") from exc
            context.space_data.region_3d.view_perspective = "CAMERA"


def report_scene(operator, context, data):
    missing, bg, textures = studio.open_scene(context, data)
    count = len(data["scene"].get("geometry", {}).get("instances", []))
    message = f"已打开 {len(data['scene']['models'])} 件模型、{count} 件布景 · {missing} 件线框 · {textures} 张贴图未加载"
    operator.report({"WARNING" if missing or bg or textures else "INFO"}, message + (" · 背景未加载" if bg else ""))


class WHP_OT_studio_load(Command, Operator, ImportHelper):
    bl_idname = "whp.studio_load"
    bl_label = "打开场景或魔兽存档"
    filter_glob: StringProperty(default="*.json;*.lua", options={"HIDDEN"})

    def run(self, context, p):
        report_scene(self, context, wire.read(self.filepath))


class WHP_OT_studio_save(Command, Operator, ExportHelper):
    bl_idname = "whp.studio_save"
    bl_label = "保存场景 JSON"
    filename_ext = ".json"

    def run(self, context, p):
        Path(self.filepath).write_text(export_scene(context, self), encoding="utf-8")


class WHP_OT_studio_bridge(Command, Operator):
    bl_idname = "whp.studio_bridge"
    bl_label = "写入正式服 TRP3StudioBridge 插件"
    bl_options = {"REGISTER"}
    install_only: BoolProperty(default=False)

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def run(self, context, p):
        prefs = preview.preferences()
        wire.require(prefs and prefs.game_dir, "请先配置魔兽目录")
        wire.write_inbox(bpy.path.abspath(prefs.game_dir), "" if self.install_only else export_scene(context, self))
        self.report({"INFO"}, "首次安装请重启游戏并启用插件，更新布景后 /reload 再从工坊文件菜单读取")


class BasePanel:
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "家宅"


class WHP_PT_studio(BasePanel, Panel):
    bl_label = "TRP3 · 摄影工坊"
    bl_category = "摄影工坊"

    def draw(self, context):
        ui, target, obj = self.layout, context.scene, context.active_object
        p = target.whp
        ui.prop(p, "studio_title")
        ui.label(text="原生模型按 ID 加载 · 建筑按网格绘制")
        box = ui.box()
        box.prop(p, "studio_kind", expand=True)
        box.prop(p, "studio_id")
        row = box.row(align=True)
        row.operator("whp.studio", text="添加到游标", icon="ADD").action = "ADD"
        if obj and "trp3_id" in obj:
            row.operator("whp.studio", text="解除绑定").action = "UNBIND"
            box.label(text=f"{obj['trp3_kind']} {obj['trp3_id']}")
        else:
            row.operator("whp.studio", text="绑定所选物体").action = "BIND"
        box = ui.box()
        box.prop(p, "studio_geometry")
        if p.studio_geometry:
            box.prop(p, "studio_faces")
            if obj and obj.type == "MESH":
                box.prop(p, "studio_texture")
                row = box.row(align=True)
                row.operator("whp.studio", text="所选按网格导出").action = "STATIC"
                row.operator("whp.studio", text="恢复自动识别").action = "NATIVE"
                if obj.get("trp3_static"):
                    box.label(text=f"网格模式 · 贴图 {obj.get('trp3_texture') or '使用材质'}")
        box.operator("whp.studio", text="检查布景与导出大小").action = "CHECK"
        box = ui.box()
        box.prop(target, "camera", text="主机位")
        row = box.row(align=True)
        row.operator("whp.studio", text="从视图创建", icon="CAMERA_DATA").action = "VIEW"
        row.operator("whp.studio", text="所选设为主机位").action = "CAMERA"
        try:
            w, h = studio.dimensions(target)
            box.label(text=f"输出 {w} × {h} · 其他摄像机作为备用机位")
        except ValueError as exc:
            box.label(text=str(exc), icon="ERROR")
        box.prop(p, "studio_color")
        box.prop(p, "studio_background")
        box.operator("whp.studio", text="在相机视图预览背景").action = "BACKGROUND"
        row = ui.row(align=True)
        row.operator("whp.studio", text="复制场景码", icon="COPYDOWN").action = "COPY"
        row.operator("whp.studio", text="粘贴到新场景").action = "PASTE"
        ui.operator("whp.studio_load", icon="IMPORT")
        ui.operator("whp.studio_save", icon="EXPORT")
        ui.operator("whp.studio_bridge", text="安装文件桥接插件").install_only = True
        ui.operator("whp.studio_bridge", text="写入魔兽 · 替换收件箱").install_only = False


class WHP_PT_rooms(BasePanel, Panel):
    bl_label = "家宅设计 · 房间与地块"

    def draw(self, context):
        ui, p = self.layout, context.scene.whp
        prefs = preview.preferences()
        if prefs:
            ui.prop(prefs, "local_models")
            if prefs.local_models:
                ui.prop(prefs, "game_dir", text="")
            else:
                ui.label(text="草稿简模 · 尺寸不准确", icon="INFO")
            ui.operator("whp.refresh", icon="FILE_REFRESH")
        row = ui.row(align=True)
        row.operator("whp.new", icon="ADD")
        row.operator("whp.example", text="示例茶室", icon="SCENE_DATA")
        ui.prop(p, "room_type", text="")
        r = plan.ROOMS[int(p.room_type)]
        ui.label(text="约 %.2f × %.2f × %.2f" % tuple(r["size"]))
        ui.operator("whp.room", icon="ADD")
        ui.prop(p, "room")
        ui.prop(p, "cursor")
        shading = context.space_data.shading
        if shading.type == "SOLID":
            ui.prop(shading, "color_type", text="视图颜色")


class WHP_PT_layout(BasePanel, Panel):
    bl_label = "楼层与通道"
    bl_options = {"DEFAULT_CLOSED"}

    def draw(self, context):
        ui, p = self.layout, context.scene.whp
        ui.operator("whp.connect", text="打开双层示例").action = "DEMO"
        levels = sorted({r.whp_floor for r in scene.room_list(context.scene) if r["whp_room"] != 18})
        if len(levels) > 1 or p.hidden:
            ui.label(text="分层查看 · 导出仍包含整宅")
            grid = ui.grid_flow(columns=3, align=True)
            grid.operator("whp.connect", text="全部").action = "SHOW"
            for level in levels:
                op = grid.operator("whp.connect", text=f"{level}F")
                op.action, op.index = "SOLO", level
        ui.prop(p, "entry")
        ui.prop(p, "room")
        row = ui.row(align=True)
        row.prop(p, "level", text="楼层")
        row.prop(p, "height", text="层高")
        if p.room:
            ui.operator("whp.connect", text=f"将目标房间从 {p.room.whp_floor}F 移至 {p.level}F").action = "LEVEL"
        ui.prop(p, "room_type", text="")
        row = ui.row(align=True)
        row.prop(p, "direction", text="")
        row.operator("whp.connect", text="扩建并相连").action = "EXTEND"
        ui.prop(p, "destination")
        ui.operator("whp.connect", text="连接已有房间").action = "ADD"
        for idx, edge in enumerate(p.links):
            row = ui.row(align=True)
            if edge.a and edge.b:
                row.label(text=f"{edge.a.whp_floor}F {edge.a.name} ↔ {edge.b.whp_floor}F {edge.b.name}")
            else:
                row.label(text="端点丢失，请移除此连接", icon="ERROR")
            op = row.operator("whp.connect", text="", icon="X")
            op.action, op.index = "REMOVE", idx
        _, rows, pairs, start = scene.room_data(context.scene)
        try:
            graph = plan.structure(rows, pairs, start)
            for message in graph["issues"]:
                ui.label(text=message, icon="ERROR")
            for i in graph["disconnected"]:
                ui.label(text=rows[i]["name"] + " 未连通", icon="ERROR")
            if not graph["disconnected"] and graph["entry"] is not None:
                ui.label(text="室内通道已连通", icon="CHECKMARK")
        except ValueError as exc:
            ui.label(text=str(exc), icon="ERROR")


class WHP_PT_catalog(BasePanel, Panel):
    bl_label = "家具目录"

    def draw(self, context):
        ui, p = self.layout, context.scene.whp
        ui.prop(p, "query", text="", icon="VIEWZOOM")
        row = ui.row(align=True)
        row.prop(p, "sub", text="")
        row.prop(p, "dyeable", toggle=True)
        row = ui.row()
        row.prop(p, "previous")
        if not p.previous:
            row.prop(p, "extra")
        keys = SEARCH(p.query.strip(), int(p.sub), p.previous, p.extra, p.dyeable)
        pages = max(1, math.ceil(len(keys)/PAGE))
        index = min(p.page, pages-1)
        row = ui.row(align=True)
        row.operator("whp.page", icon="TRIA_LEFT", text="").index = (index - 1) % pages
        row.label(text=f"{index+1} / {pages}   ·   {len(keys)} 种")
        row.operator("whp.page", icon="TRIA_RIGHT", text="").index = (index + 1) % pages
        for key in keys[index*PAGE:(index+1)*PAGE]:
            d = plan.catalog(p.previous)[key]
            row = ui.row(align=True)
            row.operator("whp.pick", text=("? " if d["extra"] else "") + d["name"], depress=key == p.key).key = key
            op = row.operator("whp.pick", text="", icon="ADD")
            op.key, op.add = key, True
        if not keys:
            ui.label(text="没有匹配，试试其他名称或版本", icon="INFO")
            return
        if p.key not in keys:
            return
        box = ui.box()
        d = plan.catalog(p.previous)[p.key]
        box.label(text=d["name"] + f"  ·  #{p.key}")
        box.label(text=f"物品 {d['item']}   预算 {d['cost']}")
        box.label(text=f"模型 {d['file']}  ·  {len(d['slots'])} 个染色槽")
        if d["extra"]:
            box.label(text="待核实，可能不可获取", icon="ERROR")
        custom = p.bindings.get(str(p.key))
        if custom and custom.mesh:
            box.operator("whp.mesh", text="解除绑定 · " + custom.mesh.name).clear = True
        else:
            box.operator("whp.mesh", text="绑定当前自备网格", icon="MESH_DATA")


class WHP_PT_edit(BasePanel, Panel):
    bl_label = "所选家具"

    def draw(self, context):
        ui, p = self.layout, context.scene.whp
        obj = context.active_object
        if not obj or obj.get("whp_decor") not in plan.DECOR:
            ui.label(text="选中家具后可调整、染色", icon="INFO")
            return
        key = obj["whp_decor"]
        d = plan.catalog(p.previous)[key]
        ui.label(text=d["name"] + f"   #{key}")
        if obj.data.get("whp_client"):
            ui.label(text=f"客户端模型 {obj.data['whp_client']}", icon="CHECKMARK")
            ui.label(text="原始贴图 · 染色只记录方案")
        elif obj.data.get("whp_proxy"):
            ui.label(text="示意简模 · 尺寸待校准", icon="INFO")
        else:
            ui.label(text="自备网格 · 染色只记录方案")
        ui.prop(obj, "whp_step")
        ui.prop(obj, "location")
        ui.prop(obj, "rotation_euler")
        ui.prop(obj, "scale", text="等比缩放 S")
        row = ui.row(align=True)
        for action, title in (("GROUND", "落地"), ("ROTATE", "转 90°"), ("RESET", "原比例")):
            row.operator("whp.edit", text=title).action = action
        row = ui.row(align=True)
        row.prop(p, "step", text="间隔")
        row.operator("whp.edit", text="对齐网格").action = "SNAP"
        ui.operator("whp.edit", text="转入目标房间 · 保持位置").action = "MOVE"
        if d["slots"]:
            ui.prop(p, "dye")
            for c in d["slots"]:
                current = plan.DYES.get(obj["whp_dyes"][c], {}).get("name", "原色")
                op = ui.operator("whp.edit", text=f"应用至槽 {c+1} · 当前 {current}")
                op.action, op.channel = "DYE", c


class WHP_PT_budget(BasePanel, Panel):
    bl_label = "预算与备料"

    def draw(self, context):
        ui, p = self.layout, context.scene.whp
        required = Counter()
        costs = Counter()
        for r in scene.room_list(context.scene):
            costs["room_budget"] += plan.ROOMS.get(r["whp_room"], {}).get("cost", 0)
        for obj in scene.furniture(context.scene):
            key = obj["whp_decor"]
            required[key] += 1
            outside = obj.parent and obj.parent.get("whp_room") == 18
            costs["outdoor" if outside else "indoor"] += plan.catalog(p.previous).get(key, {}).get("cost", 0)
        ui.label(text=f"{sum(required.values())} 件 · {len(required)} 种　上限 0 表示不检查")
        for attr, title in (("indoor", "室内"), ("outdoor", "室外"), ("room_budget", "房间")):
            row = ui.row()
            row.alert = 0 < getattr(p, attr) < costs[attr]
            row.label(text=f"{title} {costs[attr]}")
            row.prop(p, attr, text="上限")
            if getattr(p, attr):
                left = getattr(p, attr) - costs[attr]
                ui.label(text=f"{title}剩余 {left}" if left >= 0 else f"{title}超出 {-left}",
                         icon="CHECKMARK" if left >= 0 else "ERROR")
        ui.operator("whp.exchange", text="粘贴家宅上限 WHB1").kind = "BUDGET"
        stock = inventory(p)
        missing = sum(max(0, n-stock[k]) for k, n in required.items() if k in stock)
        unknown = sum(k not in stock for k in required)
        ui.label(text=f"已知缺 {missing} 件 · 库存未知 {unknown} 种")
        row = ui.row(align=True)
        row.operator("whp.exchange", text="粘贴库存 WHI1").kind = "STOCK"
        if stock:
            row.operator("whp.exchange", text="清空").kind = "CLEAR"
        for k, n in required.most_common(6):
            ui.label(text=f"{plan.catalog(p.previous).get(k, {}).get('name', k)} × {n}　可用 {stock.get(k, '?')}")
        if len(required) > 6:
            ui.label(text="完整清单见复刻包")


class WHP_PT_export(BasePanel, Panel):
    bl_label = "复刻与交换"

    def draw(self, context):
        ui = self.layout
        ui.operator("whp.export", icon="EXPORT")
        ui.operator("whp.load", icon="IMPORT")
        ui.operator("whp.exchange", text="复制游戏指引 · /wplan").kind = "WHP1"
        ui.operator("whp.exchange", text="复制 ADT 临时板清单").kind = "ADT"
        ui.operator("whp.studio", text="复制摄影工坊完整场景").action = "COPY"
        ui.operator("whp.exchange", text="复制旧版实验布局").kind = "TRP3"
        ui.label(text="手动摆放 · 非暴雪分享码", icon="INFO")


CLASSES = (WHP_Preferences, WHP_PG_binding, WHP_PG_link, WHP_PG_hidden, WHP_PG_settings, WHP_OT_room, WHP_OT_pick, WHP_OT_page, WHP_OT_edit,
           WHP_OT_mesh, WHP_OT_exchange, WHP_OT_export, WHP_OT_import, WHP_OT_example, WHP_OT_new,
           WHP_OT_refresh, WHP_OT_connect, WHP_OT_studio, WHP_OT_studio_load, WHP_OT_studio_save,
           WHP_OT_studio_bridge, WHP_PT_studio, WHP_PT_rooms, WHP_PT_layout, WHP_PT_catalog, WHP_PT_edit, WHP_PT_budget, WHP_PT_export)


def register():
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    bpy.types.Scene.whp = PointerProperty(type=WHP_PG_settings)
    bpy.types.Object.whp_floor = IntProperty(name="楼层", default=1, min=-32768, max=32767)
    bpy.types.Object.whp_step = IntProperty(name="摆放顺序", default=1, min=1)


def unregister():
    preview.close()
    del bpy.types.Object.whp_step
    del bpy.types.Object.whp_floor
    del bpy.types.Scene.whp
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)
    SEARCH.cache_clear()
