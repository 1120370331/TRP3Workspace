# 原生三维模型与可交易场景截图

ItemGame 0.7.0 增加两个可选包，0.7.1 补齐编辑交互并修复拖动重入。`model-scene` 依赖 runtime，提供原生 ModelScene；`snapshot-items` 依赖 model-scene，提供场景截图实例。几何 Scene3D 与本后端各自独立，不承诺几何面与原生模型共用深度缓冲。

```json
{"packages":["surface","snapshot-items"]}
```

## 场景 API

`ctx.modelScene.validate(document)` 返回独立的规范化文档，或 `nil, reason`。仅复制白名单字段；拒绝非有限数、越界尺寸、重复模型/装备槽、非连续数组和非便携模型来源。schema 1 示例：

```lua
local doc={schema=1,title="合影",width=800,height=500,
 camera={x=-8,y=0,z=3,yaw=0,pitch=-.18,roll=0,fov=.65},
 background={color={.12,.16,.20},fileID=0},
 filter={tint={1,1,1},exposure=1,desaturation=0},
 models={{id="actor1",name="通灵师",source={kind="creatureDisplayID",id=96088},
   position={x=0,y=0,z=0},rotation={x=0,y=0,z=0},scale=1,
   animation=0,poseTime=0,equipment={}}}}
local stage=ctx.modelScene.create()
stage.setViewport({x=20,y=40,w=640,h=400})
assert(stage.setDocument(doc))
```

坐标沿原生 ModelScene，Z 向上；镜头零角度朝 +X，屏幕右侧为 -Y。旋转、镜头视野以弧度计，模型缩放是统一缩放，位置保持世界单位，不受缩放二次放大。

| 接口 | 行为 |
| --- | --- |
| `stage.setDocument(doc)` | 校验后替换场景；相同模型与装备不重新加载，变换相同不重复提交 |
| `stage.setCamera(camera)` | 设置工作镜头；调用方负责合法参数，可借文档校验 |
| `stage.setViewport(rect)` | 在游戏画布中放置摄像机画面 |
| `stage.onPointer(fn)` | down/move/up/wheel，坐标相对画面左上角 |
| `stage.setInteractive(bool)` | 截图查看器禁用鼠标操纵 |
| `stage.pick(x,y)` | 由原生投影反求射线，对模型本地包围盒求交，取最近对象；尚非三角面级拾取 |
| `stage.dragDelta(position,dx,dy,axis)` | 原生投影导数换算自由平面或 X/Y/Z 轴位移 |
| `stage.setTransform(id,transform)` | 单对象位置/旋转/缩放更新；不重建文档或重新加载模型 |
| `stage.setHidden({[id]=true})` | 替换编辑视口隐藏遮罩；仅接受当前存在对象的 true 值，未知 ID 忽略，空表恢复全部。不写入场景文档、不释放或重新加载模型；截图前由调用者清除 |
| `stage.isVisible(id)` | 对象存在且未被遮罩隐藏；就绪/错误状态仍用 status 查询 |
| `stage.setGuides(options)` | 网格、选中框及移动/旋转/缩放操纵柄；不写入快照 |
| `stage.hitGizmo(x,y)` | 命中当前屏幕操纵柄，返回世界轴 |
| `stage.ray(x,y)` / `modelBounds(id)` | 原生投影对应的射线与世界包围球，供放置和聚焦；隐藏对象不返回包围球 |
| `stage.diagnostics()` | 模型加载/边界、原生相机、投影、窗口和输入/变换计数 |
| `stage.capturePlayer()` | 返回可持久化显示 ID/装备；加载未完成返回可读原因供重试 |
| `stage.status()` | ready/pending/hidden/errors；隐藏计数独立于就绪状态；隐藏对象的错误仍阻止导出完整场景 |

