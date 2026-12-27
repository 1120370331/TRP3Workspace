# 姓名板模型克隆：0.1.0 设计与验证记录

状态：**独立插件实验版，客户端未验收**。实现位于 [addons/NameplateModelClone](../addons/NameplateModelClone/README.md)。

## 1. 要验证的假设

不自己从相机、玩家位置和 NPC 世界坐标推算屏幕位置，而是：

```text
观察到的姓名板 → 复制该单位模型 → 把模型挂到姓名板 → 客户端跟随 → 插件只调尺寸/偏移/动画
```

姓名板本身是客户端把 3D 单位投影到 2D 屏幕后的 UI 对象。若“把 `PlayerModel` 作为姓名板的子控件”在正式服可用，那么玩家用键盘移动、转身、NPC 移动时，位置都由客户端维护，插件不需要每帧求解世界坐标。

这个假设包含两个独立的未知数：

1. **模型复制**：`SetUnit`/`SetModelByUnit` 是否能读取姓名板单位。
2. **挂载**：姓名板是否允许非暴雪子控件、是否裁剪、是否污染保护帧。

0.1.0 先用一个可单独测试的 `PlayerModel` 把两者拆开：`/nmc test` 只测第 1 项，`/nmc on` 再测第 2 项。

## 2. 为什么是 PlayerModel，而不是一开始就写 ModelScene

`PlayerModel:SetUnit` 和 `ModelSceneActor:SetModelByUnit` 都带 `RequiresDeclassifiedUnitIdentity`，也就是说，**模型复制这一层的限制是共通的**。`PlayerModel` 的优势是：

- 自带取景相机，不需要先解决 ModelScene 的相机位置、视野、近远裁剪和演员包围盒；
- 本身是 `Frame`，可以直接作为姓名板子控件，直接验证父级/锚点/裁剪/保护帧；
- 代码路径短，失败原因容易分开：`SetUnit` 返回 false / 抛秘密值 / `SetParent` 被拒绝。

如果 `PlayerModel` 在开放世界能显示，后续换 `ModelScene` 只是换渲染载体；如果它不能显示，先换 `ModelScene` 大概率也绕不开单位身份限制。

## 3. 已知 API 约束