每场仅一个原生模型场景，最多 2048 个演员；演员池及窗口在同包重开时复用。未轮到加载的文档对象不会预先创建原生演员。容量由 `E.SCENE_MODEL_LIMIT` 统一定义，应用读取 `ctx.modelScene.maxModels`；编辑器与独立照片每帧最多创建 4 个原生演员并启动其模型加载，排队时间不计入单模型 8 秒超时，取消后的队列不会重新显示模型。模型 ID/装备/姿势变更才重新加载。加载时先在单位变换下读取本地边界，再应用世界变换。编辑视口持续更新，演员以固定动画时间保持姿态；只读截图待变换提交后冻结，`SetPaused` 显式传 `affectsGlobalPause=false`。关闭清理回调、模型、输入。背景使用纯色或游戏已有贴图，不读取磁盘文件。

地面网格在模型层下，选中框和变换控件在模型层上，最多复用 256 根线段。指针先提交上次坐标再派发，场景文档写入只更新资源，不轮询输入，避免拖动回调重入。变换的撤销与保存由游戏负责，工坊按一次完整手势处理。

0.9.1 中隐藏对象不参与拾取、聚焦与操纵柄绘制。遮罩只存于 stage，`setDocument` 保留仍存在的对象遮罩、清理已删除对象；`setInteractive(false)` 本身不改变遮罩。摄影工坊在预览时传空遮罩，返回编辑时恢复项目偏好与临时独立查看遮罩。

场景文档仍完整校验，原生背景/灯光/去色、视口尺寸与交互状态只在变化时提交。待加载集合在成功、错误、删除与关闭时清理；空集合不扫描已就绪演员。只读冻结画面发生相机、变换、可见性或布局变化时会重新解冻、等待提交后冻结；仅改标题不会重复解冻。`diagnostics().counters` 增加 `resourcePolls/backgrounds/lights/visibility`。`python tools/benchmark-model-scene.py` 记录真实 Lua 执行中的调用及遍历次数，宿主为明确标记的替身，不提供原生帧率结论。

装备字段是 `{slot,appearanceID,secondaryAppearanceID,illusionID}`；`appearanceID` 按原生 ItemTransmogInfo 语义为 ItemModifiedAppearanceID，0 表示脱下。玩家自定义脸型等没有完整的离线导出 API，因此保存的是显示 ID 与装备覆盖，不能承诺完整复现捏脸。不得保存实时 unit token 或接收者身份作为快照模型来源。

0.12.0 使用与暴雪 OrbitCamera 相同的 `SetCameraOrientationByYawPitchRoll` 路径；文档俯仰为仰角，因此传给原生接口时反号。读取原生 Forward/Right/Up 供拾取、拖动和漫游使用。近远裁剪按模型位置和已知边界调整，不再固定为 0.01/20000；射线和辅助线采用同一近裁剪面。此改动针对用户缺面报告，但未以模拟宿主声称完成 GPU 视觉验收。参考：[OrbitCameraMixin](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_SharedXML/Shared/ModelSceneCameras/OrbitCameraMixin.lua)、[Vector3D](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_SharedXML/Vector3D.lua)。

## 独立截图、压缩与启动（0.9.0）

配置 `content.items.photo={innerId="photo",name="三维截图",viewer="scene"}`，选择 `snapshot-items` 包。构建器保留旧子道具启动入口，并在 `ig_snapshot_reader` 内置独立根定义模板。模板只包含 core、scene-document、model-scene-native、snapshot-codec（解码部分）、snapshot-viewer；编码器、窗口编辑工具、目录、游戏运行时不进入新截图定义。原生渲染函数由编辑器和查看器共享。

`ctx.snapshots.publish("photo",doc,operationId)` 校验并编码场景，按查看器版本与编码数据生成根 ID，创建包含 `IN.image` 的独立定义，再写待处理回执、发放实例并保存结果。注册使用上游持久化 `TRP3_DB.my`、`computeSecurity`、`registerObject` 路径；不自动授予脚本权限。已有根的脚本与图像不同则拒绝覆盖。相同图像的副本共享根定义。根定义含全部必需代码和数据，支持原生交易与根定义导出；实例只需 ID，发放时另带小型回执。

返回 `complete/failed/unknown`；成功含 classID 和 storage（jsonBytes/binaryBytes/payloadBytes）。不确定结果不自动重新发放。128 条操作回执沿用引擎限制；内容指纹与校验和用于误用/损坏检测，不用于认证或防伪。

`E.snapshotCodec.encode(doc)` 使用源/装备/姿态原型字典、稀疏变换位图、变长整数与 IEEE 754 双精度。`snapshot-pack.lua` 仅进入编辑器；只读截图只携带 `snapshot-codec.lua` 的解码器。包体在原始二进制/LZSS 中选较短者，再用安全可打印字母表编码。包含解码长度及 Adler-32；解码输出最多 1048576 字节，模型最多 2048、装备最多 19。指针引用、尾部数据、校验和和数值边界均检查。视觉数值无损，仅删除编辑器对象 ID/名称。

`ctx.snapshots.isViewer/read()` 继续服务旧 JSON 子截图；旧实例不自动迁移。新根直接调用精简 `E.openSnapshot(args)`，从自己的 `IN.image` 读取数据，不访问工坊定义、不创建游戏存档、不保存诊断日志。查看器仍检查背包持有、交易/战斗状态，并按指定宽高显示固定镜头。

## 窗口大小（0.9.0）

选择 `window` 包后，`ctx.ui.window.enable(saved)` 显示全屏按钮与右下角缩放柄；`toggleFullscreen()` 在全屏和旧尺寸之间切换；`setSize(w,h)` 设置普通窗口；`state()` 返回可保存的偏好。尺寸限制在当前 UIParent 范围内，拖动松开或切换时请求保存。`setActive(false)` 暂时隐藏控件供照片预览，恢复 active 后还原工作窗口。工坊保存 window 偏好，照片预设尺寸独立保存。

`ctx.ui.resizeCanvas(w,h)` 定义逻辑画布；window 包使其与用户实际窗口大小分开，Surface 与原生场景共用等比缩放和居中，避免鼠标拾取与画面位置不一致。`ctx.ui.title(text)` 设置标题，`notify(text,true)` 可显示宿主消息栏。照片查看器保留自己的预设尺寸，不携带编辑窗口模块。

工坊每 10 秒闲置检查点及关闭/重载保存最多 64000 字节日志。`snapshot.publish` 包含压缩度量，`window.changed` 记录窗口尺寸模式。`tools/collect-studio-logs.py` 只读采集工坊日志，不执行 SavedVariables 中的 Lua。

## 紧凑表单与侧栏输入（0.8.0）

选择 `forms` 包后可用 `ctx.ui.forms.open({title,fields,onApply,hint})`。每个字段为 `{id,label,value,kind="number",min,max,integer}` 或普通文本（可指定 maxLength）。一次最多 12 个字段、最多两列；表单浮在右侧并保留场景，不暂停本场会话。Tab 切换字段，Enter 应用，Esc 取消。`onApply(values)` 返回 `false,reason` 时保留草稿并显示错误；输入验证完成之前不调用游戏更新逻辑。`close()` 清理焦点，`isOpen()` 供游戏优先处理 Escape。

Surface `kind="edit"` 支持 value、binding、onCommit、onFocus、placeholder。聚焦时不会被画面刷新覆盖，Enter 提交，Escape 或失焦还原未提交文字。binding 随对象/工具改变时清理旧焦点，避免把旧对象草稿提交给新对象。`surface.blurInputs()` 在开始视口手势时释放输入焦点；它只处理 Surface 自己的输入，不操作聊天窗口。

## 参考与验收

实现核对仓库固定版本的 `references/total-rp-3-extended/totalRP3_Extended/Script/ScriptGeneration.lua`、`Inventory/Inventory.lua`，以及 [Blizzard UI 源码镜像](https://github.com/Gethe/wow-ui-source/tree/live/Interface/AddOns/Blizzard_APIDocumentationGenerated) 的 FrameAPIModelSceneFrame、FrameAPIModelSceneFrameActor、FrameAPIModelSceneFrameActorBase 文档（2026-09-26 读取）。参考只用于接口核对，没有复制上游实现。

测试道具为 [Blender 摄影工坊](../examples/blender-studio/README.md)。Lua 和 TRP3 工作流行为检查使用有明确标记的宿主替身；无法代替模型视觉、原生拖动命中、实际装备部位、原生冻结粒子及双人交易的客户端验收。