| 约束 | 影响 | 依据 |
| --- | --- | --- |
| `SetUnit` 要求 `RequiresDeclassifiedUnitIdentity` | 战斗中/受限场景可能失败；不能保证每个姓名板都能复制 | [PlayerModel:SetUnit](https://warcraft.wiki.gg/wiki/API_PlayerModel_SetUnit) |
| `SetModelByUnit` 同样要求 declassified identity | 换成 ModelScene 演员也不自动解决 | [ModelSceneActorBase 文档](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/FrameAPIModelSceneFrameActorBaseDocumentation.lua) |
| 姓名板 `GetCenter`/`GetLeft`/`GetTop` 是 `#restrictedframe`，文档明确“不能在受限帧（如姓名板）上调用” | `follow` 对照通常读不到坐标；不能把它当可靠回退 | [ScriptRegion:GetLeft/GetCenter](https://warcraft.wiki.gg/wiki/API_ScriptRegion_GetCenter) |
| `SetParent`、`SetPoint` 等是 `#secureframe` / `#anchorfamily` | 在战斗或保护帧上挂载可能被拒绝或污染 | [Widget API](https://warcraft.wiki.gg/wiki/Widget_API) |
| 姓名板可能 `SetClipsChildren(true)` | 子模型可能只显示姓名板矩形内的部分 | [Frame:DoesClipChildren](https://warcraft.wiki.gg/wiki/API_Frame_DoesClipChildren) |
| 只有带姓名板的单位可被自动发现 | 建筑、地形、树木、无姓名板 NPC 不在扫描范围；替换姓名板插件可能让返回帧与屏幕显示不一致 | [C_NamePlate.GetNamePlates](https://warcraft.wiki.gg/wiki/API_C_NamePlate.GetNamePlates) |
| 姓名板事件只在单位出现/移除时触发 | 需要周期性全量扫描补漏 | [NAME_PLATE_UNIT_ADDED](https://warcraft.wiki.gg/wiki/NAME_PLATE_UNIT_ADDED) |

`Secret Values` 的总体规则见 [Secret Values](https://warcraft.wiki.gg/wiki/Secret_Values)。本文不把“API 文档里有这个方法”当成“当前客户端一定允许调用”。

## 4. 0.1.0 的实现选择

### 4.1 载体

每个克隆是一个 `PlayerModel`：

```lua
local model = CreateFrame("PlayerModel", nil, plate)
model:SetPoint("BOTTOM", plate, "TOP", 0, 8)
model:SetSize(100, 130)
model:SetUnit(unit, true)
```

默认 `above` 模式把模型放在姓名板上方；`body` 模式把 `TOP` 对齐姓名板 `TOP`，让框向下覆盖 NPC 身体。两种模式都只改框的锚点，不写每帧坐标。

`follow` 对照模式不碰姓名板父级，改为 `UIParent` 子控件，每 0.1 秒读一次 `plate:GetCenter()` 并 `SetPoint`。但姓名板是受限帧：wiki 明确 `GetLeft`/`GetCenter` 等“cannot be called on restricted frames e.g. nameplates”，所以正式服上这个模式通常只会把模型隐藏。保留它是为了把“不能读姓名板坐标”这一限制显式测出来，而不是把它当回退方案。

这也意味着：如果姓名板子控件挂载失败，当前插件没有可靠的纯插件替代路线；需要换思路（例如全屏 ModelScene + 其他可读锚点），而不是继续在 `GetCenter` 上打补丁。

### 4.2 扫描

- 启动、`PLAYER_ENTERING_WORLD`、区域切换、姓名板 CVar 变化后全量扫描；
- `NAME_PLATE_UNIT_ADDED`/`NAME_PLATE_UNIT_REMOVED` 增量处理；
- 每 10 秒补扫一次，防止漏事件；
- 只接受 `UnitExists`、非玩家（可配置）、非死亡（可配置）、且姓名板单位 token 可读的单位。不以 `UnitIsVisible` 作为额外门槛：姓名板已经代表客户端当前愿意显示该单位，而 `UnitIsVisible` 可能对隔着几何体的姓名板单位返回 false，导致静默漏掉候选。12.x 的 `NamePlateFrame` 字段是 `unitToken`；代码同时兼容旧的 `namePlateUnitToken` 和 `unit`；
- 每个单位最多一个克隆；姓名板帧被复用时先销毁旧克隆。

### 4.3 节流与清理

- 队列每 0.1 秒创建一个，避免一次创建十几个模型造成卡顿；
- 默认上限 12 个，可调 1–40；
- 每帧只做队列、跟随和面板刷新，不做全量扫描；
- 克隆失败后 30 秒内不重试同一单位，避免刷屏；
- 战斗/副本默认不创建；脱战后重建。

### 4.4 失败路径

| 失败点 | 表现 | 处理 |
| --- | --- | --- |
| `PlayerModel` 不存在 | `/nmc status` 的 `PlayerModel=无` | 启动失败并提示 |
| `SetUnit` 返回 false/抛错 | `errors` 增加，`最近错误` 指向 SetUnit | 释放模型，30 秒退避 |
| `SetParent(plate)` 被拒绝 | 实际父级不是姓名板 | 尝试 `follow` 对照；通常也读不到坐标，仍失败则释放 |
| `GetCenter` 读不到 | `follow` 模型隐藏 | 状态里保留 `followRestricted`/错误计数 |
| 姓名板裁剪子控件 | `裁剪子控件=是` | `follow` 不能解决；记录并换挂载思路 |

## 5. 验证矩阵

| # | 场景 | 检查 | 预期/记录 |
| --- | --- | --- | --- |
| 1 | 开放世界，脱战，选中 NPC，`/nmc test` | 测试框是否出现模型 | 若不出现，先查 SetUnit/API |
| 2 | 开放世界，姓名板可见，`/nmc on`，默认 `above` | 每个 NPC 上方是否出现模型；移动/转身是否跟随 | 验证挂载 |
| 3 | 同上，`/nmc mode body` | 框是否覆盖身体；用 offset/size/scale 调 | 记录最佳参数 |
| 4 | 同上，`/nmc mode follow` | 模型是否被隐藏；是否报坐标限制 | 预期不可用；用于确认 GetCenter 限制 |
| 5 | 进入战斗 | 克隆是否消失；是否出现 taint/action blocked | 记录错误文本 |
| 6 | 脱战 | 是否自动恢复 |  |
| 7 | 进入副本（普通/史诗） | 是否禁用；`/nmc instances on` 后是否可创建 | 记录实例类型 |
| 8 | 友方/敌方/玩家姓名板 | 过滤是否符合设置 |  |
| 9 | 12 个以上姓名板 | 帧率、创建卡顿、上限行为 | 记录 FPS/卡顿 |
| 10 | `/reload` | 设置是否保存；克隆是否恢复 |  |

第 1、2 项是“能不能用”的分水岭；第 3 项才是“像不像”的问题。

## 6. 为什么 0.1.0 不宣称像素级重合

要把复制模型和原 NPC 做到近乎重合，至少还需要：

- NPC 每帧的精确屏幕包围盒、遮挡和相机参数；
- 模型的实际包围盒、朝向、当前动画和动画时间；
- 对姓名板锚点体系的精确偏移换算；
- 对原模型的可隐藏/替换能力（纯插件没有）。

0.1.0 只提供人工参数（尺寸、偏移、缩放、朝向、动画、相机），用于先确认“位置跟随”是否成立。`body` 模式即使看起来接近，也仍是近似覆盖，不应写成像素级替换。

## 7. 下一步

1. 用真实客户端跑第 1–4 项，记录 `/nmc test` 与 `/nmc status`。
2. 如果 `PlayerModel` 挂载成功但取景不合适：加 `GetActiveBoundingBox`/`GetMaxBoundingBox` 的自动取景，或换成 ModelScene 演员 + 固定相机。
3. 如果姓名板子控件被裁剪：不要指望 `follow`；姓名板坐标读取被明确禁止。需要评估其他可读锚点、全屏 ModelScene 的替代方案，或接受该限制。
4. 如果 `SetUnit` 在开放世界也被拒绝：尝试 `SetModelByCreatureDisplayID` 的可用来源（单位 GUID/生物 ID 解析），但不要把猜测的 DisplayID 当成通用能力。
5. 只有位置跟随稳定后，再做朝向/动画同步和像素级标定；不要先做复杂的键盘位移积分。
